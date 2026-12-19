import 'package:drama_now/services/accessory_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('accessory art resolves to the folder that actually holds it', () {
    final acc = AccessoryService();
    // The pack ids (thunder, blaze, ...) are not the art folder names
    // (jinlei, huoling, ...); asking for the pack id rendered an empty card.
    expect(acc.assetFor('thunder', 'hairpin'),
        'assets/accessories/jinlei/hairpin.webp');
    // Blaze has his own kit since muse/art-blaze-pilot revision 1, so his
    // folder is his own name now; huoling keeps the legacy cast's art.
    expect(acc.assetFor('blaze', 'cape_full'),
        'assets/accessories/blaze/cape_full.webp');
    expect(acc.assetFor('luna', 'crown_full'),
        'assets/accessories/shenyue/crown_full.webp');
  });
}
