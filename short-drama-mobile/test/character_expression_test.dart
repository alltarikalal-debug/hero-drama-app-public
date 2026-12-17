import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/services/character/character_expression.dart';

void main() {
  test('trigger sets a live mood and the sequence moves', () {
    final e = CharacterExpression.forTest();
    expect(e.mood, isNull);
    e.trigger(CharacterMood.joyful);
    expect(e.mood, CharacterMood.joyful);
    expect(e.active, isTrue);
    expect(e.seq, 1);
    e.trigger(CharacterMood.touched);
    expect(e.mood, CharacterMood.touched);
    expect(e.seq, 2);
    e.clear();
    expect(e.mood, isNull);
  });

  test('a mood expires by itself', () async {
    final e = CharacterExpression.forTest();
    e.trigger(CharacterMood.surprised, hold: const Duration(milliseconds: 30));
    expect(e.mood, CharacterMood.surprised);
    await Future<void>.delayed(const Duration(milliseconds: 70));
    expect(e.mood, isNull);
    expect(e.active, isFalse);
  });

  test('each mood maps to its delivered pose file', () {
    expect(CharacterMood.surprised.pose, 'surprised');
    expect(CharacterMood.joyful.pose, 'joyful');
    expect(CharacterMood.touched.pose, 'touched');
  });
}
