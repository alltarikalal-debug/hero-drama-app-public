# Design register: hero-drama-app

Every visual and control defect the design lane has found, measured and reported for
`alltarikalal-debug/hero-drama-app`. One row per item, keyed by the D-number the code lane
cites. This file is the export of the lane's working register; the D-numbers are the ones
already used in code comments, commit messages and handoffs, so they are stable.

**What a row means.** The evidence column is a measurement, not an impression: a frame at a
named size and scale, or numbers from the widget tree (ink boxes, not layout boxes, a
paragraph that ellipsises reports ink only for the glyphs it paints). Where a number was
measured on an older head and not re-measured since, the head is named in the row. A row
with no fix recorded is open, even if it has not been seen again.

## Status vocabulary

| Status | Meaning |
|---|---|
| **FIXED** | Re-measured after the fix, on the head named in the row, and the defect is gone. |
| **OPEN** | Still reproduces, or no fix has been recorded. |
| **OPEN, ruled** | Main has ruled on the shape of the fix; the fix is not in the tree. |
| **DEFERRED** | Ruled to a later build, deliberately, with the reason. |
| **HELD** | Reported by an instrument, not confirmed as something a user sees. Not counted. |
| **ACCEPTED** | Measured, judged acceptable by Main, not a defect. |
| **NOT A DEFECT** | Investigated and withdrawn. |
| **UNVERIFIED** | Cannot be driven in the harness yet; blocked, with the reason. |

## Severity

The lane's scale. Main rules on what holds a build; this is the ranking used to order the work.

| Severity | Meaning |
|---|---|
| **P0** | Breaks the reason the surface exists, or traps the person on it. |
| **P1** | A control or a word that cannot be read, reached or operated at a supported scale, or an unlabelled control a screen reader cannot name. |
| **P2** | Text or art cut, wrapped or squeezed where the content is reachable another way. Costs polish, not function. |
| **P3** | Instrument, theme or hygiene: nothing a user sees today. |

## The register

