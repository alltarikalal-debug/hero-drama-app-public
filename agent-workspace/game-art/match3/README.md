# Match-3 game art — delivery encoding

Every binary in this folder is committed as base64 text (`<name>.b64`) because the
GitHub connector used for delivery accepts text snapshots only. Decode with:

```
base64 -d gem1_ruby.png.b64 > gem1_ruby.png
```

`manifest.json` describes the DECODED files: name, intended use, pixel size, bytes.
Pack: 93 files, 5,367,006 bytes decoded — gems (256x256 + native 512x512 in `2x/`),
burst animations (animated WebP, 7 frames each, frames also kept individually),
9-slice board frame in `frame/`, three 1080x1920 background layers, coin, 6 UI
icons, goal-bar ornament, and `preview_match3.mp4` (1080x1920, 12 s).
