import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api/mock_api.dart';
import 'drama/drama_service.dart';
import 'level_service.dart';

class AccessoryItem {
  const AccessoryItem(
      {required this.id,
      required this.slot,
      required this.name,
      required this.coins,
      required this.z});
  final String id, slot, name;
  final int coins, z;

  /// Cape and other back items sit behind the body.
  bool get behind => slot == 'back' || slot == 'hand';
}

class AccessoryAnchor {
  const AccessoryAnchor(this.x, this.y, this.h);
  final double x, y, h;
}

/// Accessory ownership, equipping and per-character anchors. Data comes from
/// assets/config/accessories.json. Purchases spend the app's ONE coin balance
/// (see DramaService.purchaseAccessory); there is no separate wallet.
class AccessoryService extends ChangeNotifier {
  AccessoryService() {
    ready = _load();
    MockApi.balanceFeed.addListener(notifyListeners);
  }

  @override
  void dispose() {
    MockApi.balanceFeed.removeListener(notifyListeners);
    super.dispose();
  }

  late final Future<void> ready;
  List<AccessoryItem> catalog = const [];
  Map<String, dynamic> _anchors = {};
  final Set<String> _owned = {}; // "<charId>:<itemId>"
  final Map<String, Map<String, String>> _equipped = {}; // char -> slot -> item
  /// The real balance (same number as the header pill).
  int get coins => MockApi.balanceFeed.value ?? 0;

  Future<void> _load() async {
    try {
      final raw = await rootBundle.loadString('assets/config/accessories.json');
      final j = jsonDecode(raw) as Map<String, dynamic>;
      catalog = [
        for (final e in (j['catalog'] as List))
          AccessoryItem(
              id: e['id'],
              slot: e['slot'],
              name: e['name'],
              coins: (e['coins'] as num).toInt(),
              z: (e['z'] as num).toInt())
      ];
      _anchors = (j['anchors'] as Map).cast<String, dynamic>();
    } catch (_) {}
    try {
      final p = await SharedPreferences.getInstance();
      _owned.addAll(p.getStringList('acc_owned') ?? const []);
      final eq = p.getString('acc_equipped');
      if (eq != null) {
        final m = jsonDecode(eq) as Map<String, dynamic>;
        m.forEach((c, v) =>
            _equipped[c] = (v as Map).map((k, x) => MapEntry('$k', '$x')));
      }
    } catch (_) {}
    notifyListeners();
  }

  Future<void> _save() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList('acc_owned', _owned.toList());
      await p.setString('acc_equipped', jsonEncode(_equipped));
    } catch (_) {}
  }

  bool owns(String charId, String itemId) => _owned.contains('$charId:$itemId');

  /// Items currently equipped on a character, back layers first.
  List<AccessoryItem> equippedItems(String charId) {
    final m = _equipped[charId] ?? const {};
    final out = [
      for (final it in catalog)
        if (m[it.slot] == it.id) it
    ]..sort((a, b) => a.z.compareTo(b.z));
    return out;
  }

  bool isEquipped(String charId, String itemId) =>
      (_equipped[charId] ?? const {}).containsValue(itemId);

  AccessoryAnchor anchor(String charId, String itemId) {
    Map? m = (_anchors[charId] as Map?)?[itemId] as Map?;
    m ??= (_anchors['_default'] as Map?)?[itemId] as Map?;
    if (m == null) return const AccessoryAnchor(0.5, 0.2, 0.1);
    return AccessoryAnchor((m['x'] as num).toDouble(), (m['y'] as num).toDouble(),
        (m['h'] as num).toDouble());
  }

  /// Items that ship as full-canvas (1024x1536) art aligned to the state art.
  static const fullCanvas = {'cape', 'crown', 'earrings', 'necklace', 'weapon'};
  bool isFull(String itemId) => fullCanvas.contains(itemId);

  /// The art folders are named after the old cast ids (huoling, shenyue, ...),
  /// the app now carries pack ids (blaze, luna, ...). Asking for
  /// assets/accessories/thunder/... hit nothing and every shop card rendered
  /// empty. The inverse of CharacterService.legacyToPack.
  static const Map<String, String> _artFolder = {
    'blaze': 'huoling',
    'luna': 'shenyue',
    'viper': 'fengyu',
    'frost': 'xuelian',
    'thunder': 'jinlei',
  };

  /// Tight icon for shop and grid tiles. The `_full` art is a 1024x1536
  /// overlay aligned to the body and renders as a speck in a tile.
  String iconFor(String charId, String itemId) =>
      'assets/accessories/${_artFolder[charId] ?? charId}/$itemId.webp';

  String assetFor(String charId, String itemId) {
    final folder = _artFolder[charId] ?? charId;
    return isFull(itemId)
        ? 'assets/accessories/$folder/${itemId}_full.webp'
        : 'assets/accessories/$folder/$itemId.webp';
  }

  /// Purchase: debits the real balance, equips immediately, and tells the
  /// level service (support score).
  Future<bool> buyAndEquip(String charId, AccessoryItem it,
      {int? price}) async {
    if (!owns(charId, it.id)) {
      final res =
          await DramaService.instance
              .purchaseAccessory(it.id, price ?? it.coins);
      // The result map this flow has always consumed: the server's own map
      // on success; on failure a map rebuilt from the typed ApiError,
      // carrying the same code/message the service used to embed.
      final Map<String, dynamic> r = res.fold(
        onSuccess: (m) => m,
        onFailure: (e) => {
          'success': false,
          if (e.code != null) 'code': e.code,
          'message': e.message,
        },
      );
      if (r['success'] != true) return false;
      final bal = (r['balance'] as num?)?.toInt();
      if (bal != null) MockApi.balanceFeed.value = bal;
      _owned.add('$charId:${it.id}');
      try {
        await LevelService().recordAccessorySupport(price ?? it.coins);
      } catch (_) {}
    }
    _equipped.putIfAbsent(charId, () => {})[it.slot] = it.id;
    notifyListeners();
    await _save();
    return true;
  }

  Future<void> unequip(String charId, String slot) async {
    _equipped[charId]?.remove(slot);
    notifyListeners();
    await _save();
  }

  Future<void> equipOwned(String charId, AccessoryItem it) async {
    if (!owns(charId, it.id)) return;
    _equipped.putIfAbsent(charId, () => {})[it.slot] = it.id;
    notifyListeners();
    await _save();
  }
}
