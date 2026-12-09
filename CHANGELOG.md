# Changelog

One line per thing, in plain language. The heading of each version carries the
version string that `short-drama-mobile/pubspec.yaml` states, so the document
and the build can be checked against each other (`test/version_agreement_test.dart`).

## 1.1.18+44

The player's back arrow closes the player again in QA runs, and the QA entry
now mounts the player the way a user meets it - as its own route over another
screen, not as the only route in the stack. Two taps to close, or none, was a
QA-only symptom: on the first route the player's own exit is refused by the
framework, and the system back then left the whole app.

The Snake screen's board fills its slot on a 320 wide phone (291x205, cell
17.12 dp, 12 rows, up from 135x183 at 7.94), the Snake / Match-3 control no
longer wraps "Match-3" onto a second line, the "Almost over" card sits above
the seek bar instead of over it, the reward message names the real reason when
a score earns nothing, and the player header keeps the screen's name at 200%
text. The Phoenix Crown is withdrawn from the shop until its art is redrawn -
the item, its art and its anchors stay in the build.

## 1.1.17+43

Large text, at 100% and 200%, in both languages: a fixed box around something
that grows no longer cuts it. The tab bar's labels take a second or third line
instead of an ellipsis, the sort strips and the chest strip take their height
from the tallest thing in them, the poster carousel's height follows the text
scale, the loading glyph no longer doubles into a box too small for it, the
delete-account dialog scrolls its copy with the buttons pinned outside it and
can no longer trap a user when the delete fails, the last onboarding page
scrolls so Next stays on the screen, and the Arena hub's period tabs paint at
one size instead of three. The player's watermark clears the back button, the
consent row's buttons are the same height, and the paywall's Continue button,
plan cards and legal links announce what they are.

## 1.1.16+42

### Player

- The HERO mark now stays on the player in every state: with the controls
  hidden, with the Episodes panel open, and with no sponsor. It is painted once,
  outside the controls layer, instead of inside it.

### Rewards

- The starter tasks no longer pay on a blind claim. "Rate the app" pays only
  after the app records that it opened the store page. "Turn on notifications"
  pays only after the app records that notifications ended up on. "Invite a
  friend" pays only after a real share is recorded. The server refuses a claim
  without that record.
- Rate us only records the store visit when a store page really opened.

### Settings and Account

- Privacy policy and Terms of use each open their own document. Both used to
  open the Legal index.
- "Account & privacy" on the Account tab opens the privacy controls. It used to
  open Settings, the same screen as the row above it.
- Content protection shows as a status row ("Whole app") with the notice under
  it. It had a chevron but offered no choice.
- Restore purchases is hidden when the build has no store key, instead of
  showing an error when tapped.
- Support no longer opens a placeholder address. Until a real support address
  is set it says the support email is not available yet.
- Rate us, Clear cache, Manage subscriptions and About give feedback when the
  device cannot open or read what they need, and say what to do next. About
  falls back to this build's version when the platform cannot read it.
- The "Change world" row is gone: it opened the Companion chooser, the same
  screen as the Companion row.
- The FAQ question "How do playlists and presets work?" now reads "How do My
  List and watch history work?". The answer already described My List.

### Links and icons

- Facebook and Instagram open in the browser or app, and do nothing if there is
  none. Facebook points at the HERO page.
- The Android launcher icon has a foreground layer at the correct sizes, a
  round icon, and a themed (monochrome) layer.

## 1.1.15+41

### First launch

- The privacy paragraph on the consent screen is no longer cut in half by the
  Accept button. At 320 wide the last line, "Accept All and Continue.", was
  half painted under the button; the whole paragraph now sits above the
  buttons, and the rest of the legal text scrolls behind a fade that says it
  does. The body never splits a line at any width.
- The waving hand and the smiling face are gone from that screen's headline.

### Get Started

- The small dash that sat just under the logo, where it read as a stray mark,
  is gone.

## 1.1.14+40

### Missions

- A claim on the Missions screen now shows itself as claimed. In a debug build
  the screen threw away its own rebuild after paying, so the coins arrived and
  the row still offered Claim.

### Subtitles

- Every bundled episode now carries an Arabic track beside its English and
  Chinese ones, so the caption button offers العربية in both interface
  languages. Arabic cues are set right-to-left in the bundled Naskh face.

### Notifications

- The bell's unread count goes down as notifications are read, and reaches zero
  when they have all been opened. Before this, opening the list changed nothing:
  the count came from a fixed number that ignored what had been read.
- Tapping a notification opens what it is about, the series or the tab, the way
  a Facebook notification does, instead of a list row that goes nowhere.

### Player

- The music switch sits in the header row with the other player controls
  instead of floating over the picture.
- The skip-intro button hides when the picture is tapped and comes back with the
  other controls, so it no longer covers the shot it offers to skip.

### Rewards

- The fortune wheel gives three spins a day and no more. The fourth spin is
  refused rather than sold for coins, and nothing is charged for it.
- The wheel pays its prize when it stops on the segment. The balance used to
  move while the wheel was still turning.
- The server enforces the same rule as the app: the fourth spin of the day is
  refused with DAILY_LIMIT_REACHED, and a spin's prize is paid when the wheel
  stops. Before this the server sold extra spins for coins and paid the prize
  inside the spin request.

## 1.1.13+39

The build the owner installs after 1.1.12+38, bumped so he can tell it apart
from the one already on his phone.

### Genre names in Chinese

- Genre names read Chinese on a Chinese screen everywhere they appear: the
  first-run interest picker, the Discover genre filters, the genre grid and the
  category page. They said "Werewolf, Revenge, Kids / Family, Suspense" while
  the home chips on the same screen already said 狼人, 复仇, 亲子, 悬疑.
- A genre the catalogue has not translated keeps its own name rather than
  showing a blank chip, and a name missing in one language falls back to the
  other.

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
