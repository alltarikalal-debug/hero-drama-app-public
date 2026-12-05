# Changelog

One line per thing, in plain language. The heading of each version carries the
version string that `short-drama-mobile/pubspec.yaml` states, so the document
and the build can be checked against each other (`test/version_agreement_test.dart`).

## 1.1.12+38

### Watching and playing

- The lock control is a press-and-hold with a ring that fills, not a long-press
  that gives no sign it is working.
- When an episode fails to load, the viewer sees the network error with a retry,
  not a spinner that never stops. The series page, search, discover and the
  player all behave the same way, and the series page's error is the full
  network view rather than a bare line of text.
- An interstitial holds the viewer for five seconds, not fifteen, and the cap is
  enforced in the model as well as the overlay.

### Home and discover

- Home with an empty feed says so, instead of ending in blank space below the
  header.
- A genre listing no longer repeats the genre that is the screen's own title on
  every card. Every other surface still shows it.
- The companion on the visible tab animates its clip; a hidden tab no longer
  holds the slot, so switching back does not leave a still behind. This is
  asserted on a real device as well as in the widget test.

### Coins and rewards

- A coin amount shows the coin itself, not a generic money icon.
- The coin in the bundle is a struck coin with the app's own mark, not a dollar
  disc, and it keeps its contrast on a gold pill.
- The seven golden images that carry the coin were re-pinned to match.
- The header's upgrade control appears only where there is something to sell, and
  the Rewards banner follows the same rule.

### Arena

- The arena lobby and the duel floor use Muse's colosseum art.
- The result overlay sits on Muse's victory scene: the crowd and the light shafts
  above the card, the dais behind it.
- The arena hub's header carries Muse's arena band at the art's own aspect, with
  the title on the crowd strip so the five fire bowls stay uncovered.

### Header, profile and legal

- The header's bell and gear have names for a screen reader, and the bell carries
  the unread count as its value.
- The spinner announces "Loading" instead of the bare character 福.
- The edit-profile screen saves from the app bar.
- The licenses screen reads the version the app is actually running.
- A legal document prints its effective date once, not twice.

### Language and copy

- The plan is called VIP everywhere. No string in either language says Pro.
- The poster badges (NEW, HOT, EXCLUSIVE, DUBBED) come from the language files
  instead of a switch that wrote English into the widget.
- The language picker's hint names the languages the app is actually offering,
  filled in from the language service.
- The copy standard is written down in `docs/copy-standard.md`, including the
  rule that copy is deleted with the feature it described.
- 202 strings for features that no longer exist were removed from the language
  files, and the dead copy went with them.

### Recorded, not fixed

- The Coin Thief has been in the app since 1.1.9, switched on by default and
  taking coins from viewers who miss its deadline, and it had no frame in the
  visual register until this version. It now has four rows there, and this
  version is also the first that fixes two of them: its countdown was being
  ellipsized away at 320 and its card broke every line mid-phrase at the same
  width.

### Packaging

- The Gradle build report that had been committed is out of the tree, and the
  build directories are ignored so it cannot come back.
- `CHANGELOG.md` (this file) and a version check that fails when the app, the API
  and the legacy server disagree.

### Known limits in this build

- The app pins the text scale to 1.0 for every screen (`lib/main.dart`, the
  builder block marked critical), so a viewer's own font-size setting does not
  reach the interface. Everything here is laid out for 1.0 and is checked at
  1.0. Above 1.0 some layouts are not finished: on the Discover hero banner the
  two-line title rises to the top of the card and overlaps the HERO DRAMA mark
  at both 320 and 412. The mark and the title cannot both hold that space while
  the card's height does not grow with the text scale. This is recorded here so
  it is handled with the pin, not discovered after it is lifted.
- The legacy Cloudflare build (`server/`) is archived on branch
  `archive/server-cloudflare`, tag `archive-server-1.1.10`, and is no longer in
  this tree. The app talks to `backend/` only.
