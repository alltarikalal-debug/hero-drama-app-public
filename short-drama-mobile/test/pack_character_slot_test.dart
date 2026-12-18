// The single animation slot: which figure animates is decided by whether its
// tab is the one on screen, not by which view mounted first. Every tab stays
// mounted in the shell's IndexedStack, so the mount-order rule used to let a
// figure on a hidden tab hold the slot and leave the visible one frozen - the
// owner's "the character is not moving" report.
import 'package:drama_now/presentation/character/widgets/pack_character.dart';
import 'package:drama_now/services/character/pack_characters.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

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

String? resolvedFor(List<String> logs, String characterId) {
  for (final line in logs.reversed) {
    if (line.contains('resolve id=$characterId ') ||
        line.contains('resolve id=$characterId  ')) {
      final match = RegExp(r'still=(true|false)').firstMatch(line);
      return match?.group(1);
    }
  }
  return null;
}

Widget app({required bool hiddenVisible, required bool shownVisible}) {
  return MaterialApp(
    home: Scaffold(
      body: Column(children: [
        PackTabVisibility(
          visible: hiddenVisible,
          child: const PackCharacterView(
              characterId: 'thunder', moment: PackMoment.idle, height: 120),
        ),
        PackTabVisibility(
          visible: shownVisible,
          child: const PackCharacterView(
              characterId: 'viper', moment: PackMoment.idle, height: 120),
        ),
      ]),
    ),
  );
}

void main() {
  testWidgets('a figure on a hidden tab does not hold the slot',
      (tester) async {
    final logs = captureLogs();
    // The hidden one mounts first: on the old mount-order rule it would keep
    // the slot and the visible one would draw its still.
    await tester.pumpWidget(app(hiddenVisible: false, shownVisible: true));
    await tester.pump(const Duration(milliseconds: 20));

    expect(resolvedFor(logs, 'viper'), 'false',
        reason: 'the visible figure must resolve its clip: $logs');
    expect(resolvedFor(logs, 'thunder'), 'true',
        reason: 'the hidden figure must draw its still: $logs');
  });

  testWidgets('the slot follows the tab when it changes', (tester) async {
    final logs = captureLogs();
    await tester.pumpWidget(app(hiddenVisible: true, shownVisible: false));
    await tester.pump(const Duration(milliseconds: 20));
    expect(resolvedFor(logs, 'thunder'), 'false',
        reason: 'thunder is the visible tab first: $logs');

    logs.clear();
    await tester.pumpWidget(app(hiddenVisible: false, shownVisible: true));
    await tester.pump(const Duration(milliseconds: 20));

    expect(resolvedFor(logs, 'viper'), 'false',
        reason: 'the slot must move to the newly visible tab: $logs');
    expect(resolvedFor(logs, 'thunder'), 'true',
        reason: 'the tab that went away must release the slot: $logs');
  });

  testWidgets('a priority figure hands the slot back when it goes',
      (tester) async {
    final logs = captureLogs();
    Widget build({required bool withPeek}) => MaterialApp(
          home: Scaffold(
            body: Column(children: [
              const PackCharacterView(
                  characterId: 'thunder', moment: PackMoment.idle, height: 120),
              if (withPeek)
                const PackCharacterView(
                    characterId: 'viper',
                    moment: PackMoment.greeting,
                    height: 120,
                    priority: true),
            ]),
          ),
        );

    await tester.pumpWidget(build(withPeek: false));
    await tester.pump(const Duration(milliseconds: 20));
    expect(resolvedFor(logs, 'thunder'), 'false');

    // The peek appears: it takes the slot.
    logs.clear();
    await tester.pumpWidget(build(withPeek: true));
    await tester.pump(const Duration(milliseconds: 20));
    expect(resolvedFor(logs, 'viper'), 'false',
        reason: 'the priority figure animates while it is up: $logs');

    // The peek goes: the resident figure gets its animation back.
    logs.clear();
    await tester.pumpWidget(build(withPeek: false));
    await tester.pump(const Duration(milliseconds: 20));
    expect(resolvedFor(logs, 'thunder'), 'false',
        reason: 'the resident must take the slot back: $logs');
  });
}
