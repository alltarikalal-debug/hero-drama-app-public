// INST-10 Wave 1, batch 3: Arena.
//
// A row on the Arena board is a name, a flag, a country and a title. The flag
// is derived from the ISO code, the country name comes from the app's own
// table, and the title comes from the character the player is actually drawn
// with - with a plain "Viewer" when there is no character. These are the parts
// of the board that cannot be faked by the server.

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
    test('a known code is spelled out', () {
      expect(player(country: 'EG').countryName, 'Egypt');
      expect(player(country: 'SA').countryName, 'Saudi Arabia');
    });

    test('an unknown code is shown as it arrived, never invented', () {
      expect(player(country: 'ZZ').countryName, 'ZZ');
    });
  });

  group('the title', () {
    test('a player with no character is a Viewer', () {
      expect(player().title, 'Viewer');
    });

    test('an unknown character id falls back to Viewer', () {
      expect(player(charId: 'no-such-character').title, 'Viewer');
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
