#!/usr/bin/env python3
"""Regenerate assets/config/episode_durations.json from the bundled video files.

The mock catalogue reported 50 s for every episode while the bundled files run
75 s (one runs 86 s). Anything that reads an episode's length - progress bars,
completion rules, the Arena's per-episode coin rate - was reading a number a
third too small. This script makes the reported length the measured length.

Run from the app root, with ffprobe on PATH (it is on the CI image):

    python3 scripts/gen_episode_durations.py

The file is committed so a build never depends on ffprobe, and regenerating it
is the only way it changes.
"""
import json
import os
import subprocess
import sys

OUT = "assets/config/episode_durations.json"
# (directory, sample only): the sample clip stands in for episodes with no file.
ROOTS = [("assets/episodes", False), ("assets/mock", True)]


def duration(path):
    out = subprocess.run(
        [
            "ffprobe", "-v", "error",
            "-show_entries", "format=duration",
            "-of", "default=nw=1:nk=1",
            path,
        ],
        capture_output=True,
        text=True,
        check=True,
    )
    return round(float(out.stdout.strip()), 3)


def main():
    table = {}
    for directory, sample_only in ROOTS:
        if not os.path.isdir(directory):
            continue
        for name in sorted(os.listdir(directory)):
            if not name.endswith(".mp4"):
                continue
            if sample_only and name != "sample.mp4":
                continue
            table[name[:-4]] = duration(os.path.join(directory, name))
    with open(OUT, "w", encoding="utf-8") as f:
        json.dump(dict(sorted(table.items())), f, indent=2)
        f.write("\n")
    print("wrote %s: %d entries" % (OUT, len(table)))


if __name__ == "__main__":
    sys.exit(main())
