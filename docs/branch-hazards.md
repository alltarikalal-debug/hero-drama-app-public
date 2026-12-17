# Branch hazards

Facts about branch content that will bite a merge. Read this before cherry-picking
or merging anything from a branch other than `merge/1.1.11`.

## Subtitle assets: the design branch and the shipping branch disagree

Checked 2026-12-05.

- `muse/perfect10-visual-wide800` (private `b79ff61`, public mirror `66c3592`,
  tree `6b7e933`) carries ten `_ar.vtt` files and `_en.vtt` files under
  `short-drama-mobile/assets/mock/subs/`, and **no `_zh.vtt` at all**. Two of
  what are now Chinese tracks are named Arabic there.
- `merge/1.1.11` carries the opposite: ten `_zh.vtt` files, and the Arabic
  tracks removed (`ede2d7b7`).

Nothing reversed on purpose. The design branch never received the caption asset
work, so it still has the Arabic files that were deleted on the shipping branch.

What that means:

- Never merge `muse/perfect10-visual-wide800` wholesale into `merge/1.1.11`.
- A cherry-pick from it must be checked for **assets** as well as code. A pick
  that carries a `assets/mock/subs/` change will bring Arabic back and take
  Chinese out, and it will apply cleanly and look correct in review.
- The caption sheet offers only languages a track exists for
  (`mock_api.dart`, `captionLangsFor`), so this shows up as the Chinese row
  silently disappearing, not as an error.
