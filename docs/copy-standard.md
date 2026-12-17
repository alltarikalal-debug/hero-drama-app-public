# Copy standard — one app, two languages

Established 2026-12-05. Applies to every user-visible string in `short-drama-mobile/lib`.
Related: `docs/hardcoded-audit.md` (what the dashboard controls), `docs/brand-assets.md`.

The app ships `en` and `zh`. A zh phone must never show English copy, and the English build
must read exactly as it does today. Both halves of that are enforced by tests, not by review.

## Rules in force

1. **Nothing renders in English under zh.** Every user-visible string is either an ARB key
   present in both `lib/l10n/app_en.arb` and `lib/l10n/app_zh.arb`, or a `zt(zh, en)` pair.

2. **`zt(zh, en)` is Chinese first, English second**, and each side is a complete, natural
   sentence in its own language — not a gloss of the other. The English argument is frozen
   while the Chinese is fixed: a zh repair never edits the en argument.

3. **One name per product.** The paid tier is VIP in both languages, everywhere. No `Pro` in
   one screen and `VIP` in the next.

4. **Every claim is checked against what the code enforces.** VIP means unlimited episodes and
   no ads, and nothing else. A string carrying a second promise (HD, exclusive dramas) loses
   the promise or the feature ships. A question whose honest answer is not implemented is
   deleted rather than softened; when the app does implement a real distinction, say that
   instead of deleting.

5. **Chinese reads like a Chinese app.** 游客 and 绑定, not 访客 and 关联. No translationese, no
   bilingual gloss (`VIP 会员 VIP`), no English inside a Chinese slot (`· Score`), no
   half-width punctuation in a Chinese sentence.

6. **Weight follows meaning.** One filled primary action in the accent colour; a destructive
   action as a text action in the error colour; cancel plain and secondary. Restyling never
   reorders the actions.

7. **Latin stays only for** `DELETE` (the word typed to confirm account deletion), `QQ`, `EN`,
   `VIP`, `HERO DRAMA`. Everything else is Chinese, names included. Non-copy identifiers —
   WAV chunk ids (`RIFF`, `WAVE`), room codes, analytics and API codes — are not copy and
   never reach a screen.

8. **A word with two meanings is read at its call site, and the pick is written down with the
   reason.** `LIVE` is 进行中 when it marks a round in progress and 直播 only when it is a real
   stream. `FIGHT` is 开始 when it is a start cue and 出拳 when it is a punch. `FESTIVE` is 节日
   unless the app actually knows the season. `DEFEAT` is 失败 unless the app measures that the
   loss was close.

9. **Two ratchets hold this**, in `short-drama-mobile/test/hardcoded_english_text_test.dart`:
   a scan for English `Text()` literals and a scan for all-caps Latin labels. Both strip
   `zt(...)` pairs first, because the English half of a pair is not a defect. Both carry a
   baseline list, and the list may only shrink: a listed string that no longer exists fails
   the build.

10. **Dead keys are deleted only when they have zero references** in `lib/`, `test/` and
    `tool/`, checked by word boundary so a comment mentioning a key keeps it. A key that a
    test pins is kept, and the deletion list names it.

11. **Copy is deleted with the feature, not in a sweep afterwards.** Nine features (the image
    editor, chat history, voice recording, the top-up sheet, the weekly-streak modal, cover
    upload, the pro-budget sheet, invite-friend, redeem code) were removed from the app and
    their strings outlived them by weeks; a later census found 198 of them. The same shape
    produced four keys kept alive only by a test's own list. When a screen goes, its keys and
    its entries in any baseline go in the same change.

## Adding or changing a string

- **Short label, chip, badge, button, toast:** `zt(zh, en)` at the call site.
- **Anything longer than a line, reused, legal, or overridable from the dashboard:** an ARB
  key in both files, `flutter gen-l10n`, then `AppLocalizations.of(context)`.
- **A label built in a `switch`, a `const` map or a helper** is an ARB key: a literal there is
  invisible to both scans, which is how NEW, HOT, EXCLUSIVE and DUBBED stayed English on every
  poster in the catalogue.
- After adding: run the two ratchets and `flutter analyze lib`. If the new string is in a
  baseline, delete its entry.

## The check before copy ships

1. Does it promise something the code does not do?
2. Under zh, is any Latin left that a viewer reads?
3. Is the same thing called by one name everywhere?
4. Does the Chinese read like it was written in Chinese?
5. Is the weight right — primary, destructive, cancel?
