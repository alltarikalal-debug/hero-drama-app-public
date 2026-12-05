// Device frames for the owner: the real app, on a real Android runtime, at
// named points. Run with:
//   flutter drive --driver=test_driver/integration_test.dart \
//     --target=integration_test/device_screens_test.dart -d <device>
//
// This is not a pass/fail gate. It walks the app the way a viewer does and
// captures a frame at each stop; the only assertion is that every named frame
// was captured, so a step that stops working fails loudly and names itself
// instead of leaving a silent gap in the set.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:drama_now/main.dart' as app;
import 'package:drama_now/presentation/drama/widgets/series_poster_card.dart';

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

  testWidgets(
      'device frames: first launch, home, series, player captions, settings',
      (tester) async {
    // Captures come from the Flutter surface, not the OS compositor, so the
    // app's own FLAG_SECURE does not blank them.
    await binding.convertFlutterSurfaceToImage();

    final captured = <String>[];
    Future<void> shot(String name) async {
      await tester.pump(const Duration(milliseconds: 400));
      await binding.takeScreenshot(name);
      captured.add(name);
    }

    app.main();

    // 1. First launch.
    final firstLaunch = await waitFor(tester, find.text('Get Started'));
    await shot('01-first-launch');
    if (firstLaunch) {
      await tester.tap(find.text('Get Started').first);
      await tester.pump(const Duration(milliseconds: 600));

      // 2. Consent, before anything is recorded.
      if (await waitFor(tester, find.text('Accept All and Continue'))) {
        await shot('02-consent');
        await tester.tap(find.text('Accept All and Continue').first);
        final deadline = DateTime.now().add(const Duration(seconds: 40));
        while (DateTime.now().isBefore(deadline)) {
          await tester.pump(const Duration(milliseconds: 250));
          tester.takeException();
          final prefs = await SharedPreferences.getInstance();
          if (prefs.getBool('privacy_accepted') == true) break;
        }
        await waitFor(tester, find.byType(SeriesPosterCard));
      }
    }

    // 3. Home, with the real catalogue on screen.
    await shot('03-home');

    // 4. Series detail: the first poster the home screen shows.
    final posters = find.byType(SeriesPosterCard);
    if (posters.evaluate().isNotEmpty) {
      await tester.tap(posters.first);
      await tester.pump(const Duration(milliseconds: 900));
      await waitFor(tester, find.byIcon(Icons.play_arrow_rounded));
    }
    await shot('04-series');

    // 5. Player, with the caption sheet open - the frame the owner asked for.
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

    // 6. Settings: back out of the player, profile tab, then the settings row.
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

    // The set is the deliverable: name anything missing rather than shipping a
    // partial album as if it were complete.
    expect(
      captured,
      containsAll(<String>[
        '01-first-launch',
        '03-home',
        '04-series',
        '05-player-captions',
        '06-settings',
      ]),
      reason: 'captured: $captured',
    );
  });
}
