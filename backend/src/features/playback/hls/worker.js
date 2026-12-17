'use strict';
/**
 * The background half. A transcode is never started by a request: the API
 * enqueues, this loop picks the job up, and a 40-minute episode occupies the
 * worker — not the event loop that is answering players.
 *
 * Run it as its own process:
 *   node src/features/playback/hls/worker.js
 *
 * One job at a time by default (HLS_WORKER_CONCURRENCY), because ffmpeg is
 * already multi-threaded and two concurrent x264 runs on a small box make both
 * slower than running them one after the other.
 */
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const crypto = require('node:crypto');
const { createJobs } = require('./jobs');
const { storageFromEnv } = require('./storage');
const { materializeSource, outputPrefixFor } = require('./source');
const { probe, keyframeGaps } = require('./probe');
const { planLadder, planFingerprint } = require('./ladder');
const { transcodeEpisode } = require('./transcode');

function createWorker({ get, all, run, env = process.env, storage = null, log = console, workerId = null } = {}) {
  const resolved = storage ? { storage, configured: true, missing: [] } : storageFromEnv(env);
  const store = resolved.storage;
  const jobs = createJobs({ all, get, run, dialect: env.DB_DIALECT || require('../../../db').dialect });
  const id = workerId || `hls-${process.pid}-${crypto.randomBytes(3).toString('hex')}`;
  const leaseMs = (parseInt(env.HLS_LEASE_MINUTES || '20', 10) || 20) * 60 * 1000;
  const rungTimeoutMs = (parseInt(env.HLS_TRANSCODE_TIMEOUT_MINUTES || '60', 10) || 60) * 60 * 1000;
  const workRoot = env.HLS_WORK_DIR || path.join(os.tmpdir(), 'hero-hls');

  async function processJob(job) {
    const startedAt = Date.now();
    if (!store) {
      // Fail honestly: no bucket, no publish. The episode keeps its original.
      const outcome = await jobs.fail(job.id, `HLS storage is not configured (missing ${(resolved.missing || []).join(', ') || 'R2 variables'})`, { terminal: true });
      return { error: 'STORAGE_NOT_CONFIGURED', retry: outcome };
    }
    const workDir = path.join(workRoot, job.id);
    fs.mkdirSync(workDir, { recursive: true });
    let source = null;
    const beat = setInterval(async () => { try { await jobs.heartbeat(job.id, id, { leaseMs }); } catch { /* ignore */ } }, 30000);
    const setStage = async (stage, progress) => { try { await jobs.heartbeat(job.id, id, { stage, progress, leaseMs }); } catch { /* ignore */ } };
    try {
      setStage('download', 0.01);
      source = await materializeSource({
        sourceUrl: job.sourceUrl,
        sourceKey: job.sourceKey,
        workDir,
        storage: store,
        mediaRoot: env.HLS_MEDIA_ROOT || path.join(__dirname, '..', '..', '..', '..', 'public'),
        timeoutMs: rungTimeoutMs,
      });
      // Plan before choosing the prefix: the prefix names the bytes AND the
      // ladder policy, so a policy change lands on fresh keys instead of
      // silently re-using renditions built under the old rules.
      setStage('probe', 0.03);
      const sourceInfo = await probe(source.localPath);
      const plan = planLadder(sourceInfo, { keyframeGaps: await keyframeGaps(source.localPath) });
      const prefix = outputPrefixFor(source.sourceKey, source.sha256, planFingerprint(plan));

      // Same bytes and same plan, already published: nothing to do. This is
      // what makes a re-enqueue harmless and keeps a retry from re-encoding.
      const published = await jobs.forEpisode(job.episodeId);
      if (published && published.prefix === prefix && !job.force) {
        await jobs.succeed(job.id, {
          manifestKey: published.manifestKey, prefix: published.prefix, sourceKey: source.sourceKey,
          sourceHash: source.sha256, ladder: JSON.parse(published.ladder), durationSeconds: published.durationSeconds,
          renditions: published.renditions, totalBytes: published.totalBytes,
        });
        setStage('already_published', 1);
        return { skipped: true };
      }

      setStage('transcode', 0.05);
      const result = await transcodeEpisode({
        sourcePath: source.localPath,
        plan,
        outDir: path.join(workDir, 'hls'),
        timeoutPerRungMs: rungTimeoutMs,
        log: (m) => log.log && log.log(m),
        onProgress: (fraction) => setStage('transcode', 0.05 + fraction * 0.85),
      });

      // Upload only after every rung produced a playlist: a partial transcode
      // never reaches storage, and the published row is written last.
      setStage('upload', 0.9);
      let uploaded = 0;
      for (const file of result.files) {
        await store.putFile(prefix + file.rel, file.path, {
          contentType: require('./storage').contentTypeFor(file.rel),
          cacheControl: 'public, max-age=31536000, immutable',
        });
        uploaded++;
        setStage('upload', 0.9 + (uploaded / result.files.length) * 0.09);
      }

      await jobs.succeed(job.id, {
        manifestKey: prefix + result.masterRel,
        prefix,
        sourceKey: source.sourceKey,
        sourceHash: source.sha256,
        ladder: result.rungs.map((r) => ({ label: r.label, width: r.width, height: r.height, bandwidth: r.bandwidth, mode: r.mode, segments: r.segments, firstSegmentBytes: r.firstSegmentBytes })),
        durationSeconds: result.source.durationSeconds,
        renditions: result.rungs.length,
        totalBytes: result.totalBytes,
      });
      setStage('done', 1);
      return { elapsedMs: Date.now() - startedAt, totalBytes: result.totalBytes, renditions: result.rungs.length, topMode: result.plan.topMode };
    } catch (e) {
      const msg = e && e.message ? e.message : String(e);
      const outcome = await jobs.fail(job.id, msg);
      log.error && log.error(`[hls] job ${job.id} ${outcome.status}: ${msg}`);
      return { error: msg, retry: outcome };
    } finally {
      clearInterval(beat);
      if (source && source.cleanup) await source.cleanup();
      try { fs.rmSync(workDir, { recursive: true, force: true }); } catch { /* ignore */ }
    }
  }

  /** One pass: claim and run a single job. Returns null when the queue is empty. */
  async function runOnce() {
    const job = await jobs.claim({ workerId: id, leaseMs });
    if (!job) return null;
    log.log && log.log(`[hls] claimed ${job.id} episode=${job.episodeId} attempt=${job.attempts}`);
    const out = await processJob(job);
    return { jobId: job.id, ...out };
  }

  async function start({ concurrency = parseInt(env.HLS_WORKER_CONCURRENCY || '1', 10) || 1, pollMs = parseInt(env.HLS_WORKER_POLL_MS || '5000', 10) || 5000 } = {}) {
    await jobs.recoverStale();
    let stopping = false;
    const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
    const lane = async () => {
      while (!stopping) {
        const did = await runOnce().catch((e) => { log.error && log.error('[hls] worker error', e); return null; });
        if (!did) await sleep(pollMs);
      }
    };
    for (let i = 0; i < concurrency; i++) lane();
    return { stop() { stopping = true; } };
  }

  return { runOnce, processJob, start, jobs, storage: store, workerId: id };
}

module.exports = { createWorker };

if (require.main === module) {
  const { get, all, run } = require('../../db');
  const worker = createWorker({ get, all, run });
  const concurrency = parseInt(process.env.HLS_WORKER_CONCURRENCY || '1', 10) || 1;
  const s = worker.start({ concurrency });
  console.log(`[hls] worker ${worker.workerId} started (concurrency ${concurrency}, storage ${worker.storage.name})`);
  const stop = () => { console.log('[hls] stopping after the current job'); s.stop(); setTimeout(() => process.exit(0), 200); };
  process.on('SIGINT', stop); process.on('SIGTERM', stop);
}
