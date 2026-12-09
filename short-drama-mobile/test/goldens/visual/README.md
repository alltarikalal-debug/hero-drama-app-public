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
