# Snake game art — delivery encoding

Every binary in this folder is committed as base64 text (`<name>.b64`) because the
GitHub connector used for delivery accepts text snapshots only. Decode with:

```
base64 -d head_up.png.b64 > head_up.png
```

`manifest.json` describes the DECODED files: name, intended use, pixel size, bytes,
plus the tiling method note. All cell sprites are 128x128 transparent PNG (art inset
~8 px); the body pieces tile seamlessly by construction (scale-pattern period 16 px
divides 128; verified seam diff 0 on straights, <=9 antialiasing-only on corners).
`frame/` holds the 9-slice board frame; `preview_snake.mp4` (1080x1920, 10.75 s)
shows the real sprites in play on the framed 17x23 board.
