// The Phoenix Crown comes off the shelf, not out of the build.
//
// 2026-12-08: the blaze crown's placement measured as a 60x17 dark sliver
// across the brow rather than a crown on the head - the shop complaint that
// opened the art round ("the shop's figures do not look like the characters")
// with a new shape. The redraw is ordered, so the item waits: the catalogue
// entry, the art and the anchors all stay, and only the sale goes.
//
// Said plainly: this file does not compile at the head before the change,
// because `shopCatalog` and `withheldFromSale` did not exist. The failure it
// produces there is a compile error, not a red assertion, and I am not
// claiming it as a red-then-green run.
import 'package:drama_now/services/accessory_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('the crown stays in the catalogue and off the shop list', () async {
    final acc = AccessoryService();
    await acc.ready;
    final ids = acc.catalog.map((e) => e.id).toList();
    expect(ids, contains('crown'),
        reason: 'the item, its art and its anchors stay in the build');
    expect(acc.shopCatalog.map((e) => e.id), isNot(contains('crown')),
        reason: 'a build cannot sell a crown that draws as a smudge on the brow');
    expect(acc.shopCatalog.length, ids.length - 1,
        reason: 'exactly one item is withheld, not a class of them');
    expect(acc.shopCatalog.map((e) => e.id).toSet(),
        {'hairpin', 'earrings', 'necklace', 'weapon', 'cape'},
        reason: 'the four accepted items and the hairpin stay on sale');
    final crown = acc.catalog.firstWhere((e) => e.id == 'crown');
    expect(await acc.buyAndEquip('blaze', crown), isFalse,
        reason: 'an offer card that still names the crown must not charge for '
            'it either');
    expect(acc.isEquipped('blaze', 'crown'), isFalse,
        reason: 'a refused purchase must not leave it equipped');
  });
}
