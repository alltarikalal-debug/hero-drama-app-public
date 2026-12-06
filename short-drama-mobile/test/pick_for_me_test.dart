import 'package:drama_now/services/recommend.dart';
import 'package:flutter_test/flutter_test.dart';

/// Defect 172b: "Pick for me" must pick. The sheet used to return before
/// opening when no character was chosen (Classic mode) or when the feed had no
/// genre match, so the control looked pressable and did nothing.
void main() {
  const items = [
    RecItem('1', 'Romance'),
    RecItem('2', 'Revenge'),
    RecItem('3', 'Fantasy'),
  ];

  test('picks without a character, which is Classic mode', () {
    final pick = pickForViewer(items: items, characterId: null, finished: {});
    expect(pick, isNotNull);
    expect(pick!.id, '1', reason: 'the first unfinished item stands in');
  });

  test('picks the character genre when there is one', () {
    final pick =
        pickForViewer(items: items, characterId: 'huoling', finished: {});
    expect(pick!.id, '2', reason: 'huoling likes Revenge');
  });

  test('still picks when every genre match is finished', () {
    final pick = pickForViewer(
        items: items, characterId: 'huoling', finished: {'2'});
    expect(pick, isNotNull);
    expect(pick!.id, isNot('2'));
  });

  test('still picks when everything is finished', () {
    final pick = pickForViewer(
        items: items, characterId: 'luna', finished: {'1', '2', '3'});
    expect(pick, isNotNull, reason: 'a finished catalogue still opens a title');
  });

  test('null only when there is nothing to show', () {
    expect(pickForViewer(items: const [], characterId: 'luna', finished: {}),
        isNull);
  });
}
