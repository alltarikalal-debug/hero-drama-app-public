# Content rating (IARC questionnaire) and Data safety

Answers below are the honest answers for the app as it is built today. They are
what to tick in Play Console > Policy > App content. If a feature changes, the
answers have to change with it.

## Content rating questionnaire (IARC)

| Question area | Answer | Why |
| --- | --- | --- |
| Violence | Mild / infrequent, fantasy or dramatic only | The dramas are relationship, revenge and family stories. Some pushing, slapping, threat scenes. No blood, no gore, no weapons focus. |
| Sexuality | Mild suggestive themes, no sexual content | Romantic tension and kissing. No nudity, no sex scenes. |
| Language | Mild / infrequent | Occasional strong words in dialogue and in user comments. |
| Controlled substances | None | No drug or alcohol promotion in the app's own content. |
| Gambling | No real-money gambling | The reward wheel and the coin games pay in in-app coins only. Coins cannot be cashed out, transferred, or exchanged for money. Declare "simulated gambling" = no; declare the in-app purchases instead. |
| Horror / fear | None | Not a horror catalogue. |
| User-generated content | Yes — comments and ratings | Viewers can post comments and rate series. There is moderation and a report path. |
| Users can interact / share | Yes | Sharing a series link, comments. No direct messaging between users in this build. |
| Location sharing | No | The app does not share the user's location with other users. |
| Purchases | Yes | Coins and a VIP subscription. |
| Ads | Yes | AdMob interstitial and rewarded ads, never in the first two episodes of a series, none for VIP. |
| Personal information | Email / account id if the user signs in | See the privacy policy the app ships with. |

Expected outcome: **Teen / 12+** with "Contains ads" and "In-app purchases".
Minimum age in the app's own terms: 13.

## Data safety form (short version)

Collected:
- Account identifiers (email, or an anonymous guest id) — app functionality, account management.
- Watch history and progress — app functionality (Continue watching, resume).
- Purchase history — app functionality (coins, VIP).
- App activity (comments, ratings, follows) — app functionality.
- Diagnostics (crash logs via Crashlytics) — app functionality, analytics.
- Device or other ids (push token, analytics id) — app functionality, analytics, advertising.

Shared with third parties:
- Advertising partners (AdMob) — advertising, with consent where required.
- Analytics / crash reporting (Firebase Analytics, Crashlytics).
- Purchase processor (Google Play Billing / RevenueCat) — payment.

Not collected: precise location, contacts, SMS, health data, photos, files.

Deletion: in-app Account > Delete account, or by email. Deletion removes profile,
watch history, favourites, coin balance and ledger; an active subscription must be
cancelled separately in Google Play.

## What must be true before submitting

- The privacy policy URL resolves and matches the in-app policy text.
- The support email in the dashboard is a real monitored address (it is still a
  placeholder in the shipped legal text until it is set in Legal & Store).
- Ads: only real AdMob unit ids, no test units, no accidental clicks.
- The subscription screen shows the real store price and the real renewal terms.
