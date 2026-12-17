#!/usr/bin/env bash
# The whole test suite, run so that it cannot report a green it did not finish.
#
# Why this exists: `flutter test test/` in one invocation stalled on this box
# after 1188 tests with the runner process idle and no test isolate alive - the
# file it stopped on passes alone in under a second, so the hang was the runner,
# not a test. A suite that hangs is a suite nobody runs to the end, and the way
# that gets reported is as a green that was never finished.
#
# So every run here is bounded twice:
#   - a chunk of files gets CHUNK_TIMEOUT seconds, and a chunk that overruns or
#     fails is split into per-file runs, so one bad file cannot hide the rest;
#   - every single file gets FILE_TIMEOUT seconds and its own verdict line.
# The verdict file is the record: one line per test file, pass/fail/timeout. A
# timeout is a failure, never a skip. Exit status is 1 if any file is not pass.
#
# Env:
#   CHUNK=38            files per chunk
#   CHUNK_TIMEOUT=300   seconds a chunk may take
#   FILE_TIMEOUT=180    seconds one file may take
#   EXCLUDE=survey      tags excluded from the run
#   OUT=/tmp/suite       where the logs and verdict.tsv land
#   FILES=              optional file list to run instead of every test file
set -uo pipefail

cd "$(dirname "$0")/../short-drama-mobile" || exit 2

FLUTTER=${FLUTTER:-flutter}
CHUNK=${CHUNK:-38}
CHUNK_TIMEOUT=${CHUNK_TIMEOUT:-300}
FILE_TIMEOUT=${FILE_TIMEOUT:-180}
EXCLUDE=${EXCLUDE:-survey}
OUT=${OUT:-/tmp/suite}

mkdir -p "$OUT"
verdict="$OUT/verdict.tsv"
: > "$verdict"

if [ -n "${FILES:-}" ]; then
  mapfile -t files < "${FILES}"
else
  mapfile -t files < <(find test -name '*_test.dart' | sort)
fi
total=${#files[@]}
echo "suite: $total files, chunk=$CHUNK chunk_timeout=${CHUNK_TIMEOUT}s file_timeout=${FILE_TIMEOUT}s"

run_file() {
  local f=$1 log="$OUT/file_$(echo "$f" | tr '/ ' '__').log"
  timeout "$FILE_TIMEOUT" "$FLUTTER" test --exclude-tags "$EXCLUDE" "$f" > "$log" 2>&1
  local rc=$?
  local verdict_word=pass
  [ $rc -eq 124 ] && verdict_word=timeout
  [ $rc -ne 0 ] && [ $rc -ne 124 ] && verdict_word=fail
  printf '%s\t%s\n' "$f" "$verdict_word" >> "$verdict"
  [ "$verdict_word" = pass ] || echo "  $verdict_word $f (see $log)"
}

i=0
while [ $i -lt $total ]; do
  chunk=( "${files[@]:i:CHUNK}" )
  n=$((i + CHUNK))
  [ $n -gt $total ] && n=$total
  label="$((i + 1))-$n"
  log="$OUT/chunk_$label.log"
  echo "chunk $label of $total"
  timeout "$CHUNK_TIMEOUT" "$FLUTTER" test --exclude-tags "$EXCLUDE" "${chunk[@]}" > "$log" 2>&1
  rc=$?
  if [ $rc -eq 0 ]; then
    for f in "${chunk[@]}"; do printf '%s\tpass\n' "$f" >> "$verdict"; done
  else
    # A chunk that failed or hung tells us nothing about which file did it, so
    # ask each file on its own, under its own bound.
    echo "  chunk exited $rc: splitting into per-file runs"
    for f in "${chunk[@]}"; do run_file "$f"; done
  fi
  i=$n
done

pass=$(grep -c $'\tpass$' "$verdict" || true)
fail=$(grep -c $'\tfail$' "$verdict" || true)
slow=$(grep -c $'\ttimeout$' "$verdict" || true)
echo "VERDICT files=$total pass=$pass fail=$fail timeout=$slow"
grep -v $'\tpass$' "$verdict" | sed 's/^/  NOT PASS: /' || true
[ "$fail" -eq 0 ] && [ "$slow" -eq 0 ] || exit 1
