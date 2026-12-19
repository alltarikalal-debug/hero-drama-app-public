#!/usr/bin/env node
// Turn `flutter test --reporter=json` into a log a person can read, with one
// property that the github reporter does not hold: when a test fails, its name,
// its expected, its actual and its stack are all in the output, whatever the
// concurrency. The github reporter prints one group per test and relies on the
// group markers being sequential; with --concurrency=2 they interleave, groups
// come out empty or unclosed, and a failing test's own output can vanish. On
// 2026-12-08 that cost a build: 1 of 1,749 failed and the log did not say which.
//
// The json reporter emits one event per line, so nothing depends on ordering.
//
// Usage: flutter test --reporter=json ... | MIN_TESTS=<n> node scripts/test-report.mjs
// Exit code: 1 if any test failed, if fewer than MIN_TESTS tests passed, or if
// the stream ended without a done event. 0 otherwise.
import { createInterface } from 'node:readline';

const tests = new Map();   // id -> { suite, name, hidden, skipped, result }
const errors = new Map();  // id -> [{ error, stack, isFailure }]
const prints = new Map();  // id -> [message]  (the exception detail lives here)
const suites = new Map();  // id -> path
let sawDone = false;
let doneSuccess = null;

const shortPath = (p) => (p || '').replace(/^file:\/\//, '').replace(/^.*?\/short-drama-mobile\//, '');

const rl = createInterface({ input: process.stdin, crlfDelay: Infinity });
for await (const line of rl) {
  if (!line.startsWith('{')) continue;   // stray warnings are printed by flutter outside the stream
  let e;
  try { e = JSON.parse(line); } catch { continue; }
  switch (e.type) {
    case 'suite':
      suites.set(e.suite.id, e.suite.path);
      break;
    case 'testStart':
      tests.set(e.test.id, {
        suite: suites.get(e.test.suiteID) || e.test.root_url || '',
        name: e.test.name,
        hidden: !!e.test.hidden,
        skipped: !!e.test.skip,
        result: null,
      });
      break;
    case 'print': {
      // The json reporter sends a failing test's exception detail as print
      // events, not in the error event: the error body is often only
      // "Test failed. See exception logs above." On 2026-12-09 that is exactly
      // what a build log carried - the test's name and nothing else - because
      // this script dropped the print stream. A failure must always show its
      // expected and actual, so the prints are kept per test and printed with
      // the failure.
      const list = prints.get(e.testID) || [];
      list.push(e.message || '');
      prints.set(e.testID, list);
      break;
    }
    case 'error': {
      const list = errors.get(e.testID) || [];
      list.push({ error: e.error || '', stack: e.stackTrace || '', isFailure: e.isFailure });
      errors.set(e.testID, list);
      break;
    }
    case 'testDone': {
      const t = tests.get(e.testID);
      if (t) { t.result = e.result; t.hidden = e.hidden || t.hidden; t.skipped = t.skipped || e.skipped; }
      break;
    }
    case 'done':
      sawDone = true;
      doneSuccess = e.success;
      break;
  }
}

let passed = 0, failed = 0, skipped = 0;
const failures = [];
for (const [id, t] of tests) {
  // A hidden test is normally the "loading <file>" pseudo-test and carries no
  // result of its own. But when a file fails to LOAD, that is exactly the test
  // the error lands on - and skipping hidden tests before reading the errors
  // made the run exit non-zero with "0 failed" and no name at all. That is the
  // silent failure this script exists to prevent, so a hidden test with an
  // error is reported like any other.
  const hiddenErrs = errors.get(id) || [];
  if (t.hidden) {
    if (hiddenErrs.length === 0) continue;
    failed++;
    failures.push({ ...t, id, errs: hiddenErrs });
    continue;
  }
  const errs = hiddenErrs;
  if (t.result === 'failure' || t.result === 'error' || errs.some((x) => x.isFailure)) {
    failed++;
    failures.push({ ...t, id, errs });
  } else if (t.skipped || t.result === 'skipped') {
    skipped++;
  } else {
    passed++;
  }
}

for (const f of failures) {
  console.log('');
  const name = f.hidden ? `${f.name} (the file did not load)` : f.name;
  console.log(`FAIL ${shortPath(f.suite)}: ${name}`);
  for (const msg of prints.get(f.id) || []) {
    const body = String(msg).trim();
    if (body) console.log(body.split('\n').map((l) => '  ' + l).join('\n'));
  }
  for (const e of f.errs) {
    const body = e.error.trim();
    if (body) console.log(body.split('\n').map((l) => '  ' + l).join('\n'));
    const stack = e.stack.trim();
    if (stack) console.log(stack.split('\n').map((l) => '  ' + l).join('\n'));
  }
}
// An error whose test id matched no test is still a failure and must say so:
// a silent one is the disease this script exists to cure.
const known = new Set(tests.keys());
for (const [id, errs] of errors) {
  if (known.has(id)) continue;
  console.log('');
  console.log(`FAIL (unattributed test id ${id})`);
  for (const e of errs) {
    const body = String(e.error || '').trim();
    if (body) console.log(body.split('\n').map((l) => '  ' + l).join('\n'));
  }
  failed++;
}
console.log('');
console.log(`${passed} passed, ${failed} failed, ${skipped} skipped`);
// A suite that collects fewer tests than it should cannot fail for the ones it
// never ran, and it exits 0 while doing it: a mistyped --exclude-tags, or a
// rename that stops matching the file, is a green build that tested nothing.
// The floor comes from the workflow step, which knows how many tests it owns.
const minTests = Number(process.env.MIN_TESTS || '0');
if (passed < minTests) {
  console.log(`only ${passed} tests passed and this step requires at least ${minTests}: `
    + 'the suite collected fewer tests than it should, so a green result would mean nothing');
  process.exit(1);
}
if (!sawDone) {
  console.log('the test stream ended without a done event: the run did not finish cleanly');
  process.exit(1);
}
process.exit(failed > 0 || doneSuccess === false ? 1 : 0);
