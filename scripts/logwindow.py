#!/usr/bin/env python3
"""Print the slice of a logcat dump that follows a matched line.

Usage: logwindow.py LOGFILE PATTERN SECONDS

Prints every line from the first line matching PATTERN up to SECONDS after that
line's timestamp, so a capture can be judged by a time span rather than a line
count. A line count is what made a 40-line window fill with other packages'
noise and read as "the engine never started".

Exits 1 when PATTERN never appears: that means the capture does not cover the
event at all, which is a failure of the capture and not evidence about the app.
"""
import datetime
import re
import sys

LINE = re.compile(r'^(\d\d-\d\d \d\d:\d\d:\d\d\.\d\d\d)')


def main():
    if len(sys.argv) != 4:
        print(__doc__, file=sys.stderr)
        return 2
    path, pattern, secs = sys.argv[1], sys.argv[2], int(sys.argv[3])
    rx = re.compile(pattern)
    with open(path, errors='replace') as fh:
        lines = fh.readlines()
    start = None
    for i, line in enumerate(lines):
        m = LINE.match(line)
        if m and rx.search(line):
            start = (i, datetime.datetime.strptime(m.group(1), '%m-%d %H:%M:%S.%f'))
            break
    if start is None:
        print('NO MATCH: %r never appears in %s' % (pattern, path), file=sys.stderr)
        return 1
    idx, ts = start
    end = ts + datetime.timedelta(seconds=secs)
    out = []
    for line in lines[idx:]:
        m = LINE.match(line)
        if not m:
            out.append(line)
            continue
        if datetime.datetime.strptime(m.group(1), '%m-%d %H:%M:%S.%f') > end:
            break
        out.append(line)
    sys.stdout.write(''.join(out))
    return 0


if __name__ == '__main__':
    sys.exit(main())
