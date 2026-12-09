# Visual evidence

Before and after renders for the visual repair queue, produced by
`test/render_harness_test.dart`:

    flutter test test/render_harness_test.dart --update-goldens

One file per surface per width. Names are `<surface>_<width>.png`: `level`
(Profile level line), `shorts` (Shorts overlay over a bright poster), `chips`
(Discover genre filter row), `trial` (poster card and ranking row, before the
TRIAL badge was removed and after).

The harness renders the real widgets with the app's own theme, its bundled
Inter and Cinzel faces, a system CJK face for Chinese, and the Material icon
font, so the text in these pictures is real words rather than the test
environment's box-per-glyph default. Posters fall back to the app's bundled
placeholder art because the test binding has no network stack.

Regenerating them rewrites these files; a "before" image is produced by
rendering the parent commit's `lib/` with the same harness.

## match3 frames, corrected cause (g2-a9 re-baseline)

The 2026-12-07 re-baseline first recorded match3's 44.39% at 200/320 as "the
help button and the board at its cell floor". The board did not move. Measured
at 320x568 and 200%, on 8ac1993a and again after g2-a9, in dp:

    board   left 24.4  top 165.0  w 271.1  h 305.0    (identical both sides)
    help    left 272.0 top 526.0  w 20.0   h 20.0     (identical both sides)

So the cell floor never bound at this size and the board's rect is the same
before and after. What the 44.39% actually is: the four-line rules block at the
bottom of the frame is gone, replaced by one hint line and the help control,
and the piece art in the frame differs - the older baseline was frozen on a
render of the pieces that is not what the board draws now. A cause that names a
change that did not happen is worse than no cause, because it stops the next
person looking.
