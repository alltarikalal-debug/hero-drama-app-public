#!/usr/bin/env node
// Convert one subtitle file to the WebVTT the app bundles as a mock asset.
//
//   node backend/scripts/subtitle-to-vtt.mjs <file.srt|.vtt|.ass> [--out PATH]
//
// With --out it writes WebVTT there (creating folders), otherwise it prints the
// WebVTT to stdout. The report line goes to stderr either way: format, cue
// count, first and last timecode, duration, and how many blocks were skipped.
//
// The app loads subtitle assets with rootBundle.loadString and hands the text to
// the player as text/vtt, so a bundled file has to be WebVTT. An .ass file
// dropped in as .vtt plays as garbage; convert it with this first.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { createRequire } from 'node:module';

// captions.js pulls in the database module; point it at a throwaway file so a
// conversion never touches the real database.
process.env.DB_PATH = path.join(os.tmpdir(), `subtitle-to-vtt-${process.pid}.db`);
const require = createRequire(import.meta.url);
const captions = require('../src/captions.js');

const args = process.argv.slice(2);
const file = args.find((a) => !a.startsWith('--'));
const outIdx = args.indexOf('--out');
const out = outIdx >= 0 ? args[outIdx + 1] : null;
if (!file) {
  console.error('usage: subtitle-to-vtt.mjs <file.srt|.vtt|.ass> [--out PATH]');
  process.exit(2);
}
const buf = fs.readFileSync(file);
const dec = captions.decodeUtf8Strict(buf);
if (dec.error) { console.error(`${file}: ${dec.error}`); process.exit(1); }
const rep = captions.subtitleReport(dec.text);
if (!rep.ok) { console.error(`${file}: ${rep.error}`); process.exit(1); }
const seconds = (rep.durationMs / 1000).toFixed(1);
console.error(`${path.basename(file)}: ${rep.format.toUpperCase()}, ${rep.cueCount} cues, ${rep.firstTimecode} to ${rep.lastTimecode}, ${seconds} s${rep.skippedBlocks ? `, ${rep.skippedBlocks} block(s) skipped` : ''}`);
if (out) {
  fs.mkdirSync(path.dirname(out), { recursive: true });
  fs.writeFileSync(out, rep.vtt);
  console.error(`wrote ${out}`);
} else {
  process.stdout.write(rep.vtt);
}
