// The player's gesture tutorial speaks the language the screen is drawn in.
//
// The hints used to print a zt('中文', 'English') pair, so the words came from
// the process-wide ZT.code rather than from the widget tree: a zh tree with the
// code left at 'en' drew a Chinese title over four English hints, and a test
// could not say which language it was looking at. They read AppLocalizations
// from the tree now, so mounting the overlay under a locale is enough to know.

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/drama/widgets/player_tutorial_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget host({required Locale locale}) => MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Stack(children: [PlayerTutorialOverlay(onDismiss: () {})]),
      ),
    );

void main() {
  testWidgets('a Chinese player teaches the gestures in Chinese',
      (tester) async {
    await tester.pumpWidget(host(locale: const Locale('zh')));
    await tester.pump();

    expect(find.text('播放手势'), findsOneWidget,
        reason: 'the tutorial title is not the Chinese one');
    expect(find.text('上下滑动'), findsOneWidget,
        reason: 'the swipe hint is not the Chinese one');
    expect(find.text('左侧调亮度，右侧调音量'), findsOneWidget,
        reason: 'the edge hint body is not the Chinese one');
    expect(find.text('知道了'), findsOneWidget,
        reason: 'the dismiss button is not the Chinese one');
    expect(find.text('Player gestures'), findsNothing,
        reason: 'an English title survived on a Chinese screen');
  });

  testWidgets('an English player reads the same words as before',
      (tester) async {
    await tester.pumpWidget(host(locale: const Locale('en')));
    await tester.pump();

    expect(find.text('Player gestures'), findsOneWidget);
    expect(find.text('Swipe up or down'), findsOneWidget);
    expect(find.text('Left edge: brightness. Right edge: volume.'),
        findsOneWidget);
    expect(find.text('Got it'), findsOneWidget);
    expect(find.text('播放手势'), findsNothing,
        reason: 'Chinese copy appeared on an English screen');
  });
}
