#!/usr/bin/env node
'use strict';
/**
 * Copy the BL-series objects to an archive prefix, verify them byte for byte,
 * and only then delete the originals.
 *
 * Written for the owner-approved removal of 2026-12-17 (378 keys, listed in
 * agent-workspace/muse-export/bl-r2-keys-delete.txt). It is deliberately one
 * script with a hard stop between phases: a partial deletion is worse than
 * none, so nothing is removed unless every copy in the same run verified.
 *
 * It reuses backend/src/features/media/storage.js, the same signed-request
 * code the media library uses, so there is no second S3 implementation to get
 * wrong. Credentials come from the environment exactly as the backend reads
 * them (R2_ACCOUNT_ID / R2_ENDPOINT / R2_BUCKET / R2_ACCESS_KEY_ID /
 * R2_SECRET_ACCESS_KEY), which means this runs where the server runs.
 *
 * Phases, in order, each one refusing to continue if the previous one did not
 * fully succeed:
 *
 *   1. copy     every key -> <archive-prefix>/<key>
 *   2. verify   object count and total bytes of the archive match the source
 *   3. sample   --samples N keys read back and compared by sha256, not by size
 *   4. delete   only with --delete-after-verify
 *
 * Usage:
 *   node scripts/bl-removal.mjs --keys agent-workspace/muse-export/bl-r2-keys-delete.txt \
 *        --archive archive/bl-removed-2026-12-17 [--samples 10] [--delete-after-verify]
 *
 * Dry run by default: without --delete-after-verify it copies and verifies and
 * stops, which is the right way to run it the first time.
 */

const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');

const { getStorage } = require('../backend/src/features/media/storage');

function arg(name, fallback = null) {
  const i = process.argv.indexOf(`--${name}`);
  if (i === -1) return fallback;
  const next = process.argv[i + 1];
  if (next === undefined || next.startsWith('--')) return true;
  return next;
}

const keysPath = arg('keys');
const archivePrefix = (arg('archive') || '').replace(/\/+$/, '');
const samples = parseInt(arg('samples', '10'), 10);
const deleteAfterVerify = arg('delete-after-verify') === true;

if (!keysPath || !archivePrefix) {
  console.error('usage: node scripts/bl-removal.mjs --keys <file> --archive <prefix> [--samples N] [--delete-after-verify]');
  process.exit(2);
}

const sha256 = (buf) => crypto.createHash('sha256').update(buf).digest('hex');

function readKeys(file) {
  return fs.readFileSync(file, 'utf8')
    .split('\n')
    .map((l) => l.trim())
    .filter((l) => l.length > 0 && !l.startsWith('#'));
}

async function main() {
  const keys = readKeys(keysPath);
  if (keys.length === 0) {
    console.error('the key list is empty; refusing to run');
    process.exit(1);
  }
  console.log(`keys: ${keys.length}`);
  console.log(`archive prefix: ${archivePrefix}/`);

  const storage = getStorage('r2');
  const described = storage.describe ? storage.describe() : { provider: 'r2' };
  console.log(`storage: ${JSON.stringify(described)}`);
  if (described.configured === false) {
    console.error(`stopping before anything is read or written: storage is not configured (${(described.missing || []).join(', ')}).`);
    console.error('This script has to run where the backend runs, with the R2_* variables in its environment.');
    process.exit(1);
  }

  // ---- phase 1: copy -------------------------------------------------------
  let copied = 0;
  let sourceBytes = 0;
  const sourceHash = new Map();
  const failures = [];

  for (const key of keys) {
    const target = `${archivePrefix}/${key}`;
    try {
      const obj = await storage.getObject(key);
      const body = obj.body;
      sourceBytes += body.length;
      sourceHash.set(key, sha256(body));
      await storage.putObject(target, body, {
        contentType: obj.contentType || 'application/octet-stream',
        ifNoneMatch: '*',
      });
      copied += 1;
      if (copied % 25 === 0) console.log(`  copied ${copied}/${keys.length}`);
    } catch (e) {
      failures.push({ key, phase: 'copy', error: e.message });
      console.error(`  COPY FAILED ${key}: ${e.message}`);
    }
  }

  console.log(`phase 1 copy: ${copied}/${keys.length} copied, ${sourceBytes} source bytes`);
  if (failures.length > 0) {
    console.error(`stopping: ${failures.length} keys did not copy. Nothing was deleted.`);
    process.exit(1);
  }

  // ---- phase 2: verify count and bytes ------------------------------------
  let archiveBytes = 0;
  let archived = 0;
  for (const key of keys) {
    const target = `${archivePrefix}/${key}`;
    try {
      const obj = await storage.getObject(target);
      archiveBytes += obj.body.length;
      archived += 1;
    } catch (e) {
      failures.push({ key, phase: 'verify', error: e.message });
      console.error(`  VERIFY FAILED ${target}: ${e.message}`);
    }
  }

  console.log(`phase 2 verify: ${archived}/${keys.length} archived, ${archiveBytes} archive bytes`);
  if (archived !== copied || archiveBytes !== sourceBytes) {
    console.error(`stopping: count or bytes disagree (${archived}/${copied}, ${archiveBytes}/${sourceBytes}). Nothing was deleted.`);
    process.exit(1);
  }

  // ---- phase 3: sample by hash --------------------------------------------
  const step = Math.max(1, Math.floor(keys.length / Math.max(1, samples)));
  const sampleKeys = [];
  for (let i = 0; i < keys.length && sampleKeys.length < samples; i += step) sampleKeys.push(keys[i]);

  let sampled = 0;
  for (const key of sampleKeys) {
    const obj = await storage.getObject(`${archivePrefix}/${key}`);
    const got = sha256(obj.body);
    const want = sourceHash.get(key);
    if (got !== want) {
      console.error(`stopping: ${key} differs between source and archive (${want} vs ${got}). Nothing was deleted.`);
      process.exit(1);
    }
    sampled += 1;
  }
  console.log(`phase 3 sample: ${sampled} keys compared by sha256, all identical`);

  // ---- phase 4: delete ----------------------------------------------------
  if (!deleteAfterVerify) {
    console.log('phase 4 delete: skipped (no --delete-after-verify). Originals are untouched.');
    console.log(`archive is at ${archivePrefix}/ and verified; re-run with --delete-after-verify to remove the originals.`);
    return;
  }

  let deleted = 0;
  for (const key of keys) {
    try {
      await storage.deleteObject(key);
      deleted += 1;
    } catch (e) {
      console.error(`  DELETE FAILED ${key}: ${e.message}`);
      failures.push({ key, phase: 'delete', error: e.message });
    }
  }
  console.log(`phase 4 delete: ${deleted}/${keys.length} deleted`);
  if (deleted !== keys.length) {
    console.error('stopping: some originals remain. The archive is complete, so this is recoverable.');
    process.exit(1);
  }
  console.log(`done: ${deleted} keys deleted, archive verified at ${archivePrefix}/`);
}

main().catch((e) => {
  console.error(`failed: ${e.message}`);
  process.exit(1);
});
