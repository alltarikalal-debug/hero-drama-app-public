# Changelog

One line per thing, in plain language. The heading of each version carries the
version string that `short-drama-mobile/pubspec.yaml` states, so the document
and the build can be checked against each other (`test/version_agreement_test.dart`).

## 1.2.0+50

The coin balance is right on the first launch. The header chip used to render 0
while the account held coins, and only looked fixed on the next launch: the
profile provider was built before Firebase existed, its first initialisation
threw, and the listener that would have heard the new session never registered.
Measured on a clean install: the chip now reads the account's balance on the
same launch that creates it (30 and 30, where it was 0 and 30), with no dropped
balance calls in the log.

One install cannot land on another account. The app identified itself with an
Android build fingerprint, which every install of that build shares, so a device
key could own eighteen guest rows and the server could answer with someone
else's. Each install now sends its own id, and the server resolves a key by the
caller's token first, then by real ledger activity, never by age, and folds any
extra rows onto that one without moving a coin.

The Arena and the Coin Thief pay through the server. Both used to settle into a
device-local ledger, so the coins they paid never reached the account. The Arena
asks the server for its round and settles through it; the Coin Thief, which had
a server machine nothing ever called, now has a route and is read from it. A
round with no issued match pays nothing rather than paying locally.

Episodes are priced. The first three of every series are free, episodes 4 to 10
cost 45 coins, and episode 11 onwards cost 60, applied across the catalogue; the
app shows the price and the unlock, and the website previews exactly one episode
per series and refuses the rest without a session and an unlock.

## 1.2.0+49

The app moves to a new Firebase project, `hero-drama`, and a new signing
identity. The old project belonged to a personal Google account and could not be
used for the store; the new one carries its own Android app, the upload key's
SHA-1, and anonymous sign-in, and the API verifies tokens from it. Four places
that still named the old project were corrected (`render.yaml`, the iOS URL
scheme, the example `google-services.json`, and the launch checklist), and the
backend now accepts both issuer forms Firebase has used.

Store readiness: the listing and legal documents were regenerated, the QA
harness is written down, and `docs/store/signing.md` records that the old
keystore's material was exposed and must never sign a store build.

Not in this version yet, and they land with the store build rather than being
claimed here: ads, subscriptions and the Meta SDK removed from the build, the
Shorts feed's page preload, real-user Arena matchmaking in the app, and the coin
price shown from episode 4 onwards. Each of those gets its own line here when the
commit that does it is in the tree.

## 1.1.22+48

The Skip Intro button keeps clear of the caption at every text size. At 200% on a
320-wide screen its bottom edge sat 25.6 px inside the caption pill: the pill grows
with the text scale and the button's flat offset did not. It now measures the pill
the way the toast measures the scrubber, so it sits 10 px above it at both scales,
and at 100% it does not move. `test/skip_intro_caption_clearance_test.dart` measures
both rects.

Three guards for behaviour that worked and was never pinned. The Settings social
buttons open the owner's own pages, asserted on the URL that reaches the launcher.
Sequential unlocking refuses an out-of-order unlock, names the episode that is
missing, spends nothing, and lets the same call through once the prerequisite is
owned. The companion toast is warm gold and the error toast is still the error
colour.

The adversarial probe suite is in CI. It boots the real server and runs 51 attacks;
it fails the build on any CONFIRMED verdict or on a probe that could not run. One
probe is expected not to run: the rewarded-ad tamper cannot open a session on a
fresh database, because the ad reward ships at 0, so the count is asserted at
exactly one and any second one fails the build.

## 1.1.21+47

The player, readable at any text size. Three defects the 200% sweep found on it,
all measured before and after. The episode title was cut mid-word at 200%: chrome
type now stops at 1.3x and ellipsises. The header and the caption sat on whatever
the video was showing: a gradient scrim now runs behind the top chrome and behind
the caption. The companion's line was painted in the operator accent, which is
crimson by default and read as an error: it has its own warm-gold toast, and that
toast now clears the caption band instead of landing on it. The caption pill no
longer runs under the action rail at 200%: its right inset follows the text scale,
84 at 100% and 134.4 at 200%.

The trailer. The catalogue carried a trailer URL that nothing played. The series
page now offers a Trailer control when the series has one, and says so instead of
showing a black rectangle when the URL fails.

The browsing image ad closes from its first frame, and its 40-second cadence is
its own: the once-per-session and ten-minute rules belong to the app-open ad and
no longer swallow it.

A daily coin ceiling, 2400 by default, read from the dashboard, and a series page
that prints its trial line once instead of twice.

A row that scrolls sideways no longer looks finished at the screen edge. The
arena's period tabs and discover's filter tabs and chip strips fade their
trailing edge while there is more past it, so a tab that runs off the edge at
200% reads as "there is more" rather than as a cut word. The arena lobby's list
fades at its fold at every text scale, not only above 150%.

## 1.1.20+46

The arena, at peak. A round played in the evening at maximum pace could deal an
opponent whose power equalled the most the round could yield, and a duel is won
only on strictly greater power, so the best play available drew instead of
winning. The dealt opponent now stays strictly below what the round can yield in
every window: 10 against 11 at the defaults, in the evening as well as the day. A
test pins it: at maximum pace with the peak window on, the dealt opponent is
strictly less than the ceiling the round can yield.

The text-scale survey now measures 360x800 and 411x891, the two phone shapes most
people hold, in both languages at 200%, and every surface is clean on both. It
also fails the build when a surface surveys fewer screens than it lists, so a case
that stops being generated is as loud as one that fails.

## 1.1.19+45

Large text, in both languages. Navigation labels are whole words on one line at
any text size, and the bar keeps its height in Chinese as well as English; the
taller Chinese line box had been pushing it 2.5 px taller at 200% on a 320 wide
phone. Poster titles fill their lines with whole words and cut only the one word
that cannot fit, so a long title still reads "The CEO's Reven..." where one line
would have read "The C...". My list labels stay on one line, and the arena's
challenge button moves under the sentence instead of squeezing it.

At 200% the navigation labels sit visibly smaller than the rest of the screen.
The bar stops following the phone at 130% and sizes each label to fit its cell,
which is what keeps the labels whole and the bar its height. Every other surface
follows the phone all the way up.

The text-scale survey now fails the build when a word is broken across two
lines, in both languages, at 200%.

Behind it: the arena's opponent card sizes from the round's episodes instead of a
fixed shape, and the arena round settings are served by the backend and set on
the admin tab.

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