| D | Sev | Surface | Measured evidence | Status |
|---|---|---|---|---|
| D1 | P1 | player | Watermark collides with the back button. 4 sizes, 100% and 200%, frames. | FIXED, mark at y=190, back button at y=65 |
| D2 | P1 | home, main tab bar | Six labels in 53.3 dp boxes; every long label breaks inside the word: DISC/OVER, SHOR/TS, REWA/RDS, PROFI/LE, GAME/S. Frame `tabbar-320-200-en.png`. | OPEN, ruled (icons only at large text scale; label kept as the semantic name; 48 dp targets) |
| D3 | P1 | arena lobby | CTA fixed at 46 dp around a 74 dp label; label ink bottom 586.9 against a 568 screen. `arena_lobby_screen.dart:779`. | FIXED, CTA 20.0,476.0-300.0,556.0, label ink inside it. Frame `lobby-320-200-en.png` |
| D4 | P2 | captions sheet | Size chips overflow right by 72 dp, English only. `:3518`. | OPEN |
| D5 | P2 | profile | Stat row truncates to "0 episodes · 0 …": 157 dp slot, maxLines 1, clip=true. | FIXED, "250 / Coins" and "My List / Collection" whole. Frame `profile-320-200-en.png` |
| D6 | P2 | search | Hint truncates to "Search dr…": 190 dp inner width; removing the clamp made the text bigger and still cut, so the fix is the field or the string. Frame `hint-zoom.png`. | OPEN |
| D7 | P3 | theme | Chip theme drops `AppType.fallback`; the fallback list is `[Inter]`. `app_theme.dart:734-748`. | OPEN (see D38 for the same class) |
| D8 | P2 | arena lobby | Title clipped to "AR / E…": 88.5x178.3 box, clip=true. Re-measured on `0665affd`: one line in a 102.3x184 box, ink bottom 152.2, no legible letter. | NOT A DEFECT at the re-measure, wraps to two lines inside 320 with no clipping |
| D9 | P2 | privacy settings | "Deny Non-Essential" label 88.4x135.9 in a 136x96 button. `privacy_settings_screen.dart:571` (`:594` clean). | PARTIAL, clipping fixed; words still break mid-word ("Non-Essen tial"). Frame `after-consent-320-200-*.png` |
| D10 | P1 | paywall | Continue exposes no button role: isButton=false, tap=true. `custom_paywall_scaffold.dart:1117`. | OPEN |
| D11 | P1 | paywall | Plan cards expose no role and no selected state: isButton=false, isSelected=false. `:955-967`. | OPEN |
| D12 | P1 | paywall | Restore exposes no role; 81x17 at 100%, 152x29 at 200%. `:1209`. | OPEN |
| D13 | P2 | discover | Poster titles and the "3 EP" badge clipped by the carousel's fixed height: viewport 320x148, title ink 34,304 in 240x84. | OPEN, gate `carousel_height_scale_test` passes; no frame, the carousel is a private widget |
| D14 | P2 | arena lobby | Tab labels break mid-word at 88 dp: "3 roun / ds left", "140/50 / 0 epi…". | NOT PRESENT at the re-measure, the lobby renders no tabs; the hub's tabs are D19 |
| D15 | P1 | arena hub, my list, profile | Role gaps: period tabs and leaderboard row, section headers, two tiles merged into one node. Semantics sweep. | OPEN |
| D16 | P1 | chest row | Claim button clipped out of the 17.h strip at 200%: button 76x19 at y=106, strip ends 96.6. | FIXED, cards size to their content, Claim inside the strip. Frame `after-chest-320-200-*.png` |
| D17 | P2 | search | Sort chips squeezed to 24 dp with 29 dp labels. `search_screen.dart:120`. | FIXED by pixels. Frame `after-search-sorts-320-200-en.png` |
| D18 | P2 | discover | Sort chips squeezed to 26 dp with 29 dp labels. `discover_content.dart:908`. | FIXED by pixels. Frame `after-discover-sorts-320-200-*.png` |
| D19 | P1 | arena hub | Period tabs in a FittedBox: WEEKLY unscaled, BY CHARACTER at 0.573. `arena_screen.dart:259`, fitted 84x16, ink 146.6. "By Character" truncates to "BY CHA". Frame `arena-hub-320-200-en.png`. | OPEN, ruled (tab bar grows to two lines, or shorten to "Character") |
| D20 | P2 | recap gallery | Both tabs clipped mid-word ("Spoiler-fr", "Scene gal"): ink 244 in a 128 box. | FIXED, both wrap to two lines and paint whole. Frame `recap-320-200-en.png` |
| D21 | P1 | ready to start | Screen overflows; "Next" half off the bottom. Body ink 22.8,449.6-305.6,575.7, 7.7 dp past the screen, with the button painted over it. Frame `ready-320-200-en.png`. | OPEN |
| D22 | P1 | delete-account dialog | Body text overflows the dialog; buttons paint over it. On `e79616d7` the paint-over is gone and the scrollbar is real, but the warning still needs scrolling: "This / permanently / deletes your / account, coins," and the rest below. zh is clean (scroll region 24,24-296,402). English binds. | OPEN (improved) |
| D23 | P2 | email auth sheet | Title breaks mid-word; REGISTER clipped to "REGISTE": ink 135 in a 114 box. | FIXED, "Email Authentication" ink 55.5,26.3-205.3,81.4, two lines, 114.7 dp inside the right edge. Frame `email-sheet-title-320-200-en.png` |
| D24 | P2 | every loading state | `GlyphLoader` glyph clipped in its box: ink 37x48 in 37x37, 4 screens × 2 locales. | SAMPLED CLEAN (4 surfaces: discover, rewards, arena hub, arena social). The rest of the app's loading states are unmeasured |
| D25 | P0 | delete-account dialog | Failure path traps the user: spinner forever, Cancel disabled. `:60-68`, `:116`; measured spinner=1, dialog open, cancelEnabled=false. | FIXED, SnackBar 0, dialog open, spinner 0, Cancel enabled, Delete re-enabled, en and zh. Frame `after-delete-fail-320-200-*.png` |
| D26 | P3 | match3 | Rules line ran off the bottom at `d9c278b8`, last rules lost. | NOT A DEFECT at the re-measure, 5 lines, ink bottom 559.6 en / 560.6 zh inside 568. Measured on a different mount; re-measure before re-reporting |
| D27 |, | delete-account dialog | A gate reports the field label ink larger than its box (32 in 16 at 100%, 96 in 32 at 200%), but the frame shows "Type DELETE" legible on the field border. | HELD, not confirmed as something a user sees; not counted in the total |
| D28 | P1 | arena lobby | "Rounds today" painted under the CTA: label ink bottom 513.1 against a CTA starting at 510. New shape: the CTA now lands on the character subtitle, "Thunder-god monk" ink 103.1,417.3-216.6,480.4 against a CTA at 476.0, 4.4 dp of the subtitle under the button. Frame `lobby-320-200-en.png`. | OPEN |
| D29 | P1 | delete-account dialog | At 320x568/200% the failure message collides with the actions; in Chinese it scrolls above the viewport (message box starts at y=-157). en: message 48,196-272,430 against Cancel at 124.9,378-256,428. Same cause as D22. | UNVERIFIED, blocked on a test seam: `_canConfirm` reads `_confirmController` and `enterText` never reaches it |
| D30 | P2 | player, unlock offer | "See VIP" starts at 586.5 and "Back" at 650 against a 568 screen. The sheet scrolls 0 to 123.95; at the end both are whole (462.5-496.5, 526-560). Frame `probe-dialog-end-320-200-en.png`. | ACCEPTED, the primary action is visible without scrolling and the alternatives sit under a benefit list |
| D31 | P1 | player, unlock offer | The brand watermark paints over the unlock overlay and at 200% sits on the headline: watermark 12.8,79.5-51.2,117.9, exactly the title's first line. `episode_player_screen.dart:2767-2790` is a Stack child above `_lockOverlay()` at `:2845`. Frames `probe-dialog-320-200-en.png`, `probe-dialog-end-320-200-en.png`. | OPEN |
| D32 | P1 | player, unlock-in-order dialog | Body copy clipped at 200%: body 48,144-272,366 ends at "(400 coins)" with the line cut; "VIP unlocks everything at once." is in the tree but never paints. Both actions clear. Frame `probe-dialog-order-320-200-en.png`. | OPEN |
| D33 | P0 | player, unlock success | The unlock confirmation painted behind the lock overlay, so a successful unlock showed no feedback. | FIXED, verified on `38e6b3e9`: 3 s balance 205, exactly 60 debited once, "Episode unlocked" SnackBar visible |
| D34 | P1 | player, shortfall dialog | "Not enough coins" body cut mid-word at 200%; the last sentence never painted. | FIXED, verified on `9727e0c5`: full body paints, both actions on screen. Frame `short-at1s.png` |
| D35 | P1 | search, suggestion chip | A long suggestion paints past the right edge: label ink 58.8 to 478.7, 158.7 dp past a 320 screen, cut flat with the rest unreachable. Cause: a `Wrap` with a bare `ActionChip` and no maxLines. Frame `cand-search-results-320-200-en.png`. | FIXED, `ConstrainedBox(maxWidth: 92.w)`, label ink ends 278.0. Try-a-title chips fixed on `bd525c2f`. Recent-search chips unmeasured (need seeded history) |
| D36 | P2 | my list, tab header | The two tab labels are clamped by a FittedBox, so at 200% they render at 115% instead of 200%: ink height 15.70 → 18.00 against 2.00 for the shared header. `my_list_content.dart:94-104`. | OPEN, ruled (wrap to two lines and let the row grow, or shorten, or scroll horizontally; a FittedBox is not acceptable) |
| D37 | P1 | player tutorial overlay | Hints stay in the previous language after a runtime language switch: `allHints` is `static final` with `zt()` at init, so the four titles and subtitles freeze at the first locale. Control: en mount flipped to zh in one tree, title and CTA turn Chinese, all eight hints stay English. Frames `tut-switch-en-320-200.png`, `tut-switch-zh-320-200.png`. | FIXED, control pair repeated, every hint now Chinese |
| D38 | P3 | theme | TabBar label styles are the only ones in the theme without the CJK fallback chain: `app_theme.dart:612`, `:617` use `GoogleFonts.inter` with no `fontFamilyFallback`, against nine other styles in the same file. | PARTIAL, the two TabBar styles are named; the player's 播放设置 switch rows and the login password-field label still paint NO GLYPH boxes in zh |
| D39 | P1 | player auto-next overlay | The actions row runs off the right edge at 200% in English: a plain `Row` (Cancel, 14 dp gap, Play next) in 256 dp; Flutter reports a RenderFlex overflow of 61 px, "Play next" ink 206.0-337.0. Chinese fits, English binds. `auto_next_overlay.dart:120`. | FIXED, no overflow, row wraps, both labels inside the screen |
| D40 | P1 | player bottom transport row | At 200% the progress thumb paints over the elapsed time and the next-episode label lands on the duration: the thumb covers the last character of "00:00", "01:15" has "Next" / 下一集 on its baseline. Frames `player-{en,zh}-bottom-zoom.png`. | HALF FIXED, the seek bar moved above the time row; "01:15" still has Next / 下一集 across its baseline in both locales |
| D41 | P3 | player tutorial overlay | The tutorial pair reported as a collision by the lane's own detector. | NOT A DEFECT, the hint is cut at the viewport edge with the button below the cut, not over it |
| D42 |, |, | Not issued. |, |
| D43 |, |, | Not issued. |, |
| D44 | P2 | login | Forgot Password?, English only. | NOT A DEFECT, in zh 忘记密码？ sits clear above the 登录 button |
| D45 | P1 | series detail header | At 200% both poster marks sit inside the title's ink block: logo 12.8,56.0-46.8,90.0 (34x34) crossed by "I" and "the", chip 244.2,60.0-307.2,93.2 (63x33.2) crossed by "g" and the ellipsis; title ink 12.9,26.8-311.4,120.8. 100% is clean (title 12.9,132.1-250.2-178.6, marks clear). Two anchors in one fixed-height stack (`:358` bottom-anchored column, `:312` fixed `44.h` art, marks top-anchored at `padding.top + 56`). Frames `d45-320x640-200.png`, `d45-200-top-zoom.png`. | FIXED, closed on `e878a8f1`; an earlier fix on `b9772e75` was rejected because it broke 100% |
| D46 | P1 | notifications AppBar title | The title is crushed whenever the bar carries "Mark all read": 32.0 dp given for a word needing 221.5, ten fragments in an 88 dp box, 10 of 13 lines drawn, the action taking 174.4 dp of the 320 dp bar. At 320/100% the same title is given 111.1 for 111.7 and wraps by 0.6 dp, the frame reads "Notification" with a lone "s" under it (`notif-before-320-1.0-crop.png`). At 150% on both widths the two-line title starts at y=-5. Chinese breaks only at 320/200% (42.9 given, 72.3 needed). | FIXED, twelve cells one line each, both locales, 1.0/1.5/2.0, action mounted, verified on `b5293f51` |
| D47 | P1 | every header, app-wide | The bell, the gear, the close X and the notifications action are all **24.5 x 24.5 dp at 320 and 27.6 x 27.6 at 360, at every text scale**, half the 48 dp minimum. `HeaderGlassIconButton` sizes to `14.sp + 3.w` (`header_glass_chip.dart:207`) and the `GestureDetector` sits on that same box with no slop (`:51-62`). Measured on `b5293f51` at 1.0/1.5/2.0; not forced by any title (the notifications title takes 103.4 of 184 available). | DEFERRED, ruled by Main 7 Dec: next build, as its own item with its own pass, because it touches every screen's header |
| D48 | P1 | notifications close X | `notifications_screen.dart:166-170` builds `HeaderGlassIconButton(icon: Icons.close_rounded, onTap: …)` with no `semanticLabel`, so `getSemantics` returns an empty label while the action in the same bar announces "Mark all read". A screen reader meets an unlabelled button top left. Measured on `b5293f51`. | DEFERRED, folded into D52 (same component), ruled to ride with D47 so both pay one gate. Kept for the evidence, not counted twice |
| D49 | P2 | shorts action rail | At 200% the count under the heart breaks in two: zh paints "0 个" over "赞", en "No" over "likes". Rail `SizedBox(width: 18.w)` at `shorts_content.dart:741-756` = **57.6 dp at 320**, 64.8 at 360, holding `Text(maxLines: 2, 12.sp)`. One-line need at 200%: zh **76.2** (18.6 short), en **98.2** (40.6 short). At 100% both fit (38.1, 49.1), so it is 200%-only and both locales have it. Nothing clips or leaves the screen. | FIXED, measured on `f76f523c`: "No likes" box 96.2x37.0, one line. Frame `d49-en.png` |
| D50 | P2 | series detail, cast strip | Each cast name gets `SizedBox(width: 18.w)` = 57.6 dp at 320 with `maxLines: 1` and an ellipsis (`series_detail_screen.dart:911`). Measured on `b5293f51` at 320x568/200% with a seeded cast: "Jonathan Whitfield" needs 200.2 and paints 56.9 of 57.6; "李梦琪" needs 67.6 and paints 40.3 (two of three characters); "Ana" fits. A cast name has no destination, so the truncated half is unreachable. | FIXED on `d01321b9`, and the zh number was corrected by the frame: an earlier reading claimed 66.8 of 67.6, the frame showed one character (`李`). See D54 for the remaining long-name case |
| D51 | P1 | ranking tile | `'$rank'` in a `SizedBox(width: 11.w)` = 35.2 dp at 320, 39.6 at 360, at `fontSize: 26.sp`, w900, no maxLines (`ranking_list_tile.dart:43`). Measured by mounting the widget at 320x640/200%, both locales: rank **8** paints 37.4 dp of ink in a 35.2 dp box, spilling 1.1 dp each side into the poster; rank **128** needs 60.7 and wraps, painting "12" across the poster and "8" below it, box height 110 against 55. Nothing clips, it is an overlap, and the number reads wrong. Frames `rank-pair.png`. | OPEN, ruled, fixed in one pass with D49 and D50, one shape (`minWidth` the text can take) |
| D52 | P1 | icon-only controls, app-wide | Two causes, one row. **(a) `HeaderGlassIconButton`** (D48 folds in): arena lobby ×2 (204,14; 252,14), arena social (272,4), arena match ×2 (14,15; 62,15), arena hub ×2 (220,6; 268,6), trial (16,8), scrapbook (10,2), watchparty lobby (13,6), login (248,188), coin history (0,0, 56x56), purchase history (4,4), legal hub (0,0, 56x56), sound settings (0,0, 56x56), progress (272,6), character choice (4,16), privacy settings ×3, notifications close (13,16, 24.5x24.5), app settings close (13,16, 24.5x24.5). Every one measures an empty semantics label. **(b)** the component has a `semanticLabel` field the call sites do not pass. | PARTIAL, the snake controls were verified on the code lane's tree `4cc25440` (+45/−11 and its own `snake_controls_d52_test.dart`); the header component's call sites are D47's pass |
| D53 | P1 | controls under 48 dp, at 100% | Short side named per site. **Height:** arena hub tabs 96x23.5 (Weekly, 16,69), 96x22 (Overall, 112,70), 96x22 (Character, 208,70); discover search bar 294.4x35.9 (13,6) and its four tabs 82.5x25.8, 46.6x23.8, 75.4x23.8, 98x23.8 (y 47-48); my list tabs 141.9x24.8 (13,6), 108.5x23.8 (174,6); login "Don't have an account? Create one" 272x20 (24,346), Privacy Policy 125.5x36 (95,470), Terms of Service 147.7x36 (86,506); arena match quick chat Go! 74.5x40, Great 90.5x40, Respect 110.3x40 (y 649-695); watchparty code chip 112.5x40 (195,75); app settings' twelve list rows under 48 tall. | OPEN, inventoried per site; no fix recorded |
| D54 | P2 | series detail, cast strip | Follow-up to D50 on `aed82948`, 320x568 at 200%, the three names in one row: **Jonathan Whitfield** box 195.8, ink 195.8, needs 200.2, paints to its box edge and loses the tail with no ellipsis; **李梦琪** box 66.7, ink 66.8, needs 67.6, fixed, all three characters paint (was 40.3); **Ana** box 40.7, ink 40.7, needs 41.4. Strip height holds: all three at y 591.1-622.1, one line each, 31 dp. | OPEN, ruled by Main 7 Dec, the cast chip takes two lines at large scale and the strip is allowed to grow |
| D55 | P2 | shorts, "Watch full episode" CTA | The primary CTA breaks to three lines at 200%: pill 199.8x126, label 129.8x102, 3 lines, one-line need 266.0 at 320/en; 2 lines at 360/en and 480/en; zh is 2 lines at 320, 1 at 360 and 480. Cause: the pill is already the width of the column minus the 96.2 dp action rail. Frames `cta-320-200-en.png`, `cta-320-200-zh.png`. | FIXED, the count-above-heart build measured 12/12 clean on 7 Dec 14:01; the CTA shape shipped as ruled (two lines, card width) |

