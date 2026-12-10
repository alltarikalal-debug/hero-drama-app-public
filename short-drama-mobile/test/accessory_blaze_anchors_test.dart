import 'dart:io';

import 'package:drama_now/services/accessory_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Blaze's accessory kit is his own, and it has to stay his own.
///
/// The trap this guards: `accessories.json` had no `blaze` key at all. Its
/// `anchors` block was `_default` plus five empty per-character maps, so
/// `anchor('blaze', ...)` fell through to `_default` for every item, and
/// `_artFolder` sent the art to `huoling/`. Both faults together are what put
/// the crown above his head as a disconnected bar. A test that only checked
/// the art existed would have passed the whole time.
///
/// Numbers are Muse's revision 1 on muse/art-blaze-pilot (a96f0ccb).
const _muse = <String, List<double>>{
  'crown': [0.518, 0.113, 0.034],
  'earrings': [0.520, 0.218, 0.078],
  'hairpin': [0.522, 0.090, 0.124],
  'necklace': [0.521, 0.322, 0.215],
  'weapon': [0.277, 0.646, 0.404],
  'cape': [0.500, 0.518, 0.669],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({
        'acc_owned': ['blaze:crown', 'blaze:hairpin'],
      }));

  test('every blaze item resolves to blaze anchors, not to _default', () async {
    final acc = AccessoryService();
    await acc.ready;
    for (final e in _muse.entries) {
      final a = acc.anchor('blaze', e.key);
      final want = e.value;
      expect(a.x, closeTo(want[0], 1e-9), reason: '${e.key} x');
      expect(a.y, closeTo(want[1], 1e-9), reason: '${e.key} y');
      expect(a.h, closeTo(want[2], 1e-9), reason: '${e.key} h');
      // And prove the fallback is not what produced those numbers: _default
      // differs from blaze on all six, so a missing blaze block cannot pass
      // this test by coincidence.
      final d = acc.anchor('__no_such_character__', e.key);
      expect([d.x, d.y, d.h], isNot([a.x, a.y, a.h]),
          reason: '${e.key} resolved to _default, which is the bug');
    }
  });

  test('blaze art is read from the blaze folder, and it is really there',
      () async {
    final acc = AccessoryService();
    await acc.ready;
    for (final id in _muse.keys) {
      final icon = acc.iconFor('blaze', id);
      expect(icon, 'assets/accessories/blaze/$id.webp');
      expect(File(icon).existsSync(), isTrue, reason: '$icon is missing');
      final worn = acc.assetFor('blaze', id);
      expect(worn, startsWith('assets/accessories/blaze/'));
      expect(File(worn).existsSync(), isTrue, reason: '$worn is missing');
    }
    // Full-canvas items are worn from the _full art, aligned to the body; the
    // icon stays the tight cut.
    expect(acc.assetFor('blaze', 'crown'),
        'assets/accessories/blaze/crown_full.webp');
    expect(acc.iconFor('blaze', 'crown'), 'assets/accessories/blaze/crown.webp');
    expect(acc.assetFor('blaze', 'hairpin'),
        'assets/accessories/blaze/hairpin.webp');
  });

  test('crown and hairpin share the one head slot, so both cannot be worn',
      () async {
    final acc = AccessoryService();
    await acc.ready;
    final byId = {for (final it in acc.catalog) it.id: it};
    expect(byId['crown']!.slot, 'head');
    expect(byId['hairpin']!.slot, 'head');

    await acc.equipOwned('blaze', byId['hairpin']!);
    expect(acc.equippedItems('blaze').map((i) => i.id), contains('hairpin'));
    await acc.equipOwned('blaze', byId['crown']!);
    final worn = acc.equippedItems('blaze').map((i) => i.id).toList();
    expect(worn, contains('crown'));
    expect(worn, isNot(contains('hairpin')),
        reason: 'two head items are worn at once');
    expect(worn.where((id) => id == 'crown' || id == 'hairpin').length, 1,
        reason: 'the head slot holds exactly one item');
  });
}
