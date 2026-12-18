// Item 13: skins, the mechanism. Coins or a mission, one look per slot, and
// always something free to wear.
import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/core/zt.dart';
import 'package:drama_now/services/companion/skin_catalog.dart';

void main() {
  test('every slot has a free skin, so the companion is never bare', () {
    for (final slot in SkinCatalog.slots) {
      final free = SkinCatalog.inSlot(slot).where((s) => s.isFree);
      expect(free, isNotEmpty, reason: 'slot $slot has no free skin');
    }
  });

  test('a skin is in exactly one known slot and has both names', () {
    for (final s in SkinCatalog.items) {
      expect(SkinCatalog.slots, contains(s.slot));
      expect(s.zhName.trim(), isNotEmpty);
      expect(s.enName.trim(), isNotEmpty);
    }
  });

  test('ids are unique', () {
    final ids = SkinCatalog.items.map((s) => s.id).toList();
    expect(ids.toSet().length, ids.length);
  });

  test('free skins are open, coin skins are not, mission skins need the mission',
      () {
    final free = SkinCatalog.items.firstWhere((s) => s.isFree);
    final coin = SkinCatalog.items.firstWhere(
        (s) => s.coinPrice > 0 && s.missionSlug == null);
    final mission = SkinCatalog.items.firstWhere((s) => s.isMission);

    expect(
        SkinCatalog.isUnlocked(free,
            owned: const {}, finishedMissions: const {}),
        isTrue);
    expect(
        SkinCatalog.isUnlocked(coin,
            owned: const {}, finishedMissions: const {}),
        isFalse);
    expect(
        SkinCatalog.isUnlocked(coin, owned: {coin.id}, finishedMissions: const {}),
        isTrue);
    expect(
        SkinCatalog.isUnlocked(mission,
            owned: const {}, finishedMissions: const {}),
        isFalse);
    expect(
        SkinCatalog.isUnlocked(mission,
            owned: const {}, finishedMissions: {mission.missionSlug!}),
        isTrue);
  });

  test('a mission skin is never sold, and nothing is sold twice', () {
    final mission = SkinCatalog.items.firstWhere((s) => s.isMission);
    final coin =
        SkinCatalog.items.firstWhere((s) => s.coinPrice > 0 && !s.isMission);

    expect(SkinCatalog.canBuy(mission, owned: const {}, balance: 100000),
        isFalse);
    expect(SkinCatalog.canBuy(coin, owned: const {}, balance: coin.coinPrice),
        isTrue);
    expect(
        SkinCatalog.canBuy(coin,
            owned: const {}, balance: coin.coinPrice - 1),
        isFalse);
    expect(SkinCatalog.canBuy(coin, owned: {coin.id}, balance: 100000), isFalse);
  });

  test('the worn skin falls back to the free one in its slot', () {
    final coin = SkinCatalog.items
        .firstWhere((s) => s.coinPrice > 0 && s.slot == 'outfit');
    // Owned but not equipped: the free outfit is what is worn.
    expect(
        SkinCatalog.equippedIn('outfit',
                equippedId: null, owned: {coin.id}, finishedMissions: const {})
            ?.isFree,
        isTrue);
    // Equipped and owned: that is what is worn.
    expect(
        SkinCatalog.equippedIn('outfit',
                equippedId: coin.id,
                owned: {coin.id},
                finishedMissions: const {})
            ?.id,
        coin.id);
    // Equipped but not owned: refused, falls back to the free one.
    expect(
        SkinCatalog.equippedIn('outfit',
                equippedId: coin.id, owned: const {}, finishedMissions: const {})
            ?.isFree,
        isTrue);
  });

  test('the name follows the screen language', () {
    final zhBefore = ZT.code;
    addTearDown(() => ZT.code = zhBefore);
    final s = SkinCatalog.items.first;

    ZT.code = 'en';
    expect(SkinCatalog.nameOf(s), s.enName);
    ZT.code = 'zh';
    expect(SkinCatalog.nameOf(s), s.zhName);
  });
}