## The five the code lane asked about (D47–D51), confirmed wording

The code lane was working from a paraphrase. These are the rows as measured, and the three
numbers to carry into the fix:

- **D47, every header chip is 24.5 dp of hit area.** 24.5 × 24.5 dp at 320, 27.6 × 27.6 at
  360, at every text scale, against a 48 dp minimum. App-wide, one component
  (`HeaderGlassIconButton`, `header_glass_chip.dart:207`). Not caused by any title.
- **D48, the notifications close X has no semantics label.** `notifications_screen.dart:166-170`,
  no `semanticLabel`; the semantics label comes back empty. Same component as D52, so it is
  counted once, in D52.
- **D49, the shorts like count splits across two lines** in a 57.6 dp rail at 200%. zh needs
  76.2, en 98.2. Both locales. 200%-only.
- **D50, the cast name truncates to two of three characters** at 200% in a 57.6 dp column with
  no destination for the full name. 李梦琪 needs 67.6, painted 40.3. (Fixed on `d01321b9`; the
  long English name still clips, that residue is D54.)
- **D51, the rank number wraps and paints across the poster** at 200%: rank 128 needs 60.7 dp
  in a 35.2 dp box, wraps, and paints "12" over the poster with "8" below.

D49, D50 and D51 are one defect in three places, a fixed width sized at 100% for text that
grows, which is why they are fixed in one pass with one shape.

