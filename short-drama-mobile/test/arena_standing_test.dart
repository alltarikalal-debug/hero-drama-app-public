// INST-10 Wave 1, batch 3: Arena.
//
// A row on the Arena board is a name, a flag, a country and a title. The flag
// is derived from the ISO code and the title comes from the character the
// player is actually drawn with. The words the row used to hardcode - "You",
// "Viewer" and an English country map - are the app's, not the payload's, so
// they now come from the interface language at the row: these tests pin what
// the data does and does not decide.

import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/services/arena/arena_repository.dart';

ArenaPlayer player({String country = 'EG', String? charId, bool isMe = false}) =>
    ArenaPlayer(
      id: 'p1',
      name: 'Tester',
      charId: charId,
      level: 3,
      bond: 40,
      country: country,
      weeklyPoints: 120,
      isMe: isMe,
    );

void main() {
  group('the flag', () {
    test('a two-letter code becomes its regional-indicator pair', () {
      expect(countryFlag('EG'), '\u{1F1EA}\u{1F1EC}');
      expect(countryFlag('us'), countryFlag('US'),
          reason: 'the code is case-insensitive');
    });

    test('anything that is not a country code yields no flag', () {
      expect(countryFlag(''), '');
      expect(countryFlag('E'), '');
      expect(countryFlag('EGY'), '');
    });
  });

  group('the country name', () {
    test('a known code is spelled out in English', () {
      expect(player(country: 'EG').countryNameFor('en'), 'Egypt');
      expect(player(country: 'SA').countryNameFor('en'), 'Saudi Arabia');
    });

    test('in any other language the app cannot name it, so it names nothing',
        () {
      // The payload carries an ISO code, not a name, and the app keeps no
      // translated map of its own. An English name in a Chinese row would be
      // worse than no name.
      expect(player(country: 'EG').countryNameFor('zh'), isNull);
      expect(player(country: 'US').countryNameFor('ar'), isNull);
    });

    test('an unknown code is never invented', () {
      expect(player(country: 'ZZ').countryNameFor('en'), isNull);
    });
  });

  group('the title', () {
    test('a player with no character has no title of its own', () {
      // The stand-in word is the interface's (arenaViewer), chosen at the row.
      expect(player().characterTitle, isNull);
    });

    test('an unknown character id yields no title rather than an English one',
        () {
      expect(player(charId: 'no-such-character').characterTitle, isNull);
    });
  });

  group('the row itself', () {
    test('carries its points and its own flag', () {
      final p = player();
      expect(p.weeklyPoints, 120);
      expect(p.flag, isNotEmpty);
      expect(p.isMe, isFalse);
    });

    test('a standing keeps the board, the player and the rank together', () {
      final me = player(isMe: true);
      final standing = ArenaStanding([me], me, 1, 1);
      expect(standing.me.isMe, isTrue);
      expect(standing.myRank, 1);
      expect(standing.total, 1);
      expect(standing.top.single.id, me.id);
    });
  });
}
