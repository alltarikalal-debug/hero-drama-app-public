// D9: changing the wheel's segment count used to save a mismatched weights array
// and the server answered 400 "wheel_weights length (8) must equal
// wheel_segments length (3)", so the segment count could not be changed at all.
import { readFileSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const html = readFileSync(path.join(here, '..', 'public', 'admin', 'index.html'), 'utf8');
let failures = 0;
const check = (ok, msg) => { if (!ok) { failures += 1; console.log('FAIL ' + msg); } else { console.log('ok   ' + msg); } };

check(/const segs = parseIntCsv\(\$\('lab_wheel_segments'\)\.value\)/.test(html), 'the segments are parsed once, before the body is built');
check(/w\.length !== segs\.length/.test(html), 'a segments/weights length mismatch is repaired before saving');
check(/Weights set to even/.test(html), 'the owner is told when the weights were reset');
console.log(failures === 0 ? '\nall checks passed' : `\n${failures} failed`);
process.exit(failures === 0 ? 0 : 1);
