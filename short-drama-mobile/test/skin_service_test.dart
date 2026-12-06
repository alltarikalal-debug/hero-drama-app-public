// Item 13: owning and wearing skins, and the two ways to open one.
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:drama_now/services/companion/skin_catalog.dart';
import 'package:drama_now/services/companion/skin_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final service = SkinService.instance;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    service.resetForTest();
  });

  test('a finished mission opens its skin and nothing else', () async {
    final mission = SkinCatalog.items.firstWhere((s) => s.isMission);
    expect(service.isUnlocked(mission), isFalse);

    await service.recordMission(mission.missionSlug!);

    expect(service.isUnlocked(mission), isTrue);
    final other = SkinCatalog.items.firstWhere(
        (s) => s.isMission && s.missionSlug != mission.missionSlug);
    expect(service.isUnlocked(other), isFalse);
  });

  test('a skin that is not open cannot be worn', () async {
    final coin =
        SkinCatalog.items.firstWhere((s) => s.coinPrice > 0 && !s.isMission);
    expect(await service.equip(coin), isFalse);
    expect(service.equippedId(coin.slot), isNull);
    // The free skin in that slot is what is worn instead.
    expect(service.equippedIn(coin.slot)?.isFree, isTrue);
  });

  test('an open skin is worn and survives a reload', () async {
    final free = SkinCatalog.items.firstWhere((s) => s.isFree);
    expect(await service.equip(free), isTrue);
    expect(service.equippedId(free.slot), free.id);

    service.resetForTest();
    await service.load();

    expect(service.equippedId(free.slot), free.id);
  });

  test('a purchase the balance cannot cover charges nothing', () async {
    final coin =
        SkinCatalog.items.firstWhere((s) => s.coinPrice > 0 && !s.isMission);
    final ok = await service.buy(coin, coin.coinPrice - 1);

    expect(ok, isFalse);
    expect(service.owned, isEmpty,
        reason: 'a refused purchase must not hand out the skin');
    expect(service.isUnlocked(coin), isFalse);
  });

  test('a mission skin is never for sale', () async {
    final mission = SkinCatalog.items.firstWhere((s) => s.isMission);
    expect(await service.buy(mission, 100000), isFalse);
    expect(service.owned, isEmpty);
  });
}
