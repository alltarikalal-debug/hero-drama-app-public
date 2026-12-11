"""Extend test/fixtures/fonts/CjkTestSubset.ttf without touching its glyphs.

Coverage = the old fixture exactly as it is, plus one glyph per character that
lib/**/*.dart uses and the old file lacks, taken from Droid Sans Fallback Full.
Merging (not re-subsetting) keeps every existing glyph byte-identical, so
goldens that draw existing characters do not move.

usage: python3 mk_fixture_merge.py OLD.ttf OUT.ttf
"""
import glob, hashlib, sys
from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.merge import Merger

SRC = '/usr/share/fonts/truetype/droid/DroidSansFallbackFull.ttf'
LIB = 'lib'

old, out = sys.argv[1], sys.argv[2]
oldc = set()
for t in TTFont(old)['cmap'].tables:
    oldc |= set(t.cmap)
want = set()
# lib/**/*.dart AND the arb files: the user-visible strings live in the arb,
# and a character only the arb uses (本, in the force-update message) was
# outside the fixture, which made that label unmeasurable rather than boxed.
for p in glob.glob(LIB + '/**/*.dart', recursive=True) + glob.glob(
        LIB + '/**/*.arb', recursive=True):
    for ch in open(p, encoding='utf-8').read():
        if ord(ch) > 0x7e:
            want.add(ord(ch))
need = sorted(want - oldc)

opts = subset.Options()
opts.recalc_timestamp = False
opts.drop_tables += ['DSIG']
f = subset.load_font(SRC, opts)
s = subset.Subsetter(options=opts)
s.populate(unicodes=need)
s.subset(f)
subset.save_font(f, '/tmp/_add.ttf', opts)

added = set()
for t in TTFont('/tmp/_add.ttf')['cmap'].tables:
    added |= set(t.cmap)
missing = [c for c in need if c not in added]

Merger().merge([old, '/tmp/_add.ttf']).save(out)
d = open(out, 'rb').read()
print('added', len(added), 'unavailable', ''.join(chr(c) for c in missing))
print('size', len(d), 'md5', hashlib.md5(d).hexdigest())
