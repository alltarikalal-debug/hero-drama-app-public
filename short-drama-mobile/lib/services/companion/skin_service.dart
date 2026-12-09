import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../drama/drama_service.dart';
import 'skin_catalog.dart';

/// Item 13: owning and wearing skins.
///
/// Ownership and what is worn are stored locally, like the accessory wardrobe:
/// the skins are a companion feature on this device, not a market. A coin skin
/// is bought through the same coin sink the outfits use, at the skin's own
/// price, and only when the balance covers it; a mission skin is granted when
/// that mission is finished and is never sold.
class SkinService extends ChangeNotifier {
  SkinService._();

  static final SkinService instance = SkinService._();

  static const String kOwned = 'skin_owned';
  static const String kEquipped = 'skin_equipped';

  final Set<String> _owned = <String>{};
  final Map<String, String> _equipped = <String, String>{};
  final Set<String> _finishedMissions = <String>{};

  Set<String> get owned => Set.unmodifiable(_owned);
  Set<String> get finishedMissions => Set.unmodifiable(_finishedMissions);
  String? equippedId(String slot) => _equipped[slot];

  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      _owned
        ..clear()
        ..addAll(p.getStringList(kOwned) ?? const []);
      _equipped.clear();
      for (final slot in SkinCatalog.slots) {
        final id = p.getString('$kEquipped:$slot');
        if (id != null) _equipped[slot] = id;
      }
    } catch (_) {}
    notifyListeners();
  }

  /// What the viewer wears in [slot], never null for a slot that has a free
  /// skin.
  SkinItem? equippedIn(String slot) => SkinCatalog.equippedIn(
        slot,
        equippedId: _equipped[slot],
        owned: _owned,
        finishedMissions: _finishedMissions,
      );

  bool isUnlocked(SkinItem item) => SkinCatalog.isUnlocked(
        item,
        owned: _owned,
        finishedMissions: _finishedMissions,
      );

  bool canBuy(SkinItem item, int balance) =>
      SkinCatalog.canBuy(item, owned: _owned, balance: balance);

  /// Records a finished mission. Mission skins open from here; nothing is
  /// granted for a mission that is not a skin's own slug.
  Future<void> recordMission(String slug) async {
    if (!_finishedMissions.add(slug)) return;
    notifyListeners();
  }

  /// Buys a coin skin at its own price. Returns false when it is not for sale,
  /// already owned, or the balance does not cover it - and in the last case
  /// nothing is charged, because the check happens before the purchase call.
  Future<bool> buy(SkinItem item, int balance) async {
    if (!canBuy(item, balance)) return false;
    final res = await DramaService.instance.purchaseAccessory(item.id, item.coinPrice);
    final map = res.valueOrNull;
    if (map == null || map['success'] != true) return false;
    _owned.add(item.id);
    await _persist();
    notifyListeners();
    return true;
  }

  /// Wears an owned or free skin in its slot. A skin that is not open is
  /// refused rather than silently worn.
  Future<bool> equip(SkinItem item) async {
    if (!isUnlocked(item)) return false;
    _equipped[item.slot] = item.id;
    await _persist();
    notifyListeners();
    return true;
  }

  Future<void> _persist() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList(kOwned, _owned.toList());
      for (final slot in SkinCatalog.slots) {
        final id = _equipped[slot];
        if (id == null) {
          await p.remove('$kEquipped:$slot');
        } else {
          await p.setString('$kEquipped:$slot', id);
        }
      }
    } catch (_) {}
  }

  @visibleForTesting
  void resetForTest() {
    _owned.clear();
    _equipped.clear();
    _finishedMissions.clear();
  }
}
