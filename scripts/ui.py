#!/usr/bin/env python3
"""Read a uiautomator dump and answer questions about the labels on screen.

Labels are matched case-insensitively against both `text` and `content-desc`,
because Flutter publishes its widget labels through content-desc on some
versions and text on others. A query may be a list separated by |, meaning
"any of these".

Commands:
  labels FILE            print one label per line (text or content-desc)
  count FILE             print the number of nodes carrying a label
  has FILE QUERY         exit 0 and print the match if found, exit 1 if not
  center FILE QUERY      print "x y" for the centre of the first match
"""
import html
import re
import sys

NODE = re.compile(r"<node [^>]*>")
ATTR = re.compile(r'(\w[\w-]*)="([^"]*)"')
BOUNDS = re.compile(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]")


def nodes(path):
    try:
        raw = open(path, encoding="utf8", errors="ignore").read()
    except OSError:
        return
    for tag in NODE.findall(raw):
        attrs = dict(ATTR.findall(tag))
        text = html.unescape(attrs.get("text", ""))
        desc = html.unescape(attrs.get("content-desc", ""))
        label = (text + " " + desc).strip()
        if not label:
            continue
        m = BOUNDS.search(attrs.get("bounds", ""))
        box = tuple(map(int, m.groups())) if m else None
        yield label, box, attrs


def main():
    if len(sys.argv) < 3:
        sys.exit("usage: ui.py <labels|count|has|center> FILE [QUERY]")
    cmd, path = sys.argv[1], sys.argv[2]
    query = sys.argv[3] if len(sys.argv) > 3 else ""

    if cmd == "labels":
        for label, box, _ in nodes(path):
            print(f"{label}  {box}")
        return 0

    if cmd == "count":
        print(sum(1 for _ in nodes(path)))
        return 0

    wanted = [q.strip().lower() for q in query.split("|") if q.strip()]
    if not wanted:
        sys.exit("empty query")

    for label, box, _ in nodes(path):
        low = label.lower()
        if any(w in low for w in wanted):
            if cmd == "has":
                print(f"matched {label!r} at {box}")
                return 0
            if cmd == "center":
                if not box:
                    continue
                x = (box[0] + box[2]) // 2
                y = (box[1] + box[3]) // 2
                print(f"{x} {y}")
                return 0
    return 1


if __name__ == "__main__":
    sys.exit(main())
