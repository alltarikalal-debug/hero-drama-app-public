# Burned-in dialogue in the picture

Measured 18 December 2026 on all 63 live series. Some episodes carry a subtitle
burned into the video itself. No caption track can remove it, so the player has
to know: the caption band moves clear of the burned strip, and when the burned
line is English the English track is not what the player opens with.

Field: `series.burnedInLanguage` (migration `0003_burned_in_language.sql`), also
served in the series payload as `burnedInLanguage`.

- `NULL` — no burned-in dialogue. Nothing changes anywhere.
- `'en'` — burned English dialogue.
- `'tr'` — burned Turkish dialogue.
- `'ru'` — burned Russian dialogue.

## Method

Twelve frames per episode at four-second intervals, three episodes per flagged
series, full resolution, detector plus eye pass on every positive. A four-frame
sample at 8/20/32/44 s under-detects badly: it returned clean on four series
that a nine-frame pass had already shown to be positive, because cues last about
two seconds and four frames land between them.

## The three states (63 live series)

**Clean — 48.** Nothing to do.

**In the caption band, raise the caption — 7.** Highest strip top in this group
is 0.773 of frame height. `bottom: max(26%, 140px)` puts the cue's bottom edge at
0.74, a 3.3% gap. Everything else keeps `max(16%, 76px)` / `max(15%, 84px)`.

| series | language | strip (ep1 / ep2 / ep3) |
| --- | --- | --- |
| beton-karot-523 | tr | 0.807-0.890 / 0.806-0.890 / 0.879-0.891 |
| imha-makinesi-524 | tr | 0.783-0.794 / 0.779-0.794 / 0.783-0.794 |
| yanlis-doz-525 | tr | 0.811-0.822 / 0.783-0.820 / 0.783-0.822 |
| kirmizi-fren-526 | tr | 0.783-0.822 / 0.783-0.822 / 0.783-0.822 |
| son-musteri-522 | tr | 0.808-0.818 / 0.808-0.818 / 0.782-0.791 |
| an-istanbul-story | en | 0.773-0.805 / 0.869-0.889 / 0.786-0.818 |
| istanbul-my-love | en | 0.797-0.807 / 0.781-0.823 / 0.781-0.824 |

**Out of the caption band, needs a clean master — 8.** Clearing these would mean
a caption at 0.62 of frame height or higher, which is a title card in the middle
of the picture. They are Muse items with the height named.

| series | language | highest strip top |
| --- | --- | --- |
| heartbound | ru | 0.705 |
| i-became-your-revenge | ru | 0.688 |
| cappadocia-fairytale | en | 0.701 |
| credit-of-trust | en | 0.369 |
| hidden-lover | en | 0.616 |
| taste-of-izmir | en | 0.639 |
| turquoise-summer | en | 0.702 |
| whisper-of-origins | en | 0.702 |

## Not dialogue — checked and left NULL (6)

These fire the detector but are not subtitle lines, and none of them needs a
caption moved or a clean master:

- double-game — a "ПРОДАЁТСЯ" (FOR SALE) sign in the scene
- chiec-may-khau-va-ong-tan-truong-phong-628 — a "Hà Nội, Tháng 6 Năm 1993" date card and a "Xem full Phần 1" promo banner
- sister — a "Год назад" flashback marker at the top of the frame
- divorce-night-married-the-billionaire-heir — a debts counter graphic
- a-sanatorium-for-grandma — document text
- tan-cung-nghia-bac-629 — a "Xem full Phần 1 ở đây" promo end card

## Known limit

Twelve frames per episode at four-second intervals cannot see a cue shorter than
four seconds that never lands on a sampled frame. The flagged list is a floor for
that reason, not a ceiling, and every positive was confirmed by eye before it was
written.
