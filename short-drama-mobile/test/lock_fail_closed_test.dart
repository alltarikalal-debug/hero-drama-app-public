import 'package:drama_now/models/drama/episode_model.dart';
import 'package:drama_now/models/drama/short_item.dart';
import 'package:drama_now/services/drama/drama_entitlement_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Register item 55: a locked episode must not open because the payload was
/// quiet about the lock.
///
/// `isUnlocked` used to default to true at parse, so an episode whose JSON
/// carried neither isUnlocked nor isFree was treated as unlocked, and the
/// player, the next-episode decision and the auto-advance guard all agreed
/// with it. The two cases below are the control in both directions: silence
/// with a price locks, silence with no price plays.
Map<String, dynamic> _episode({int coinCost = 0, Map<String, dynamic>? extra}) =>
    <String, dynamic>{
      'id': 'ep-1',
      'seriesId': 's-1',
      'episodeNumber': 7,
      'coinCost': coinCost,
      ...?extra,
    };

void main() {
  group('EpisodeModel parse fails closed', () {
    test('no isUnlocked and a coin cost is locked', () {
      final e = EpisodeModel.fromJson(_episode(coinCost: 20));
      expect(e.isUnlocked, isFalse,
          reason: 'silence about the lock must not unlock a priced episode');
      expect(e.isLocked, isTrue);
      expect(DramaEntitlementService.instance.accessFor(e, false),
          EpisodeAccess.coinLocked,
          reason: 'the entitlement service must agree with the flag');
    });

    test('no isUnlocked and no cost is playable', () {
      final e = EpisodeModel.fromJson(_episode());
      expect(e.isUnlocked, isFalse, reason: 'the flag itself stays false');
      expect(DramaEntitlementService.instance.accessFor(e, false),
          EpisodeAccess.playable,
          reason: 'a zero cost episode plays without an unlock');
    });

    test('an explicit isFree still unlocks', () {
      final e = EpisodeModel.fromJson(_episode(extra: {'isFree': true}));
      expect(e.isUnlocked, isTrue);
    });

    test('an explicit isUnlocked wins in both directions', () {
      expect(EpisodeModel.fromJson(_episode(coinCost: 20, extra: {'isUnlocked': true})).isUnlocked, isTrue);
      expect(EpisodeModel.fromJson(_episode(extra: {'isUnlocked': false})).isUnlocked, isFalse);
    });
  });

  group('ShortItem parse fails closed', () {
    test('no isUnlocked and a coin cost is locked', () {
      final s = ShortItem.fromJson({
        'episodeId': 'ep-1',
        'seriesId': 's-1',
        'seriesTitle': 'S',
        'episodeNumber': 7,
        'title': 'T',
        'coinCost': 20,
      });
      expect(s.isUnlocked, isFalse);
    });

    test('an explicit isFree still unlocks', () {
      final s = ShortItem.fromJson({
        'episodeId': 'ep-1',
        'seriesId': 's-1',
        'seriesTitle': 'S',
        'episodeNumber': 7,
        'title': 'T',
        'isFree': true,
      });
      expect(s.isUnlocked, isTrue);
    });
  });
}
