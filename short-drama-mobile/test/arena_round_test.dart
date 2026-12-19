// The Arena round payload, read the way the server sends it.
//
// The pairing is the server's: real when a player is waiting in the same round
// and band, simulated only when nobody is. The two cases carry different
// fields, and getting either wrong is a launch problem rather than a cosmetic
// one - a real opponent labelled simulated is dishonest, and a simulated
// opponent taken for real is the thing a store reviewer would read as a fake
// user.

import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/services/arena/arena_round.dart';

void main() {
  test('a real pairing is real, and its opponent is not simulated', () {
    final r = ArenaRound.fromJson({
      'roundKey': '2026-12-19-2',
      'simulated': false,
      'matched': 'real',
      'pairKind': 'real',
      'opponents': [
        {
          'id': 'u_88',
          'name': 'Nour',
          'charId': null,
          'level': 4,
          'country': 'EG',
          'weeklyPoints': 610,
          'isMe': false,
          'simulated': false,
          'real': true,
        }
      ],
    });
    expect(r.isReal, isTrue);
    expect(r.pairKind, 'real');
    expect(r.opponent!.id, 'u_88');
    expect(r.opponent!.simulated, isFalse);
    expect(r.waiting, isFalse);
  });

  test('a resumed pairing is the same opponent, not a new deal', () {
    final r = ArenaRound.fromJson({
      'roundKey': '2026-12-19-2',
      'simulated': false,
      'matched': 'real',
      'pairKind': 'real',
      'resumed': true,
      'opponents': [
        {'id': 'u_91', 'name': 'Hana', 'simulated': false}
      ],
    });
    expect(r.isReal, isTrue);
    expect(r.resumed, isTrue);
    expect(r.opponent!.id, 'u_91');
  });

  test('nobody waiting: the cast is dealt and says so, row by row', () {
    final r = ArenaRound.fromJson({
      'roundKey': '2026-12-19-2',
      'simulated': true,
      'matched': 'simulated',
      'pairKind': 'simulated',
      'waiting': true,
      'opponents': [
        {'id': 'c1', 'name': 'Yunshu', 'simulated': true, 'level': 3},
        {'id': 'c2', 'name': 'Qinghe', 'simulated': true, 'level': 2},
        {'id': 'c3', 'name': 'Luoxia', 'simulated': true, 'level': 5},
      ],
    });
    expect(r.isReal, isFalse);
    expect(r.waiting, isTrue);
    expect(r.opponents.length, 3);
    expect(r.opponents.every((o) => o.simulated), isTrue);
    expect(r.opponent!.id, 'c1', reason: 'the round is played against the first');
  });

  test('a row that does not say it is real reads as simulated', () {
    // The safe direction: an unlabelled opponent must never be presented as a
    // live player.
    final o = ArenaOpponent.fromJson({'id': 'x', 'name': 'Someone'});
    expect(o.simulated, isTrue);
    final r = ArenaRound.fromJson({
      'roundKey': 'k',
      'opponents': [
        {'id': 'x', 'name': 'Someone'}
      ],
    });
    expect(r.pairKind, 'simulated');
  });

  test('the arena switched off carries no opponents', () {
    final r = ArenaRound.fromJson({
      'roundKey': 'k',
      'simulated': true,
      'pairKind': 'simulated',
      'opponents': <Object>[],
      'disabled': true,
    });
    expect(r.disabled, isTrue);
    expect(r.opponents, isEmpty);
    expect(r.opponent, isNull);
  });

  test('an empty or malformed payload does not invent an opponent', () {
    for (final json in <Map<String, dynamic>>[
      const {},
      const {'roundKey': 'k'},
      const {'opponents': 'not a list'},
      const {'opponents': [1, 2, 3]},
    ]) {
      final r = ArenaRound.fromJson(json);
      expect(r.opponent, isNull, reason: 'payload: $json');
      expect(r.isReal, isFalse, reason: 'payload: $json');
    }
  });
}
