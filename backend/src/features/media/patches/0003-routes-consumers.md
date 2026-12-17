# Consumers that should switch to mediaUrl() — instructions, not a diff

`backend/src/routes.js` belongs to WS0 and its line numbers move on every merge,
so this is the list of call sites rather than a patch that would rot. The rule is
one line: **a media field goes through `mediaUrl()`, never through `absUrl()` or
string concatenation.**

Add near the top of `routes.js`:

```js
const { mediaUrl, mediaDescriptor } = require('./mediaUrl'); // via patch 0002
```

Then, in `seriesJson` and the episode mapper, the media fields change shape:

| Where | Now | Becomes |
|---|---|---|
| `seriesJson` | `coverImageUrl: absUrl(s.coverImageUrl)` | `coverImageUrl: mediaUrl(s.coverImageUrl) \|\| absUrl(s.coverImageUrl)` |
| `seriesJson` | `heroImageUrl: absUrl(s.heroImageUrl)` | `heroImageUrl: mediaUrl(s.heroImageUrl) \|\| absUrl(s.heroImageUrl)` |
| `seriesJson` | — (new) | `coverImage: mediaDescriptor(asset)` when the series has a media asset: `{url, thumbUrl, blurHash, width, height, variants}` — the shape the design asks for in §2.1 #2 |
| episode mapper | `thumbnailUrl: absUrl(e.thumbnailUrl)` | `thumbnailUrl: mediaUrl(e.thumbnailUrl) \|\| absUrl(e.thumbnailUrl)` |
| playback | `const resolvedUrl = absUrl(dub ? dub.videoUrl : e.videoUrl)` | `const resolvedUrl = mediaUrl(dub ? dub.videoUrl : e.videoUrl) \|\| absUrl(...)` |

Two rules that keep this safe:

1. **Keep the fallback.** `mediaUrl()` returns null for an empty value; `|| absUrl(x)`
   keeps an existing external URL (an old poster host, a CDN link someone pasted)
   working exactly as it does today. The contract test must stay green.
2. **`videoUrl` keeps its existing behaviour.** It is already only emitted by
   `/episodes/:id/playback` for entitled users, and the episode list must not
   contain it (contract gate). Only the URL builder changes, never the condition.

The media asset for a series or episode is looked up by `storagePath`, which is
why `media_assets.storagePath` stores the full key and nothing rewrites it:
`SELECT * FROM media_assets WHERE provider=? AND storagePathHash=?`.

Until this is applied, every URL the dashboard shows is still correct — the
dashboard uses `mediaUrl()` itself — and the app keeps receiving whatever
`coverImageUrl` holds today.
