# Build configuration decisions

## USE_REMOTE_API_URL is deliberately off in 1.1.11

`apk.yml` bakes the server address at build time (`--dart-define=API_BASE_URL=`),
and `RemoteConfigService.apiBaseUrl` reads Remote Config only when the build
opts in with `--dart-define=USE_REMOTE_API_URL=true`
(`remote_config_service.dart:135-158`).

The opt-in is **not** set for 1.1.11, on purpose. Precedence with the define on
is: Remote Config's `api_base_url` when non-empty, otherwise the build-time
`API_BASE_URL`. With an empty Remote Config value the app behaves exactly as it
does today, so the define would be harmless *today* - but this Firebase project
is inherited from a template and its comment in the code records that it once
held a published `api_base_url` that answered 405. With the define on, such a
value becomes the primary host for every request, with a per-request failure
and fallback before the mock: slow, and it hides a broken server behind an app
that still looks fine. There is no server yet, so the define buys nothing.

Make this change in the build that ships alongside the server, and only after
Remote Config's `api_base_url` is empty or correct:

    flutter build apk --release --dart-define=USE_REMOTE_API_URL=true

## Ads

Ad unit ids resolve dashboard value first, then `--dart-define`, then Google's
test id (`lib/core/ads_config.dart`). `AppConfigService.interstitialEnabled`
defaults **true** (`app_config_service.dart:95-96`), so a dashboard that omits
the key leaves the player interstitial on; a dashboard that sets it false turns
it off whatever AdsConfig says.

iOS `Runner/Info.plist` still carries Google's test App ID
(`ca-app-pub-3940256099942544~1458002511`). Fine for an Android-first 1.1.11;
it must be replaced before any iOS build is submitted.
