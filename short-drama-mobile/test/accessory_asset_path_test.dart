import 'package:drama_now/services/accessory_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('accessory art resolves to the folder that actually holds it', () {
    final acc = AccessoryService();
    // The pack ids (thunder, blaze, ...) are not the art folder names
    // (jinlei, huoling, ...); asking for the pack id rendered an empty card.
    expect(acc.assetFor('thunder', 'hairpin'),
        'assets/accessories/jinlei/hairpin.webp');
    expect(acc.assetFor('blaze', 'cape_full'),
        'assets/accessories/huoling/cape_full.webp');
    expect(acc.assetFor('luna', 'crown_full'),
        'assets/accessories/shenyue/crown_full.webp');
  });
}