## Not in the table

- **D42, D43** were never issued. The numbering jumps from D41 to D44; nothing was lost.
- **D30** (unlock offer actions below the fold) is ruled acceptable, with the frame that shows
  the primary action visible without scrolling.
- **D41** was withdrawn by the lane's own detector: the hint is cut at the viewport edge with
  the button below the cut, not over it.
- **D8** and **D14** were re-measured on a later head and do not reproduce as described; both
  rows keep the original evidence so the withdrawal is auditable.

## How these were measured, and the traps

- **Ink, not boxes.** A paragraph that ellipsises reports boxes only for the glyphs it paints,
  so its ink always fits. Two findings died on this: "MY COLLECTION off screen at 213 dp" while
  its ink ran 183.9-307.3 on a 320 screen, and a chip "at 390-418 dp" whose ink ended at 478.7.
  Measure `getBoxesForSelection` and compare ink to the screen.
- **A signal in the tree is not a signal on the screen.** The delete dialog's overflow fade was
  present, correctly sized and invisible, a 28 dp gradient from the shell colour to the shell
  colour, with the cut landing on a line boundary. Judge the affordance in pixels.
- **A mount that does not carry the app theme is not a measurement.** Every zh frame before the
  mount called `ZT.sync(context)` in the builder rendered the English branch of `zt()`.
