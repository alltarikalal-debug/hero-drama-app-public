# Subtitles in Hero Drama

A track exists only because a person made a file and imported it. That is the
rule the owner set, and the dashboard enforces it by not having the other thing:
there is no generate button, no translate button, no speech-to-text call and no
machine output of any kind anywhere in the subtitle code path. If a language is
missing, the answer is a file, not a button.

## Where the pieces live

| Piece | File | What it does |
|---|---|---|
| Track storage | `caption_tracks` (migrations/0001_baseline.sql) | One row per version: `lang`, `source`, `status`, `vtt`, `label`, cue statistics, `isLive` |
| Parsing / stats | `backend/src/captions.js` | `subtitleReport()` reads SRT, WebVTT and ASS; `cuesOf()` reads a stored track back as cues; `cleanEditorCues()` validates what the editor sends; `saveTrackCues()` writes WebVTT back onto the row; `cuesToSrt()` exports SRT |
| Upload | `POST /api/v1/admin/episodes/:id/subtitles`, `POST /api/v1/admin/series/:id/subtitles` | Stores a human file as a new version. Never overwrites: a file for a language that already has a live track is kept as a version that is not live |
| Editor | `backend/public/admin/js/221-subtitle-editor.js`, modal in `screens/030-episodes.html` | The episode's own video with the active cue drawn over it, editable cue list, a cue at the playhead, shift all, import, export SRT/VTT, publish / unpublish |
| Editor API | `GET /api/v1/admin/episodes/:id/subtitles/:trackId`, `POST .../cues`, `POST /api/v1/admin/subtitles/:trackId/publish`, `/unpublish`, `GET .../export?format=srt\|vtt` | Read cues, save cues, move the publish flag, export the stored bytes |
| Delivery | `GET /api/v1/episodes/:id/playback` -> `captionLanguages`, `GET /api/v1/episodes/:id/captions/:lang` | The player is told which languages are published, then fetches the WebVTT for one |

## What the editor deliberately does not do

- **No generation.** No ASR, no transcription job, no "make subtitles from the
  audio". The old ASR/MT pipeline is gone; nothing in the editor calls it.
- **No translation.** No "copy the English track into Arabic and let someone fix
  it". A machine translation that looks plausible is worse than an empty list,
  because an empty list is honest about what the library has.
- **No automatic publish.** Saving cues never publishes. Importing a file never
  publishes a language that already has a live track. Publishing is one explicit
  button, and unpublishing keeps the row, its cues and its place in the versions
  list while the player stops being served it.
- **No silent overwrite.** A second file for the same language is a new version,
  not a replacement. The editor edits one row; the versions list is where a
  person chooses which row the player gets.

## Delivery rule

A viewer is served a subtitle track only while that track is published **and**
the viewer is entitled to watch the episode. `captionLanguages` lists published
tracks only, and `GET /episodes/:id/captions/:lang` runs the same entitlement
check as playback: free episode, unlocked episode, or VIP. A locked episode's
subtitles are not readable, which matters because the subtitle text is the
episode's dialogue.

## What the library holds today

Zero Arabic tracks and zero Chinese tracks. A few series carry an English track.
So the first person to open the editor on a Chinese or Arabic drama will see an
empty cue list, and that is the true state of the library, not a broken screen:
the editor has nothing to show until someone imports a file for that episode.
The two languages the owner wants first are both in the language list; the files
are what is missing.
