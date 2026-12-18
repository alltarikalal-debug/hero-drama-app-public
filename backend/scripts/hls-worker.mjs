#!/usr/bin/env node
/**
 * HLS transcode worker — the scripts/ entry the supervisor starts.
 *
 *   node scripts/hls-worker.mjs
 *
 * Run it as its own process, next to the web service, not inside it: a
 * 40-minute episode occupies this process for minutes per rung, and request
 * handling must stay free. Stop it with SIGTERM/SIGINT; the current job's
 * lease expires and another worker (or this one on restart) reclaims it.
 *
 * If HLS storage is not configured this process does not pretend to work: it
 * says what is missing, fails any job it claims with that reason, and exits
 * non-zero so the supervisor shows it as unhealthy instead of green.
 */
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const { get, all, run } = require('../src/db');
const { createWorker } = require('../src/features/playback/hls/worker');
const { storageFromEnv } = require('../src/features/playback/hls/storage');

const resolved = storageFromEnv(process.env);
if (!resolved.storage) {
  console.error(`[hls] refusing to start: storage is not configured (missing ${resolved.missing.join(', ')}).`);
  console.error('[hls] set the R2 variables, or HLS_ALLOW_LOCAL_STORAGE=1 for a local development run.');
  process.exit(2);
}

const concurrency = parseInt(process.env.HLS_WORKER_CONCURRENCY || '1', 10) || 1;
const worker = createWorker({ get, all, run });
const running = worker.start({ concurrency });
console.log(`[hls] worker ${worker.workerId} started (concurrency ${concurrency}, storage ${worker.storage.name})`);

let stopping = false;
const stop = (signal) => {
  if (stopping) return;
  stopping = true;
  console.log(`[hls] ${signal} received: finishing the current job, then exiting`);
  running.stop();
  // Give the in-flight ffmpeg a moment; the lease makes a hard exit safe.
  setTimeout(() => process.exit(0), 5000).unref();
};
process.on('SIGTERM', () => stop('SIGTERM'));
process.on('SIGINT', () => stop('SIGINT'));
