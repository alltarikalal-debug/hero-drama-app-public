import '../../core/zt.dart';

/// Item 13: companion skins, the mechanism and the slots.
///
/// A skin is a whole look for the companion in one slot. Two ways to open one,
/// and only two: earned coins, or a mission. Nothing here is art - a skin is an
/// id, a slot, a name in both languages and its unlock rule; Muse owns what it
/// looks like, so no placeholder image is invented here.
///
/// The rules are pure so they can be tested without a widget tree or a balance:
/// what the app asks is always "given what this viewer owns and what missions
/// they finished, is this skin open".
class SkinCatalog {
  SkinCatalog._();

  /// The slots a look is made of. One skin per slot can be worn at a time.
  static const List<String> slots = ['outfit', 'hair', 'aura'];

  static const List<SkinItem> items = [
    // Free start: every viewer has one look per slot, so the companion is
    // never naked and the shop is never the only way to have something.
    SkinItem(
        id: 'default-outfit',
        slot: 'outfit',
        zhName: '常服',
        enName: 'Everyday',
        coinPrice: 0),
    SkinItem(
        id: 'default-hair',
        slot: 'hair',
        zhName: '原发',
        enName: 'Original hair',
        coinPrice: 0),
    SkinItem(
        id: 'default-aura',
        slot: 'aura',
        zhName: '无光',
        enName: 'No aura',
        coinPrice: 0),
    // Coins.
    SkinItem(
        id: 'moon-outfit',
        slot: 'outfit',
        zhName: '月华衣',
        enName: 'Moonlight robe',
        coinPrice: 600),
    SkinItem(
        id: 'jade-hair',
        slot: 'hair',
        zhName: '青玉发',
        enName: 'Jade hair',
        coinPrice: 450),
    SkinItem(
        id: 'ember-aura',
        slot: 'aura',
        zhName: '余烬光',
        enName: 'Ember aura',
        coinPrice: 900),
    // Missions.
    SkinItem(
        id: 'lantern-outfit',
        slot: 'outfit',
        zhName: '提灯衣',
        enName: 'Lantern robe',
        missionSlug: 'lantern_10'),
    SkinItem(
        id: 'arena-hair',
        slot: 'hair',
        zhName: '擂台发',
        enName: 'Arena hair',
        missionSlug: 'arena_win_3'),
    SkinItem(
        id: 'streak-aura',
        slot: 'aura',
        zhName: '连胜光',
        enName: 'Streak aura',
        missionSlug: 'streak_7'),
  ];

  static List<SkinItem> inSlot(String slot) =>
      [for (final s in items) if (s.slot == slot) s];

  static SkinItem? byId(String id) {
    for (final s in items) {
      if (s.id == id) return s;
    }
    return null;
  }

  /// A free skin is open to everyone; a coin skin needs to be bought; a mission
  /// skin needs that mission finished. Buying is the only way to own a coin
  /// skin, and a mission skin is never sold - so the two paths cannot overlap.
  static bool isUnlocked(
    SkinItem item, {
    required Set<String> owned,
    required Set<String> finishedMissions,
  }) {
    if (item.coinPrice == 0 && item.missionSlug == null) return true;
    if (owned.contains(item.id)) return true;
    final slug = item.missionSlug;
    if (slug != null) return finishedMissions.contains(slug);
    return false;
  }

  /// True when the skin can be bought with coins right now. Mission skins are
  /// never for sale, and a skin already owned is not sold twice.
  static bool canBuy(
    SkinItem item, {
    required Set<String> owned,
    required int balance,
  }) {
    if (item.coinPrice <= 0) return false;
    if (owned.contains(item.id)) return false;
    return balance >= item.coinPrice;
  }

  static String nameOf(SkinItem item) =>
      ZT.code == 'zh' ? item.zhName : item.enName;

  /// The skin worn in [slot] from what is owned and equipped, falling back to
  /// the free one in that slot so the companion always has something on.
  static SkinItem? equippedIn(
    String slot, {
    required String? equippedId,
    required Set<String> owned,
    required Set<String> finishedMissions,
  }) {
    final chosen = equippedId == null ? null : byId(equippedId);
    if (chosen != null &&
        chosen.slot == slot &&
        isUnlocked(chosen, owned: owned, finishedMissions: finishedMissions)) {
      return chosen;
    }
    for (final s in inSlot(slot)) {
      if (s.coinPrice == 0 && s.missionSlug == null) return s;
    }
    return null;
  }
}

/// One skin: an id, the slot it fills, its name in both languages, and how it
/// opens - a coin price, a mission, or neither (free).
class SkinItem {
  const SkinItem({
    required this.id,
    required this.slot,
    required this.zhName,
    required this.enName,
    this.coinPrice = 0,
    this.missionSlug,
  });

  final String id;
  final String slot;
  final String zhName;
  final String enName;
  final int coinPrice;
  final String? missionSlug;

  bool get isFree => coinPrice == 0 && missionSlug == null;
  bool get isMission => missionSlug != null;
}