- **One process per cell.** `MockApi`, `SharedPreferences` and `HeroConfig` are shared
  singletons; two configurations in one test process measure the harness, not the app.
- **A test's name is not its failure.** `text_scale_survey_test` reports "did not complete" in
  100 s here and on the base tree alike: that is the survey's weight, not a verdict.

## Counts

53 issued items, 55 rows (D42 and D43 were never issued and are listed as such so the numbering
has no hole in it).

- **19 fixed**, each re-measured on the head named in its row.
- **19 open**, 5 of them with a ruling and no fix in the tree (D2, D19, D36, D51, D54) and 14
  with no fix recorded at all (D4, D6, D7, D10, D11, D12, D13, D15, D21, D22, D28, D31, D32,
  D53).
- **3 partial** (D9, D38, D52) and **1 half fixed** (D40): the defect is smaller, not gone.
- **2 deferred** (D47, D48), **1 held** (D27), **1 accepted** (D30), **1 unverified** (D29),
  **1 sampled** (D24), **4 withdrawn** as not defects (D8, D26, D41, D44), **1 not present**
  at the re-measure (D14).

A row measured on an older head says so in the row. Nothing here is a guess at a status: where
the register records no fix, the row says open.

## Code lane reconciliation (2026-12-09, wip/integration)

