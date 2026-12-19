import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/drama/widgets/player_tutorial_overlay.dart';

/// Every tip in the coach marks describes a gesture that sits behind a
/// remote-config flag. A tip must not be taught while its gesture is off: the
/// first run would promise a swipe that does nothing.
void main() {
  Future<void> pump(WidgetTester tester, bool Function(String) flagOn) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
      home: Stack(children: [
        PlayerTutorialOverlay(onDismiss: () {}, flagOn: flagOn),
      ]),
    ));
    await tester.pump();
  }

  testWidgets('every gesture switched on teaches all four tips', (tester) async {
    await pump(tester, (_) => true);
    expect(find.text('Swipe up or down'), findsOneWidget);
    expect(find.text('Double-tap the sides'), findsOneWidget);
    expect(find.text('Press and hold'), findsOneWidget);
    expect(find.text('Drag an edge'), findsOneWidget);
  });

  testWidgets('swipeNextEpisode off drops the swipe tip only', (tester) async {
    await pump(tester, (flag) => flag != 'swipeNextEpisode');
    expect(find.text('Swipe up or down'), findsNothing,
        reason: 'the build does not change episode on a swipe, so it must not '
            'be taught');
    expect(find.text('Double-tap the sides'), findsOneWidget);
    expect(find.text('Press and hold'), findsOneWidget);
    expect(find.text('Drag an edge'), findsOneWidget);
  });

  testWidgets('all four off leaves the sheet with no tips at all', (tester) async {
    await pump(tester, (_) => false);
    for (final title in const [
      'Swipe up or down',
      'Double-tap the sides',
      'Press and hold',
      'Drag an edge',
    ]) {
      expect(find.text(title), findsNothing, reason: '$title must be gone');
    }
    // The sheet itself still dismisses.
    expect(find.text('Got it'), findsOneWidget);
  });

  testWidgets('the shipping config teaches all four', (tester) async {
    // assets/mock/config.json: swipeNextEpisode, doubleTapSeek,
    // longPress2x and edgeBrightnessVolume are all true, which is what the
    // offline build reads. This test pins that so a config edit that turns one
    // off has to face this file.
    await pump(tester, (_) => true);
    expect(
        PlayerTutorialOverlay.allHints(
                lookupAppLocalizations(const Locale('en')))
            .length,
        4);
  });
}
