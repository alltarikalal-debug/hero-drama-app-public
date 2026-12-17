#!/usr/bin/env node
/**
 * Boot check for the playback module — the check my suite was missing.
 *
 * The MySQL gate failure was a module-load crash: createPlaybackHls() built its
 * job store at require time, and CREATE INDEX IF NOT EXISTS (MariaDB syntax)
 * killed the process before it could serve anything. A suite that never loads
 * the module against the project's own database layer cannot see that.
 *
 * Runs against a disposable MySQL database:
 *   1. load the project db layer
 *   2. construct the module exactly as routes.js does at require time
 *   3. create its schema, then enqueue, claim, heartbeat, cancel, fail, publish
 *   4. start the real server and require /health to answer 200
 *
 *   node test/boot-playback.mjs
 */
import { spawn } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { createRequire } from 'node:module';
import { createTestDatabase, dropTestDatabase, testDatabaseEnv } from './lib/mysql-test-db.mjs';

const require = createRequire(import.meta.url);
const ROOT = path.resolve(path.dirname(new URL(import.meta.url).pathname), '..');

export async function bootPlaybackCheck({ quiet = false } = {}) {
  const log = (m) => { if (!quiet) console.log('  ' + m); };
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'hls-boot-'));
  const results = [];
  const step = async (name, fn) => {
    try { const detail = await fn(); results.push({ name, ok: true, detail }); log(`ok    ${name}${detail ? '  — ' + detail : ''}`); }
    catch (e) { results.push({ name, ok: false, detail: e.message }); log(`FAIL  ${name}: ${e.message}`); }
  };

  // Its own database, dropped at the end: inheriting DB_NAME meant a previous
  // run's queued jobs were still there and claim() returned those instead.
  const dbName = await createTestDatabase('boot-playback');
  Object.assign(process.env, testDatabaseEnv(dbName));
  const db = require('../src/db');
  // Migrations before the module is constructed: on MySQL 0021_playback_hls owns
  // the playback tables, so this is the same order the server boots in.
  const { runMigrations } = require('../src/migrate');
  await runMigrations({ pool: db.pool, all: db.all, get: db.get, run: db.run });
  await step('the project database layer loads', async () => {
    const r = await db.get('SELECT 1 AS one');
    return `dialect ${db.dialect}, value ${JSON.stringify(r)}`;
  });

  let hls = null;
  await step('createPlaybackHls() constructs at module load (the crash that failed the gate)', async () => {
    const { createPlaybackHls } = require('../src/features/playback/hls/index.js');
    hls = createPlaybackHls({ get: db.get, all: db.all, run: db.run, env: { PLAYBACK_SIGNING_SECRET: 'boot-test', HLS_ALLOW_LOCAL_STORAGE: '1', HLS_STORAGE_DIR: path.join(tmp, 'store') } });
    return 'constructed';
  });

  if (hls) {
    const ep = 'boot-ep-' + Date.now();
    await step('schema creation on the real dialect', async () => {
      await hls.jobs.ensureSchema();
      return 'transcode_jobs + episode_hls';
    });
    await step('enqueue / claim / heartbeat / cancel', async () => {
      const out = await hls.jobs.enqueue({ episodeId: ep, sourceUrl: '/media/x.mp4', sourceKey: 'media/x.mp4' });
      if (!out.job) throw new Error('enqueue produced no job');
      const claimed = await hls.jobs.claim({ workerId: 'boot-worker', leaseMs: 60000 });
      if (!claimed || claimed.id !== out.job.id) throw new Error('claim did not return the queued job (affectedRows vs changes handling)');
      await hls.jobs.heartbeat(claimed.id, 'boot-worker', { progress: 0.4, stage: 'transcode' });
      const row = await hls.jobs.job(claimed.id);
      if (!row || !Number.isFinite(Number(row.progress)) || Math.abs(Number(row.progress) - 0.4) > 1e-6) throw new Error('progress was not written');
      if (!await hls.jobs.cancel(claimed.id)) throw new Error('cancel reported no change');
      return 'claim, progress and cancel all report changes';
    });
    await step('fail / retry / publish upsert', async () => {
      const out = await hls.jobs.enqueue({ episodeId: ep, sourceUrl: '/media/x.mp4', sourceKey: 'media/x.mp4' });
      const claimed = await hls.jobs.claim({ workerId: 'boot-worker', leaseMs: 60000 });
      const id = (claimed && claimed.id) || out.job.id;
      const first = await hls.jobs.fail(id, 'boot failure');
      if (!['retry', 'failed'].includes(first.status)) throw new Error('fail returned ' + first.status);
      const row = { manifestKey: 'media/x.hls/master.m3u8', prefix: 'media/x.hls/', sourceKey: 'media/x.mp4', sourceHash: 'abc', ladder: [], durationSeconds: 1, renditions: 1, totalBytes: 1 };
      // fail() put the job back into 'retry'; a publish only happens for a job a
      // worker holds, so claim it again before succeeding (the fail/retry path
      // above is what this step is proving, not a publish out of retry).
      await hls.jobs.claim({ workerId: 'boot-worker', leaseMs: 60000 });
      await hls.jobs.succeed(id, row);
      if (!await hls.jobs.forEpisode(ep)) throw new Error('publish row not written');
      await hls.jobs.succeed(id, { ...row, totalBytes: 2 });
      return 'upsert on an existing episode row';
    });
    await step('list with a bound LIMIT', async () => {
      const rows = await hls.jobs.list({ episodeId: ep, limit: 5 });
      if (!Array.isArray(rows)) throw new Error('list did not return rows');
      return `${rows.length} row(s)`;
    });
    await step('no MariaDB-only syntax in the module or its migration', async () => {
      const bad = [];
      const scan = (file) => {
        // Comments describe the rule they forbid; scan code only.
        const src = fs.readFileSync(file, 'utf8')
          .split('\n')
          .filter((l) => !/^\s*(\/\/|\*|\/\*|--)/.test(l))
          .join('\n');
        const patterns = [
          [/CREATE\s+(?:UNIQUE\s+)?INDEX\s+IF\s+NOT\s+EXISTS/i, 'CREATE INDEX IF NOT EXISTS'],
          [/DROP\s+INDEX\s+IF\s+EXISTS/i, 'DROP INDEX IF EXISTS'],
          [/ALTER\s+TABLE[^;'"]*\b(?:ADD|DROP)\s+(?:COLUMN\s+)?IF\s+(?:NOT\s+)?EXISTS/i, 'ALTER TABLE ... IF (NOT) EXISTS'],
          [/^\s*DELIMITER\b/m, 'DELIMITER'],
          [/^\s*USE\s+[`\w]/m, 'USE'],
          [/INSERT\s+OR\s+REPLACE/i, 'INSERT OR REPLACE'],
        ];
        for (const [re, name] of patterns) if (re.test(src)) bad.push(`${path.basename(file)}: ${name}`);
      };
      const walk = (dir) => {
        for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
          const full = path.join(dir, e.name);
          if (e.isDirectory()) walk(full);
          else if (/\.(js|mjs|sql)$/.test(e.name)) scan(full);
        }
      };
      walk(path.join(ROOT, 'src/features/playback'));
      const mig = path.join(ROOT, 'migrations/0021_playback_hls.sql');
      if (fs.existsSync(mig)) scan(mig);
      if (bad.length) throw new Error(bad.join('; '));
      return 'clean';
    });
  }

  const port = 18000 + Math.floor(Math.random() * 900);
  const child = spawn(process.execPath, ['src/server.js'], {
    cwd: ROOT,
    env: { ...process.env, PORT: String(port), DB_PATH: process.env.DB_PATH, AUTH_DEV_MODE: '1', JWT_SECRET: 'boot-test-secret', ADMIN_TOKEN: 'boot-admin', PLAYBACK_SIGNING_SECRET: 'boot-test', HLS_ALLOW_LOCAL_STORAGE: '1', HLS_STORAGE_DIR: path.join(tmp, 'store2') },
    stdio: ['ignore', 'pipe', 'pipe'],
  });
  let out = '';
  child.stdout.on('data', (d) => { out += d.toString(); });
  child.stderr.on('data', (d) => { out += d.toString(); });
  const started = await new Promise((resolve) => {
    let settled = false;
    const done = (v) => { if (!settled) { settled = true; resolve(v); } };
    child.on('exit', (code) => done({ ok: false, detail: `server exited ${code}: ${out.split('\n').filter(Boolean).slice(-4).join(' | ')}` }));
    const tick = async () => {
      try {
        const r = await fetch(`http://127.0.0.1:${port}/health`);
        if (r.ok) return done({ ok: true, detail: 'GET /health 200' });
      } catch { /* not up yet */ }
      if (!settled) setTimeout(tick, 250);
    };
    tick();
    setTimeout(() => done({ ok: false, detail: 'server did not answer /health in 20 s: ' + out.slice(-300) }), 20000);
  });
  child.kill('SIGKILL');
  results.push({ name: 'the real server boots and answers /health', ...started });
  log(`${started.ok ? 'ok   ' : 'FAIL '} the real server boots and answers /health${started.detail ? '  — ' + started.detail : ''}`);

  fs.rmSync(tmp, { recursive: true, force: true });
  return results;
}

if (process.argv[1] && process.argv[1].endsWith('boot-playback.mjs')) {
  const r = await bootPlaybackCheck();
  const failed = r.filter((x) => !x.ok);
  console.log(failed.length ? `\n${failed.length} boot check(s) FAILED` : '\nboot checks passed');
  try { await require('../src/db').close(); } finally { await dropTestDatabase(); }
  process.exit(failed.length ? 1 : 0);
}
