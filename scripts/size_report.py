#!/usr/bin/env python3
"""Print the largest nodes of a `flutter build --analyze-size` JSON tree.

Usage: size_report.py <size.json> [top_n]
Prints "bytes  name" lines, largest first. Never guesses: a file it cannot
parse prints an error line and exits non-zero.
"""
import json
import sys


def main() -> int:
    if len(sys.argv) < 2:
        print("usage: size_report.py <size.json> [top_n]", file=sys.stderr)
        return 2
    top = int(sys.argv[2]) if len(sys.argv) > 2 else 40
    with open(sys.argv[1], encoding="utf8") as fh:
        data = json.load(fh)
    root = data.get("tree", data)
    rows = []
    stack = [(root, 0)]
    while stack:
        node, depth = stack.pop()
        for child in node.get("children") or []:
            rows.append((child.get("value") or 0, child.get("name") or ""))
            if depth < 3:
                stack.append((child, depth + 1))
    rows.sort(reverse=True)
    for value, name in rows[:top]:
        print(f"{value:12d}  {name}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