Appended by the code lane. The rows above are the design lane's record and are unchanged; where
the tree disagrees with a status, the disagreement is stated here with the commit that carries the
code and the test that holds it.

- **D47 — fixed in the tree; the row says DEFERRED.** `lib/widgets/header_glass_chip.dart` wraps the
  glass in `MinTapTarget(minSize: kMinInteractiveDimension)` with the `GestureDetector` outside it,
  so the tap box is 48 dp while the glass stays `14.sp + 3.w`; the comment at the component records
  the old 24.5 x 24.5 at 320 and 27.6 x 27.6 at 360. The code is present at `a2dcfc8` and green on
  `e20ac31` in `test/header_chip_hit_area_test.dart`, group "D47 the header chip tap box". Nothing
  in that test asserts a deferred state.
- **D48 — fixed with D47, same component.** `defaultLabel()` maps `Icons.close` to
  `l10n.a11yClose` (and back/settings/notifications to theirs), so a call site that passes no label
  still announces one. Same test file, group "D48 the header chip announces itself".
- **D49 — the row's FIXED matches the tree.** `ConstrainedBox(minWidth: 18.w)` with the count's own
  text reserved above it; `test/shorts_action_rail_200_test.dart` asserts one line.
- **D50 — the row's FIXED matches the tree**, and the residue is D54 exactly as the row says.
- **D51 — the shape is fixed in the tree, and the row's three-digit number does not match this
  instrument.** `ranking_list_tile.dart` gives the number a floor and a ceiling
  (`ConstrainedBox(minWidth: 11.w, maxWidth: 36.w)`), `maxLines: 1`, `softWrap: false`, and clamps
  the printed number at `kRankCeiling` (999) because a longer ranking exists (the list pages in from
  the server) and a four-digit number needs more room than any column this layout can give at 200%.
  Measured on the code lane's instrument at 320x568/200% with the shipped style (CI run 48265691733,
  job 148170410691): cap **108.8 dp** at 34.w, ink **8 = 37.4, 10 = 64.2, 99 = 74.6, 128 = 98.2,
  999 = 112.0, 9999 = 149.3**. The ceiling was then raised to 36.w = **115.2 dp**, so 999's 112.0
  fits with 3.2 dp of slack, and 9999 is recorded as **out of range**, not asserted.
  This agrees with the row on rank 8 (37.4) and disagrees on rank 128: the row says 60.7 needed, this
  instrument says 98.2 at the same size and scale. One of the two is measuring a different string,
  style or scale, and until that is named this row should not be marked fixed on the strength of
  either number alone. Test: `test/text_column_200_test.dart`, "the rank ink fits its cap for every
  width a rank can reach", which reads the cap from the paragraph's own constraints.
- **D54 — corrected: the tree has the two-line shape, and a test asserts it.** `_castSection` in
  `series_detail_screen.dart` allows `nameLines = 2` with an ellipsis only past the second line, and
  caps a chip at the screen width minus 8.w rather than a fixed 57.6. `test/text_column_200_test.dart`
  mounts the real screen at 320x568/200% with the cast seeded "Jonathan Whitfield" and asserts
  `didExceedMaxLines` is false and that the ink fits in two lines, which is this row's property.
  An earlier version of this note called D54 open on a reading of the code; that was a reading, not
  a measurement, and it was the wrong way round. Whether it holds at 200% is settled by that test
  executing, not by this note.

Re-run of the four test files that carry D47-D51 (`header_chip_hit_area`, `shorts_action_rail_200`,
`text_column_200`, `a11y_header_buttons`): 20 passed, 0 failed.
