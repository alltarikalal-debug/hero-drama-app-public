// Item: the companion on the visible tab has to animate, on a real device.
//
// This is the device-level half of the peek fix. The widget test
// (test/pack_character_home_animation_test.dart) proves the rule on the shell
// arrangement; this one boots the real app on an Android runtime, lands on
// Home and reads what the companion actually resolved. The owner has reported
// twice that the character does not move, so the evidence that closes it is a
// line from a running app, not a widget tree in a test harness.
//
// No dart-define and no debug-only build flag: PackCharacterView's resolve log
// is behind PACK_CHARACTER_LOG, which the shipping build does not set, and the
// artefact under test must stay the artefact handed over. The test flips the
// flag in its own isolate before the app boots, which is the same library the
// app builds its widgets from.
//
// Run with: flutter test integration_test/companion_animation_test.dart -d <device>
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:drama_now/main.dart' as app;
import 'package:drama_now/presentation/character/widgets/pack_character.dart';
import 'package:drama_now/presentation/main_tabs/main_tabs.dart';

/// Pumps frames until [finder] matches or [limit] passes. pumpAndSettle never
/// arrives in this app: the splash, the bubbles and the companion animate
/// forever.
Future<bool> waitFor(
  WidgetTester tester,
  Finder finder, {
  Duration limit = const Duration(seconds: 60),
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

  testWidgets('the companion on the visible tab resolves a clip, not its still',
      (tester) async {
    // app.main() installs production globals; restore them so one red test
    // does not poison the next (the framework checks ErrorWidget.builder at the
    // end of the body, before tearDown).
    final savedErrorWidgetBuilder = ErrorWidget.builder;
    final savedOnError = FlutterError.onError;
    try {
      // A returning user with consent already recorded, so the splash routes
      // straight to the shell instead of the first-launch screen. These are the
      // keys OnboardingService reads (onboarding_service.dart:34-39).
      SharedPreferences.setMockInitialValues({
        'onboarding_completed': true,
        'privacy_accepted': true,
        'analytics_enabled': false,
        'profiling_enabled': false,
        'consent_version': 1,
        'consent_timestamp': DateTime.now().toIso8601String(),
      });

      // Before the app boots, so every mount's first build is recorded.
      final lines = <String>[];
      packCharacterLogEnabled = true;
      packCharacterLogSink = lines.add;

      app.main();

      expect(await waitFor(tester, find.byType(MainTabs), limit: const Duration(seconds: 90)),
          isTrue,
          reason: 'the app never reached the shell (Home); lines seen: '
              '${lines.take(20).join(' | ')}');

      // The companion mounts with the Home banner. Give the decode and the slot
      // handoff time to settle, then read what the visible mount resolved.
      final end = DateTime.now().add(const Duration(seconds: 60));
      var animated = false;
      while (DateTime.now().isBefore(end)) {
        await tester.pump(const Duration(milliseconds: 250));
        tester.takeException();
        if (lines.any((l) =>
            l.contains('visible=true') &&
            l.contains('still=false') &&
            l.contains('animating=true'))) {
          animated = true;
          break;
        }
      }

      final tail = lines.length <= 30 ? lines.join('\n') : lines.sublist(lines.length - 30).join('\n');
      expect(animated, isTrue,
          reason: 'no PackCharacterView on the visible tab ever resolved a clip '
              'on this device; the last lines were:\n$tail');
    } finally {
      packCharacterLogEnabled = false;
      packCharacterLogSink = null;
      ErrorWidget.builder = savedErrorWidgetBuilder;
      FlutterError.onError = savedOnError;
    }
  });
}
