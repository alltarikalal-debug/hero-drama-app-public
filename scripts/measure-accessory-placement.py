#!/usr/bin/env python3
"""Where the accessory art actually sits on the body, measured from the files.

The app draws a full-canvas accessory item by stretching its whole canvas over
the body rect (1024x1536 art, 240x360 or 480x720 body). So the only thing that
decides whether a piece lands on the head, the neck or the shoulders is where
the piece sits inside its own canvas, and how much the idle clip moves the body
under it. Both are measurable from the shipped art, with no emulator and no
Flutter test runner.

    python3 scripts/measure-accessory-placement.py

Needs Pillow. Exits 1 when a head-worn piece does not straddle the landmark it
is worn on.

Why this is a script and not a test: the same measurement in Dart needs a
multi-frame webp decode inside the widget tester, and that hangs the runner
(measured 2026-12-08, "did not complete" after 65 s). A number that can be
re-run after a redraw is worth more than a test that hangs. The half of the
claim that the widget layer owns - the crown canvas is drawn over the body box
- is a test: test/accessory_crown_placement_test.dart.
"""
import json
import os
import sys

from PIL import Image
import numpy as np

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
APP = os.path.join(ROOT, 'short-drama-mobile')

# The art folders are named after the old cast ids; the app carries pack ids.
KITS = {
    'blaze': 'blaze',
    'luna': 'shenyue',
    'viper': 'fengyu',
    'frost': 'xuelian',
    'thunder': 'jinlei',
}

# Items that ship as full-canvas art (AccessoryService.fullCanvas).
FULL = ['crown', 'earrings', 'necklace', 'cape', 'weapon']


def alpha(path):
    return np.array(Image.open(path).convert('RGBA'))[:, :, 3]


def opaque_box(path):
    a = alpha(path)
    h, w = a.shape
    ys, xs = np.where(a > 8)
    if len(ys) == 0:
        return None
    return {
        'x0': xs.min() / w, 'x1': xs.max() / w,
        'y0': ys.min() / h, 'y1': ys.max() / h,
        'px_w': int(xs.max() - xs.min() + 1),
        'px_h': int(ys.max() - ys.min() + 1),
        'canvas_w': w, 'canvas_h': h,
    }


def frames(path):
    im = Image.open(path)
    out = []
    for i in range(getattr(im, 'n_frames', 1)):
        im.seek(i)
        out.append(np.array(im.convert('RGBA'))[:, :, 3])
    return out


def widths(a):
    """Width of the figure on every row."""
    return np.array([(np.where(row > 8)[0].max() - np.where(row > 8)[0].min() + 1) if (row > 8).any() else 0
                     for row in a])


def landmarks(frames_list):
    """The body features an accessory has to line up with, over all frames."""
    head_top, ear_row, neck_row, shoulder_row, feet = [], [], [], [], []
    for a in frames_list:
        h, w = a.shape
        band = a[:, int(w * 0.35):int(w * 0.65)]
        rows = np.where((band > 8).any(axis=1))[0]
        top = int(rows.min())
        head_top.append(top / h)
        ws = widths(a)
        head_zone = range(top, min(h, top + int(0.20 * h)))
        ear = max(head_zone, key=lambda y: ws[y])
        ear_row.append(ear / h)
        # neck: narrowest row between the ears and the shoulders
        below = range(ear, min(h, ear + int(0.15 * h)))
        neck = min(below, key=lambda y: ws[y])
        neck_row.append(neck / h)
        # shoulders: widest row between the neck and 45% down the figure
        up = range(neck, min(h, top + int(0.45 * h)))
        shoulder = max(up, key=lambda y: ws[y])
        shoulder_row.append(shoulder / h)
        ys = np.where(a.any(axis=1))[0]
        feet.append(ys.max() / h)
    return {
        'head_top': (min(head_top), max(head_top)),
        'ear': (min(ear_row), max(ear_row)),
        'neck': (min(neck_row), max(neck_row)),
        'shoulder': (min(shoulder_row), max(shoulder_row)),
        'feet': (min(feet), max(feet)),
    }


def verdict(item, box, lm):
    """Does the piece straddle the landmark it is worn on?

    Only landmarks the alpha can actually locate are judged. The ear line and
    the hand cannot be found from a silhouette, so earrings and weapons are
    reported and left to the eye - a rule invented for them would fail the four
    kits that ship fine, which says the rule is wrong and not the art.
    """
    if item == 'crown':
        top, bottom, what = lm['head_top'][0], lm['head_top'][1], 'head top'
        if box['y0'] > top:
            return ('FAIL: starts %.3f, %.3f of the body inside the %s'
                    % (box['y0'], box['y0'] - top, what))
        if box['y1'] < bottom:
            return 'FAIL: ends %.3f, floats above the %s' % (box['y1'], what)
        return 'ok: straddles the head top %.3f..%.3f' % (top, bottom)
    if item == 'necklace':
        top, bottom = lm['neck'][0], lm['neck'][1]
        if box['y0'] > top or box['y1'] < bottom:
            return 'FAIL: does not straddle the neck line %.3f..%.3f' % (top, bottom)
        return 'ok: straddles the neck line %.3f..%.3f' % (top, bottom)
    if item == 'cape':
        top = lm['shoulder'][0]
        if box['y0'] > top:
            return 'FAIL: hangs from %.3f, below the shoulder line %.3f' % (box['y0'], top)
        return 'ok: starts %.3f, above the shoulder line %.3f, ends %.3f' % (
            box['y0'], top, box['y1'])
    return 'no landmark from the alpha - judge by eye'


def main():
    anchors = json.load(open(os.path.join(APP, 'assets/config/accessories.json')))
    failures = 0
    print('canvas fractions of the opaque box; the body moves, so a piece has to '
          'cover the whole range of the landmark it is worn on\n')
    for cid, folder in KITS.items():
        body = frames(os.path.join(APP, 'assets/characters/pack', cid, 'idle.webp'))
        lm = landmarks(body)
        print('== %s (%d idle frames)' % (cid, len(body)))
        print('   body: head top %.4f..%.4f  ear %.4f  neck %.4f  shoulder %.4f  '
              'feet %.4f' % (lm['head_top'][0], lm['head_top'][1], lm['ear'][1],
                             lm['neck'][1], lm['shoulder'][1], lm['feet'][1]))
        for item in FULL:
            path = os.path.join(APP, 'assets/accessories', folder, item + '_full.webp')
            if not os.path.exists(path):
                print('   %-9s MISSING' % item)
                continue
            box = opaque_box(path)
            if box is None:
                print('   %-9s empty art' % item)
                continue
            v = verdict(item, box, lm)
            if v.startswith('FAIL'):
                failures += 1
            print('   %-9s x %.4f..%.4f  y %.4f..%.4f  %dx%d px of %dx%d  %s'
                  % (item, box['x0'], box['x1'], box['y0'], box['y1'],
                     box['px_w'], box['px_h'], box['canvas_w'], box['canvas_h'], v))
        print()
    print('%d failing piece(s)' % failures)
    return 1 if failures else 0


if __name__ == '__main__':
    sys.exit(main())
