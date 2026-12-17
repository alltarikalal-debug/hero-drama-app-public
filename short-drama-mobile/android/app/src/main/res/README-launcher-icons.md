# HERO DRAMA — launcher icon fix (Android)

Generated from the repo masters at `short-drama-mobile/assets/images/hero_logo.png`
(1024×1024, transparent) for every layer that needs alpha, and
`short-drama-mobile/assets/images/app_icon.png` (1024×1024, opaque, same art) for
opaque layers. No redrawing, no recolouring, no reshaping: the mark is only
cropped to its own alpha/background bounding box and rescaled.

Framing rules used (fraction = mark width / canvas width):

| Layer | Canvas | Mark width | Why |
|---|---|---|---|
| `drawable-*/ic_launcher_foreground.png` | 108 dp (108/162/216/324/432 px) | 45.6 % (49.2 dp) | keeps the whole mark inside the 66 dp safe circle of the 72 dp visible area, 18 dp bleed left empty |
| `drawable-*/ic_launcher_monochrome.png` | 108 dp | 45.6 % | same geometry as the foreground; the white H is knocked out so the mark still reads in themed mode |
| `mipmap-*/ic_launcher.png` (unchanged, reference only) | 48 dp (48/72/96/144/192 px) | 74 % | already correct in the repo |
| `ios/.../AppIcon.appiconset/*` (unchanged, reference only) | per slot | 74 % | already correct in the repo |

## Files to drop in (17)

All paths are relative to `short-drama-mobile/`.

| Path | Replaces |
|---|---|
| `android/app/src/main/res/drawable-mdpi/ic_launcher_foreground.png` | shipped 108 px foreground, was 94 % of canvas and clipped by the mask |
| `android/app/src/main/res/drawable-hdpi/ic_launcher_foreground.png` | shipped 162 px foreground, was 94 % of canvas and clipped |
| `android/app/src/main/res/drawable-xhdpi/ic_launcher_foreground.png` | shipped 216 px foreground, was 94 % of canvas and clipped |
| `android/app/src/main/res/drawable-xxhdpi/ic_launcher_foreground.png` | shipped 324 px foreground, was 95 % of canvas and clipped |
| `android/app/src/main/res/drawable-xxxhdpi/ic_launcher_foreground.png` | shipped 432 px foreground; same 45.6 % framing, re-derived so all five densities are identical |
| `android/app/src/main/res/drawable-mdpi/ic_launcher_monochrome.png` | new file (themed icons, Android 13+) |
| `android/app/src/main/res/drawable-hdpi/ic_launcher_monochrome.png` | new file |
| `android/app/src/main/res/drawable-xhdpi/ic_launcher_monochrome.png` | new file |
| `android/app/src/main/res/drawable-xxhdpi/ic_launcher_monochrome.png` | new file |
| `android/app/src/main/res/drawable-xxxhdpi/ic_launcher_monochrome.png` | new file |
| `android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml` | shipped adaptive-icon XML; adds the `<monochrome>` layer, background/foreground references unchanged |
| `android/app/src/main/res/mipmap-anydpi-v26/ic_launcher_round.xml` | new file, same content as `ic_launcher.xml` |
| `android/app/src/main/res/mipmap-mdpi/ic_launcher_round.png` | new file (48 px) |
| `android/app/src/main/res/mipmap-hdpi/ic_launcher_round.png` | new file (72 px) |
| `android/app/src/main/res/mipmap-xhdpi/ic_launcher_round.png` | new file (96 px) |
| `android/app/src/main/res/mipmap-xxhdpi/ic_launcher_round.png` | new file (144 px) |
| `android/app/src/main/res/mipmap-xxxhdpi/ic_launcher_round.png` | new file (192 px) |

## Optional follow-ups (not in this drop)

1. `android/app/src/main/AndroidManifest.xml` — add `android:roundIcon="@mipmap/ic_launcher_round"`
   next to `android:icon="@mipmap/ic_launcher"` so Android 7.1 launchers use the round
   resource instead of cropping the square one.
2. `short-drama-mobile/pubspec.yaml`, `flutter_launcher_icons:` block — the block still
   says the icons were generated with `adaptive_icon_foreground` pointing at the
   xxxhdpi drawable and no monochrome key. Add
   `adaptive_icon_monochrome: "android/app/src/main/res/drawable-xxxhdpi/ic_launcher_monochrome.png"`
   and `adaptive_icon_foreground_inset: 27` so a future `dart run flutter_launcher_icons`
   reproduces this framing instead of overwriting it. Do not run that generator on this
   branch without those keys.

## What is already correct and must not be touched

- `android/app/src/main/res/mipmap-*/ic_launcher.png` — sizes 48/72/96/144/192, opaque RGB,
  mark at 74 % of canvas, consistent across densities.
- `ios/Runner/Assets.xcassets/AppIcon.appiconset/` — 25 Contents.json entries, all 25 files
  present at the exact pixel size for their slot (20…1024, iPhone + iPad + marketing),
  all opaque RGB with no alpha channel. Nothing to fix.
- `values/colors.xml` — `ic_launcher_background` = `#0B0B0F` matches the artwork background.
