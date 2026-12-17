/// Every QA dart-define in one place.
///
/// A QA build is a release build with `--dart-define=QA_CAPTURE=true` plus the
/// switches below, and nothing here is ever set in a real build or a store
/// build. Reading them through one object is what lets the boot decisions ask a
/// single question - "is this a QA boot that names its screen?" - instead of
/// testing three constants in three places.
///
/// That question is the point. Every screen the first-run chain grows later
/// (consent, the onboarding carousel, the interest picker, whatever comes next)
/// must not be able to block a QA boot by default: [straightToShell] answers
/// for the whole chain, so a gate added next month cannot silently re-enter the
/// QA path and eat another four emulator runs.
class QaBoot {
  QaBoot._();

  /// Every QA emulator build sets this; no real build does.
  static const bool capture = bool.fromEnvironment('QA_CAPTURE');

  /// `--dart-define=QA_SKIP_CONSENT=true`: treat the consent screen as
  /// answered.
  static const bool skipConsent = bool.fromEnvironment('QA_SKIP_CONSENT');

  /// `--dart-define=QA_SKIP_ONBOARDING=true`: treat the first-run carousel as
  /// seen.
  static const bool skipOnboarding = bool.fromEnvironment('QA_SKIP_ONBOARDING');

  /// `--dart-define=QA_START_SCREEN=games`: the screen a QA boot opens on.
  static const String startScreen = String.fromEnvironment('QA_START_SCREEN');

  /// `--dart-define=QA_START_ROUTE=/qa-effects`: the route a QA boot opens on.
  static const String startRoute = String.fromEnvironment('QA_START_ROUTE');

  /// `--dart-define=QA_GUEST_SESSION=true`: take a server session even on a
  /// fresh install, by signing in anonymously and exchanging the Firebase ID
  /// token at POST /auth/firebase.
  ///
  /// The shipping app deliberately does not do this: AppBootstrap only ensures
  /// a session when one already exists, so a new install reaches the login
  /// flow with no session instead of silently becoming a guest. A QA run has no
  /// way to sign in, so without this every authenticated call - playback above
  /// all - answers 401 and the player opens with an empty URL. QA only, and it
  /// changes nothing in a build that does not set it.
  static const bool guestSession = bool.fromEnvironment('QA_GUEST_SESSION');

  /// A QA build that names the screen or route it wants boots straight to the
  /// shell, past consent, past the carousel, past anything else the first-run
  /// chain adds later. Naming a screen is the request; answering first-run
  /// questions on the way is not part of it.
  static bool get straightToShell =>
      capture && (startScreen.isNotEmpty || startRoute.isNotEmpty);
}

/// The route a QA screen boot opens on. [QaStartScreen] is the widget that
/// turns `QA_START_SCREEN=games` into the Games tab, and for months nothing
/// mounted it: the define only suppressed the interest picker, so every QA run
/// that named a screen landed on Discover and the harness tapped coordinates on
/// a screen it never reached (runs 47945518468 and 47945529791, 2026-12-08).
const String kQaScreenRoute = '/qa-start-screen';

/// The route name the QA player is pushed under, so a test can say the player
/// is a route of its own and not the first one.
const String kQaPlayerRoute = '/qa/player';

/// The route the app opens on, from the two QA defines that can name one.
///
/// Empty means the normal splash entry. A named route wins over a named screen,
/// because a route is the more specific request. This is the one place the
/// entry decision is made, so a test can check the matrix without a
/// `--dart-define` on the test runner.
String qaEntryFor({String startScreen = '', String startRoute = ''}) {
  if (startRoute.isNotEmpty) return startRoute;
  if (startScreen.isNotEmpty) return kQaScreenRoute;
  return '';
}
