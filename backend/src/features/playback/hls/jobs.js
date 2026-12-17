'use strict';
/**
 * Transcode job model: queue, lease, retry, progress, and the publish record
 * playback reads. Deliberately boring SQL over the project's own db helpers.
 *
 * Invariants this file exists to keep:
 *  - one active job per (episode, source hash): enqueue is idempotent
 *  - a worker holds a lease; a crashed worker's job is reclaimed, never lost
 *  - retries back off and stop; a dead job leaves episode_hls untouched, so
 *    playback keeps serving the original MP4
 *  - only `succeed()` writes the row playback reads — a half-finished
 *    transcode can never become visible
 */
const crypto = require('node:crypto');

const BACKOFF_SECONDS = [30, 120, 480];

function createJobs({ all, get, run, now = () => new Date().toISOString(), dialect = require('../../../db').dialect }) {
  // Required, no fallback: guessing sqlite here is what ran SQLite DDL against
  // MySQL tables at boot (TEXT PRIMARY KEY is error 1170 on MySQL).
  if (dialect !== 'mysql' && dialect !== 'sqlite') {
    throw new Error("createJobs: dialect is required ('mysql' or 'sqlite')");
  }
  async function ensureSchema() {
    // MySQL: the tables come from migrations/0021_playback_hls.sql. The DDL below
    // is SQLite's and MySQL rejects it, so it must not run on the real database.
    if (dialect === 'mysql') return;
    await run(`CREATE TABLE IF NOT EXISTS transcode_jobs(
      id TEXT PRIMARY KEY, episodeId TEXT NOT NULL, status TEXT NOT NULL,
      attempts INTEGER NOT NULL DEFAULT 0, maxAttempts INTEGER NOT NULL DEFAULT 3,
      progress REAL NOT NULL DEFAULT 0, stage TEXT, error TEXT,
      sourceUrl TEXT, sourceKey TEXT NOT NULL, sourceHash TEXT, outputPrefix TEXT,
      ladder TEXT, nextRunAt INTEGER NOT NULL DEFAULT 0, leaseUntil INTEGER, workerId TEXT,
      createdAt TEXT NOT NULL, updatedAt TEXT NOT NULL, startedAt TEXT, finishedAt TEXT)`);
    await run(`CREATE TABLE IF NOT EXISTS episode_hls(
      episodeId TEXT PRIMARY KEY, manifestKey TEXT NOT NULL, prefix TEXT NOT NULL,
      sourceKey TEXT NOT NULL, sourceHash TEXT NOT NULL, ladder TEXT NOT NULL,
      durationSeconds REAL, renditions INTEGER, totalBytes INTEGER,
      createdAt TEXT NOT NULL, updatedAt TEXT NOT NULL)`);
    // MySQL 8 has no CREATE INDEX IF NOT EXISTS (that is MariaDB syntax) and
    // rejects the whole statement, which used to take the server down at module
    // load. Create unconditionally and swallow only "duplicate key name":
    // 1061 on MySQL, "already exists" on SQLite. Anything else is a real error.
    for (const ddl of [
      'CREATE INDEX idx_transcode_jobs_status ON transcode_jobs(status, nextRunAt)',
      'CREATE INDEX idx_transcode_jobs_episode ON transcode_jobs(episodeId, status)',
    ]) {
      try { await run(ddl); } catch (e) {
        const code = e && (e.errno || e.code);
        const msg = String((e && e.message) || '');
        if (code === 1061 || /already exists/i.test(msg)) continue;
        throw e;
      }
    }
  }
  // Construction stays synchronous (routes.js builds this at module load), so the
  // schema promise is started here and a genuine failure still stops the boot.
  ensureSchema().catch((e) => {
    console.error('FATAL: playback schema: ' + (e && e.message ? e.message : e));
    process.exit(1);
  });

  const id = () => 'tj_' + crypto.randomBytes(9).toString('hex');

  // mysql2 reports affectedRows, node:sqlite reports changes. One helper so a
  // claim that changed nothing is detected on both.
  //
  // affectedRows is "rows matched", not "rows changed": mysql2 asks the server
  // for found-rows, so MySQL 8.0.40 and MariaDB 10.11.16 both report 1 for an
  // UPDATE that rewrites a row with identical values, and both report 0 when
  // the WHERE matches nothing. That is the only case this guard needs to see,
  // and it was measured on both engines (see test/run-tests.mjs case 69).
  const changed = (r) => (r && (r.changes ?? r.affectedRows)) || 0;

  async function activeFor(episodeId, sourceKey) {
    return await get("SELECT * FROM transcode_jobs WHERE episodeId=? AND sourceKey=? AND status IN ('queued','running') ORDER BY createdAt ASC LIMIT 1", episodeId, sourceKey || '');
  }

  /**
   * Idempotent, and cheap: a second call for the same episode+source returns
   * the live job. The content hash is NOT known here on purpose — hashing a
   * 500 MB source would make this call as slow as the download it queues. The
   * worker hashes after it has the bytes and short-circuits when the published
   * transcode already matches (see worker.js).
   */
  async function enqueue({ episodeId, sourceUrl, sourceKey, sourceHash = null, outputPrefix = null, maxAttempts = 3, force = false }) {
    const live = await activeFor(episodeId, sourceKey);
    if (live) return { job: live, created: false };
    const t = now();
    const row = {
      id: id(), episodeId, status: 'queued', attempts: 0, maxAttempts, progress: 0, stage: 'queued',
      sourceUrl: sourceUrl || null, sourceKey, sourceHash: sourceHash || null, outputPrefix: outputPrefix || null,
      nextRunAt: 0, createdAt: t, updatedAt: t,
    };
    await run('INSERT INTO transcode_jobs(id,episodeId,status,attempts,maxAttempts,progress,stage,sourceUrl,sourceKey,sourceHash,outputPrefix,nextRunAt,createdAt,updatedAt) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?)',
      row.id, row.episodeId, row.status, row.attempts, row.maxAttempts, row.progress, row.stage, row.sourceUrl, row.sourceKey, row.sourceHash, row.outputPrefix, row.nextRunAt, row.createdAt, row.updatedAt);
    return { job: await get('SELECT * FROM transcode_jobs WHERE id=?', row.id), created: true };
  }

  /** Claim one runnable job, or reclaim one whose worker died holding the lease. */
  async function claim({ workerId, leaseMs = 15 * 60 * 1000 }) {
    const t = Date.now();
    const candidate = await get(
      "SELECT * FROM transcode_jobs WHERE (status='queued' AND nextRunAt<=?) OR (status='running' AND leaseUntil IS NOT NULL AND leaseUntil<?) ORDER BY nextRunAt ASC, createdAt ASC LIMIT 1",
      t, t
    );
    if (!candidate) return null;
    const stale = candidate.status === 'running';
    // A true compare-and-swap on what was read, not just on status. For a
    // queued job the status change alone is enough, but a stale lease is
    // ALREADY status='running': conditioning on status left the row matching
    // for every concurrent claimer, so eight workers all "won" the same job and
    // attempts went to eight (measured on MySQL 8.0.40 and MariaDB 10.11.16).
    // `<=>` is the NULL-safe equality, so the queued branch, whose leaseUntil is
    // NULL, still matches.
    const res = await run(
      "UPDATE transcode_jobs SET status='running', workerId=?, leaseUntil=?, attempts=attempts+1, stage=?, updatedAt=? WHERE id=? AND status=? AND leaseUntil <=> ?",
      workerId, t + leaseMs, stale ? 'reclaimed' : 'starting', now(), candidate.id, candidate.status, candidate.leaseUntil ?? null
    );
    if (!changed(res)) return null; // another worker won the race
    return await get('SELECT * FROM transcode_jobs WHERE id=?', candidate.id);
  }

  async function heartbeat(jobId, workerId, { progress, stage, leaseMs = 15 * 60 * 1000 } = {}) {
    const t = Date.now();
    if (progress === undefined && stage === undefined) {
      return await run('UPDATE transcode_jobs SET leaseUntil=?, updatedAt=? WHERE id=? AND workerId=?', t + leaseMs, now(), jobId, workerId);
    }
    await run('UPDATE transcode_jobs SET leaseUntil=?, progress=?, stage=?, updatedAt=? WHERE id=? AND workerId=?',
      t + leaseMs, progress === undefined ? 0 : Math.max(0, Math.min(1, progress)), stage || null, now(), jobId, workerId);
  }

  async function succeed(jobId, { manifestKey, prefix, sourceKey, sourceHash, ladder, durationSeconds, renditions, totalBytes }) {
    const t = now();
    // The only dialect-specific statement in the module: the line of record is
    // MySQL, the dev database is SQLite. Same columns, same values.
    const upsert = dialect === 'mysql'
      ? 'INSERT INTO episode_hls(episodeId,manifestKey,prefix,sourceKey,sourceHash,ladder,durationSeconds,renditions,totalBytes,createdAt,updatedAt) VALUES(?,?,?,?,?,?,?,?,?,?,?) ON DUPLICATE KEY UPDATE manifestKey=VALUES(manifestKey), prefix=VALUES(prefix), sourceKey=VALUES(sourceKey), sourceHash=VALUES(sourceHash), ladder=VALUES(ladder), durationSeconds=VALUES(durationSeconds), renditions=VALUES(renditions), totalBytes=VALUES(totalBytes), updatedAt=VALUES(updatedAt)'
      : 'INSERT INTO episode_hls(episodeId,manifestKey,prefix,sourceKey,sourceHash,ladder,durationSeconds,renditions,totalBytes,createdAt,updatedAt) VALUES(?,?,?,?,?,?,?,?,?,?,?) ON CONFLICT(episodeId) DO UPDATE SET manifestKey=excluded.manifestKey, prefix=excluded.prefix, sourceKey=excluded.sourceKey, sourceHash=excluded.sourceHash, ladder=excluded.ladder, durationSeconds=excluded.durationSeconds, renditions=excluded.renditions, totalBytes=excluded.totalBytes, updatedAt=excluded.updatedAt';
    const owner = await get('SELECT episodeId FROM transcode_jobs WHERE id=?', jobId);
    if (!owner || !owner.episodeId) {
      // Refuse rather than write a row nothing can join to.
      throw new Error('succeed: no job ' + jobId + ' with an episodeId; nothing published');
    }
    await run(upsert,
      owner.episodeId, manifestKey, prefix, sourceKey, sourceHash,
      JSON.stringify(ladder), durationSeconds || null, renditions || null, totalBytes || null, t, t);
    await run("UPDATE transcode_jobs SET status='done', progress=1, stage='done', finishedAt=?, updatedAt=?, leaseUntil=NULL WHERE id=?", t, t, jobId);
  }

  /** A failed attempt either retries with backoff or ends, leaving the original in place. */
  async function fail(jobId, message, { terminal = false } = {}) {
    const job = await get('SELECT * FROM transcode_jobs WHERE id=?', jobId);
    if (!job) return { status: 'missing' };
    const t = now();
    const msg = String(message || 'transcode failed').slice(0, 2000);
    // A configuration failure is not going to fix itself by retrying.
    if (terminal || job.attempts >= job.maxAttempts) {
      await run("UPDATE transcode_jobs SET status='failed', error=?, stage='failed', finishedAt=?, updatedAt=?, leaseUntil=NULL WHERE id=?", msg, t, t, jobId);
      return { status: 'failed', attempts: job.attempts };
    }
    const wait = BACKOFF_SECONDS[Math.min(job.attempts - 1, BACKOFF_SECONDS.length - 1)] || 60;
    await run("UPDATE transcode_jobs SET status='queued', error=?, stage='retry_wait', nextRunAt=?, updatedAt=?, leaseUntil=NULL, workerId=NULL WHERE id=?",
      msg, Date.now() + wait * 1000, t, jobId);
    return { status: 'retry', waitSeconds: wait, attempts: job.attempts };
  }

  async function cancel(jobId) {
    return changed(await run("UPDATE transcode_jobs SET status='canceled', finishedAt=?, updatedAt=?, leaseUntil=NULL WHERE id=? AND status IN ('queued','running')", now(), now(), jobId));
  }

  const forEpisode = async (episodeId) => await get('SELECT * FROM episode_hls WHERE episodeId=?', episodeId);
  const job = async (jobId) => await get('SELECT * FROM transcode_jobs WHERE id=?', jobId);
  const list = async ({ status = null, episodeId = null, limit = 50 } = {}) => {
    const clauses = []; const params = [];
    if (status) { clauses.push('status=?'); params.push(status); }
    if (episodeId) { clauses.push('episodeId=?'); params.push(episodeId); }
    const where = clauses.length ? ' WHERE ' + clauses.join(' AND ') : '';
    // MySQL rejects LIMIT ? when the driver sends the bound value as a string;
    // this is a validated integer, so it is inlined (clamped 1..200).
    const n = Number.isFinite(limit) ? Math.min(200, Math.max(1, Math.floor(limit))) : 50;
    return await all(`SELECT * FROM transcode_jobs${where} ORDER BY createdAt DESC LIMIT ${n}`, ...params);
  };
  /** Startup: a job whose worker vanished goes back to the queue. */
  const recoverStale = async () => changed(await run("UPDATE transcode_jobs SET status='queued', stage='recovered', leaseUntil=NULL, workerId=NULL, updatedAt=? WHERE status='running' AND (leaseUntil IS NULL OR leaseUntil<?)", now(), Date.now()));

  return { ensureSchema, enqueue, claim, heartbeat, succeed, fail, cancel, forEpisode, job, list, recoverStale, activeFor };
}

module.exports = { createJobs, BACKOFF_SECONDS };
