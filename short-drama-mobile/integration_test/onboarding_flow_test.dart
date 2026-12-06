// Items 1 and 10 of the acceptance list, at widget level.
//
// The device-side acceptance scenario asserts on what the app logs, because
// uiautomator cannot read a window that never goes idle and this app never
// does (repeating animations, video, bubbles). Taps and screen assertions
// belong here, where the widget tree is the evidence.
//
// Run with: flutter test integration_test -d <device>
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:drama_now/main.dart' as app;

/// Pumps frames until [finder] matches or [limit] passes.
///
/// pumpAndSettle cannot be used anywhere in this app: the splash, the bubbles
/// and the onboarding decorations animate forever, so "settled" never arrives.
Future<bool> waitFor(
  WidgetTester tester,
  Finder finder, {
  Duration limit = const Duration(seconds: 40),
}) async {
  final end = DateTime.now().add(limit);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 250));
    tester.takeException();
    if (finder.evaluate().isNotEmpty) return true;
  }
  return false;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // app.main() installs production globals - the custom error widget and the
  // Crashlytics error handler. Production is entitled to them; a live test is
  // not, and the framework fails the next test in the process when one is left
  // changed ("The value of ErrorWidget.builder was changed by the test"). Save
  // and restore, rather than removing what production set.
  // Restoring in tearDown is too late: the framework checks ErrorWidget.builder
  // at the end of the test body, inside the binding, before tearDown callbacks
  // run. So the restore has to happen before the body returns, and it has to
  // happen on the failure path too - otherwise one red test poisons the next.
  Future<void> withProductionGlobalsRestored(Future<void> Function() body) async {
    final savedErrorWidgetBuilder = ErrorWidget.builder;
    final savedOnError = FlutterError.onError;
    try {
      await body();
    } finally {
      ErrorWidget.builder = savedErrorWidgetBuilder;
      FlutterError.onError = savedOnError;
    }
  }

  testWidgets('first launch: Get Started, then consent, then away from consent',
      (tester) async {
    await withProductionGlobalsRestored(() async {

    app.main();

    // Item 1. A fresh install lands on the first-launch screen, not on Home.
    expect(await waitFor(tester, find.text('Get Started')), isTrue,
        reason: 'GettingStartedScreen never appeared on a fresh install');
    expect(find.text('Playlist'), findsNothing,
        reason: 'Home was on screen before the first-launch screen');

    await tester.tap(find.text('Get Started').first);

    // Item 1. The consent screen must be shown before the app shell.
    expect(await waitFor(tester, find.text('Accept All and Continue')), isTrue,
        reason: 'the privacy consent screen never appeared after Get Started');

    // Nothing may be recorded before the user consents.
    final before = await SharedPreferences.getInstance();
    expect(before.getBool('privacy_accepted'), isNot(true),
        reason: 'consent was recorded before the user consented');

    await tester.tap(find.text('Accept All and Continue').first);

    // Item 1. The consent record must be written, with version and timestamp.
    var consented = false;
    final consentDeadline = DateTime.now().add(const Duration(seconds: 30));
    while (DateTime.now().isBefore(consentDeadline)) {
      await tester.pump(const Duration(milliseconds: 250));
      tester.takeException();
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool('privacy_accepted') == true) {
        consented = true;
        break;
      }
    }
    expect(consented, isTrue,
        reason: 'privacy_accepted was never written after Accept All and Continue');

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.get('consent_version'), isNotNull,
        reason: 'consent_version was not written with the record');
    expect(prefs.get('consent_timestamp'), isNotNull,
        reason: 'consent_timestamp was not written with the record');

    // The consent screen has to close once consent is recorded, or the user is
    // left on a screen whose button no longer means anything.
    var leftConsent = false;
    final leaveDeadline = DateTime.now().add(const Duration(seconds: 40));
    while (DateTime.now().isBefore(leaveDeadline)) {
      await tester.pump(const Duration(milliseconds: 250));
      tester.takeException();
      if (find.text('Accept All and Continue').evaluate().isEmpty) {
        leftConsent = true;
        break;
      }
    }
    expect(leftConsent, isTrue,
        reason: 'the consent screen never closed after Accept All and Continue');

    // Item 10 (a session must exist before Home) is not asserted here: it needs
    // a session-backed build and a reachable API, and the acceptance build has
    // neither. It stays a device-side check once the flow has a mock server.
  
    });
  });
}
