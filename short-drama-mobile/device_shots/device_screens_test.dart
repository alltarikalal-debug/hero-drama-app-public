// Device frames for the owner: the real app, on a real Android runtime, at
// named points. Deliberately NOT under integration_test/: this is not a
// product gate. It lives in its own workflow with its own emulator, so a
// screenshot run that dies can never redden the job that says the app is
// sound.
//
// One drive invocation per group, so a crash loses the group it was in and
// not the frames the earlier groups already captured:
//   flutter drive --driver=test_driver/integration_test.dart \
//     --target=device_shots/device_screens_test.dart \
//     --dart-define=DS_GROUP=launch|series|settings -d <device>
//
// Every capture prints FRAME <name> <path> as it lands, because a log that
// names what it captured is worth more than an artifact bundle.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:drama_now/main.dart' as app;
import 'package:drama_now/presentation/drama/widgets/series_poster_card.dart';

/// Which stops this invocation captures. 'all' walks the whole app in one go
/// and is what a local run uses.
const String kGroup = String.fromEnvironment('DS_GROUP', defaultValue: 'all');

/// Which language the run captures. Empty means the app's own choice (device
/// locale). The emulator image cannot be driven by taps - uiautomator dump
/// fails on it, so nothing can be found by label - so the language is seeded
/// where the app reads it instead of being selected in the UI.
const String kLocale = String.fromEnvironment('DS_LOCALE', defaultValue: '');

bool wants(String group) => kGroup == 'all' || kGroup == group;

/// Pumps until [finder] matches or [limit] passes. The app never settles: the
/// splash, the bubbles and the onboarding decorations animate forever, so
/// pumpAndSettle is not usable anywhere here.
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
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('device frames: group $kGroup', (tester) async {
    // Captures come from the Flutter surface, not the OS compositor, so the
    // app's own FLAG_SECURE does not blank them.
    await binding.convertFlutterSurfaceToImage();

    final captured = <String>[];
    Future<void> shot(String name) async {
      await tester.pump(const Duration(milliseconds: 400));
      await binding.takeScreenshot(name);
      captured.add(name);
      debugPrint('FRAME $name screenshots/$name.png');
    }

    Future<void> passOnboarding() async {
      if (!await waitFor(tester, find.text('Get Started'),
          limit: const Duration(seconds: 20))) {
        return;
      }
      if (wants('launch')) await shot('01-first-launch');
      await tester.tap(find.text('Get Started').first);
      await tester.pump(const Duration(milliseconds: 600));
      if (await waitFor(tester, find.text('Accept All and Continue'),
          limit: const Duration(seconds: 20))) {
        if (wants('launch')) await shot('02-consent');
        await tester.tap(find.text('Accept All and Continue').first);
        final deadline = DateTime.now().add(const Duration(seconds: 40));
        while (DateTime.now().isBefore(deadline)) {
          await tester.pump(const Duration(milliseconds: 250));
          tester.takeException();
          final prefs = await SharedPreferences.getInstance();
          if (prefs.getBool('privacy_accepted') == true) break;
        }
      }
    }

    if (kLocale.isNotEmpty) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('app_locale', kLocale);
      debugPrint('LOCALE seeded app_locale=$kLocale');
    }
    app.main();

    await passOnboarding();
    await waitFor(tester, find.byType(SeriesPosterCard));

    if (wants('launch')) {
      await shot('03-home');
    }

    if (wants('series')) {
      final posters = find.byType(SeriesPosterCard);
      if (posters.evaluate().isNotEmpty) {
        await tester.tap(posters.first);
        await tester.pump(const Duration(milliseconds: 900));
        await waitFor(tester, find.byIcon(Icons.play_arrow_rounded));
      }
      await shot('04-series');
      if (find.byIcon(Icons.play_arrow_rounded).evaluate().isNotEmpty) {
        await tester.tap(find.byIcon(Icons.play_arrow_rounded).first);
        await tester.pump(const Duration(milliseconds: 1200));
        final cc = find.byIcon(Icons.closed_caption_rounded);
        if (await waitFor(tester, cc, limit: const Duration(seconds: 25))) {
          await tester.tap(cc.first);
          await tester.pump(const Duration(milliseconds: 700));
        }
      }
      await shot('05-player-captions');
    }

    if (wants('settings')) {
      await tester.pump(const Duration(milliseconds: 400));
      if (find.byIcon(Icons.arrow_back).evaluate().isNotEmpty) {
        await tester.tap(find.byIcon(Icons.arrow_back).first);
        await tester.pump(const Duration(milliseconds: 600));
      }
      if (find.byIcon(Icons.settings_rounded).evaluate().isEmpty) {
        for (final icon in [Icons.person_rounded, Icons.person_outline]) {
          if (find.byIcon(icon).evaluate().isNotEmpty) {
            await tester.tap(find.byIcon(icon).first);
            await tester.pump(const Duration(milliseconds: 700));
            break;
          }
        }
      }
      if (await waitFor(tester, find.byIcon(Icons.settings_rounded),
          limit: const Duration(seconds: 20))) {
        await tester.tap(find.byIcon(Icons.settings_rounded).first);
        await tester.pump(const Duration(milliseconds: 900));
      }
      await shot('06-settings');
    }

    final required = <String>[
      if (wants('launch')) '01-first-launch',
      if (wants('launch')) '03-home',
      if (wants('series')) '04-series',
      if (wants('series')) '05-player-captions',
      if (wants('settings')) '06-settings',
    ];
    debugPrint('FRAMES group=$kGroup captured=$captured');
    expect(captured, containsAll(required), reason: 'captured: $captured');
  });
}
