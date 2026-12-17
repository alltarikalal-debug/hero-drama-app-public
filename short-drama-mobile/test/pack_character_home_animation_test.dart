// The companion on the tab the viewer is looking at has to animate. This is
// the CI assertion for the owner's "the character is not moving" report: it
// lands on Home, then switches tabs the way the shell does, and fails if the
// figure on the visible tab resolves its still portrait instead of its clip.
//
// The host mirrors the real shell (main_tabs.dart): every tab stays mounted in
// an IndexedStack, each child wrapped in PackTabVisibility, with the peek in
// the shell's Stack on top of the stack - which is exactly the arrangement that
// used to leave the Home companion frozen behind a hidden figure.
import 'package:drama_now/presentation/character/widgets/pack_character.dart';
import 'package:drama_now/services/character/pack_characters.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// One parsed `PACKCHAR resolve ...` line.
class Resolved {
  Resolved(this.line);
  final String line;

  String get asset =>
      RegExp(r'asset=(\S+)').firstMatch(line)?.group(1) ?? '<none>';
  bool get isStill => line.contains('still=true');
  bool get animating => line.contains('animating=true');
  bool get ownsSlot => line.contains('owner=true');
}

List<String> captureLogs() {
  final logs = <String>[];
  packCharacterLogEnabled = true;
  packCharacterLogSink = logs.add;
  addTearDown(() {
    packCharacterLogEnabled = false;
    packCharacterLogSink = null;
  });
  return logs;
}

/// The most recent resolve line for [characterId], or null if it never built.
Resolved? latest(List<String> logs, String characterId) {
  for (final line in logs.reversed) {
    if (line.contains('resolve id=$characterId ')) return Resolved(line);
  }
  return null;
}

/// Tab 0 holds the Discover companion card, tab 2 the Rewards one. Both are
/// plain (not priority) mounts, exactly like the two CharacterBanners that are
/// alive at once in the shipping tree.
Widget shell({required int index, bool peek = false}) {
  return MaterialApp(
    home: Scaffold(
      body: Stack(children: [
        IndexedStack(index: index, children: [
          PackTabVisibility(
            visible: index == 0,
            child: const PackCharacterView(
                characterId: 'thunder',
                moment: PackMoment.greeting,
                height: 200),
          ),
          PackTabVisibility(visible: index == 1, child: const SizedBox()),
          PackTabVisibility(
            visible: index == 2,
            child: const PackCharacterView(
                characterId: 'frost', moment: PackMoment.idle, height: 120),
          ),
        ]),
        if (peek)
          const PackCharacterView(
              characterId: 'viper',
              moment: PackMoment.greeting,
              height: 160,
              priority: true),
      ]),
    ),
  );
}

Future<void> settle(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 20));
  await tester.pump(const Duration(milliseconds: 20));
}

void main() {
  testWidgets('landing on Home animates the Home companion', (tester) async {
    final logs = captureLogs();
    await tester.pumpWidget(shell(index: 0));
    await settle(tester);

    final home = latest(logs, 'thunder');
    expect(home, isNotNull, reason: 'the Home companion never built');
    // The check that must be able to fail: the still is a real, different
    // asset, so "animating" cannot be true of both.
    expect(home!.asset, isNot(endsWith('still.webp')),
        reason: 'the Home companion resolved the still portrait, not its clip: '
            '${home.line}');
    expect(home.isStill, isFalse, reason: home.line);
    expect(home.animating, isTrue, reason: home.line);
    expect(home.ownsSlot, isTrue, reason: home.line);

    // The still portrait is a real path on the same character, so the
    // assertion above distinguishes two different assets and not one name.
    final character = PackCharacters.byId('thunder');
    expect(character.still, endsWith('still.webp'));
    expect(character.clip(PackMoment.greeting), isNot(character.still));
  });

  testWidgets('switching to Rewards animates the Rewards companion',
      (tester) async {
    final logs = captureLogs();
    await tester.pumpWidget(shell(index: 0));
    await settle(tester);
    expect(latest(logs, 'thunder')?.animating, isTrue);

    // Same widgets, different tab: the shell does this on every tab tap.
    await tester.pumpWidget(shell(index: 2));
    await settle(tester);

    final rewards = latest(logs, 'frost');
    expect(rewards, isNotNull, reason: 'the Rewards companion never built');
    expect(rewards!.isStill, isFalse,
        reason: 'the Rewards companion drew its still: ${rewards.line}');
    expect(rewards.animating, isTrue, reason: rewards.line);

    // The Home card is still mounted (IndexedStack) and must have released.
    final home = latest(logs, 'thunder');
    expect(home!.isStill, isTrue,
        reason: 'the hidden Home companion kept animating: ${home.line}');
  });

  testWidgets('the peek animates over Home and hands the slot back',
      (tester) async {
    final logs = captureLogs();
    await tester.pumpWidget(shell(index: 0, peek: true));
    await settle(tester);

    // The peek is the figure the viewer asked for, so it takes the slot.
    final peek = latest(logs, 'viper');
    expect(peek, isNotNull, reason: 'the peek never built');
    expect(peek!.isStill, isFalse, reason: 'the peek drew its still: ${peek.line}');
    expect(peek.ownsSlot, isTrue, reason: peek.line);

    // And Home is not left frozen forever: when the peek goes, the companion
    // on the visible tab gets the slot back. This is the "nothing that
    // animates today stops animating" control.
    await tester.pumpWidget(shell(index: 0));
    await settle(tester);
    final home = latest(logs, 'thunder');
    expect(home!.animating, isTrue,
        reason: 'the Home companion never got the slot back: ${home.line}');
    expect(home.ownsSlot, isTrue, reason: home.line);
  });
}
