# Store assets — what exists, what is still needed

Google Play needs these files. Sizes are the current Play Console requirements.

| Asset | Size | Status |
| --- | --- | --- |
| App icon | 512 x 512 PNG, 32-bit, no transparency | **done**: `assets/icon-512.png` (from `logo_1024.png`) |
| Feature graphic | 1024 x 500 PNG/JPEG | **done**: `assets/feature-graphic-1024x500.png` (logo + name, EN and 中文 line) |
| Phone screenshots | 2 to 8 per listing, min 320 px, max 3840 px, 16:9 or 9:16 | **pending**: must come from the real app on a device/emulator |
| 7-inch tablet screenshots | up to 8 | optional, same screenshots are acceptable |
| 10-inch tablet screenshots | up to 8 | optional |
| Promo video | YouTube URL | optional, not planned |

## Screenshot set to capture (once the app runs)

In this order, portrait, one per screen:

1. Discover / home with the Continue watching card
2. Series detail: synopsis, rating, follow/share, episode grid with prices and locks
3. Player mid-episode with subtitles visible
4. Auto-next countdown overlay
5. Coin balance / rewards screen
6. Snake or Match-3 game screen
7. VIP screen (real prices only, no countdown unless a real deadline is set)
8. Login screen with the provider row

The emulator workflow (`emulator.yml`) produces screenshots on demand. They are
fine for review and for the store, but a real phone capture looks sharper; the
same screens on the Redmi are the better choice if a device is available.

## Text assets

- English listing: `../listing-en.md`
- Chinese listing: `../listing-zh.md`
- Age rating and data safety answers: `../age-rating.md`
- Signing: `../signing.md`

## Still blocked on Tarik

- The real support email (the app's legal text still ships a placeholder until it
  is set in the dashboard, Legal & Store).
- Real AdMob app id and unit ids for the store build.
- `google-services.json` for the release build.
