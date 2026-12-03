#!/usr/bin/env python3
"""check_clip.py — verify one redrawn clip against the acceptance metrics.

Usage: python3 check_clip.py <clip.webp> [clip2.webp ...]
Metrics (per agent-workspace/requests/clip-consistency-2026-12-02.md):
  - canvas 240x360, 12 frames
  - union bbox (alpha>20 over all frames): height 300-314
  - bottom gap 20-26 px (union bottom at y=337, i.e. gap = 360-(y1+1))
  - side margins >= 10 px each side
  - first frame == last frame (loop seam), mean abs diff
  - file size under ~160 KB (reported, not a hard fail)
Exit 0 only if every clip passes every hard metric.
"""
import sys, os
import numpy as np
from PIL import Image

def check(path):
    size = os.path.getsize(path)
    im = Image.open(path)
    frames = []
    try:
        while True:
            frames.append(im.convert('RGBA'))
            im.seek(im.tell() + 1)
    except EOFError:
        pass
    w, h = frames[0].size
    u = [10**9, 10**9, -1, -1]
    for fr in frames:
        a = np.array(fr)[:, :, 3]
        ys, xs = np.where(a > 20)
        if len(xs) == 0:
            continue
        u[0] = min(u[0], int(xs.min())); u[1] = min(u[1], int(ys.min()))
        u[2] = max(u[2], int(xs.max())); u[3] = max(u[3], int(ys.max()))
    uh = u[3] - u[1] + 1
    gap = h - (u[3] + 1)
    ml, mr = u[0], w - 1 - u[2]
    diff = float(np.abs(np.array(frames[0]).astype(int) - np.array(frames[-1]).astype(int)).mean())
    res = {
        'file': os.path.basename(path), 'bytes': size, 'canvas': f'{w}x{h}',
        'frames': len(frames), 'union_h': uh, 'bottom_gap': gap,
        'side_l': ml, 'side_r': mr, 'loop_diff': round(diff, 3),
    }
    ok = (w == 240 and h == 360 and len(frames) == 12 and 300 <= uh <= 314
          and 20 <= gap <= 26 and ml >= 10 and mr >= 10 and diff < 0.5)
    res['PASS'] = bool(ok)
    return res

if __name__ == '__main__':
    allok = True
    for p in sys.argv[1:]:
        r = check(p)
        print(f"{r['file']:32s} {r['canvas']} f={r['frames']:2d} union_h={r['union_h']:3d} "
              f"gap={r['bottom_gap']:2d} sides={r['side_l']}/{r['side_r']} loop={r['loop_diff']:.3f} "
              f"{r['bytes']//1024}KB {'PASS' if r['PASS'] else 'FAIL'}")
        allok = allok and r['PASS']
    sys.exit(0 if allok else 1)
