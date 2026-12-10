// Item 12: the scene list on the profile page says what is open and what is next.
import 'package:drama_now/presentation/character/widgets/scene_unlocks_card.dart';
import 'package:drama_now/services/companion/scene_unlocks.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

Widget host(int level) => Sizer(
      builder: (_, __, ___) => MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(body: SceneUnlocksCard(levelOverride: level)),
      ),
    );

void main() {
  testWidgets('a low level shows everything locked and names the next scene',
      (t) async {
    await t.pumpWidget(host(1));
    await t.pump();

    expect(find.byKey(const Key('scene_unlocks_card')), findsOneWidget);
    expect(t.widget<Text>(find.byKey(const Key('scene_unlocks_level'))).data,
        'Level 1');
    final next = SceneUnlocks.scenes.first;
    expect(find.byKey(const Key('scene_unlocks_next')), findsOneWidget);
    expect(find.textContaining(next.enTitle), findsWidgets);
  });

  testWidgets('a level opens the scenes at or below it', (t) async {
    await t.pumpWidget(host(5));
    await t.pump();

    // The first two scenes are open at level 5; the third is not.
    expect(find.byKey(const Key('scene_row_first-meeting')), findsOneWidget);
    expect(find.byKey(const Key('scene_row_lantern-night')), findsOneWidget);
    expect(find.byKey(const Key('scene_row_rain-shelter')), findsOneWidget);
    expect(find.text('Open'), findsNWidgets(2));
  });

  testWidgets('everything open means no next line', (t) async {
    await t.pumpWidget(host(999));
    await t.pump();

    expect(find.byKey(const Key('scene_unlocks_next')), findsNothing);
    expect(find.text('Open'), findsNWidgets(SceneUnlocks.scenes.length));
  });

  testWidgets('one level to go is singular, never "1 levels"', (t) async {
    await t.pumpWidget(host(1));
    await t.pump();

    final next = SceneUnlocks.scenes.first;
    final text =
        t.widget<Text>(find.byKey(const Key('scene_unlocks_next'))).data!;
    // The count the card prints for a brand new account is exactly one, so the
    // noun has to be singular. "1 levels to go" is what the device showed.
    expect(text, contains('${SceneUnlocks.levelsToGo(next, 1)}'));
    expect(text, isNot(contains('1 levels')));
    expect(text, contains('1 level to go'));
  });
}
