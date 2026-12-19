import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:drama_now/services/scrapbook_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('frames and sticker placements round-trip', () async {
    final store = ScrapbookStore();
    const state = ScrapbookState(
      frames: ['char:joyful', 'poster:p0003.jpg', null],
      stickers: [
        StickerPlacement(sticker: 3, x: 0.21, y: 0.42),
        StickerPlacement(sticker: 11, x: 0.8, y: 0.9, scale: 1.4),
      ],
    );
    await store.save(state);
    final back = await store.load();
    expect(back.frames, state.frames);
    expect(back.stickers.length, 2);
    expect(back.stickers.first.sticker, 3);
    expect(back.stickers.first.x, closeTo(0.21, 1e-9));
    expect(back.stickers.last.scale, closeTo(1.4, 1e-9));
  });

  test('a fresh install has an empty page', () async {
    final back = await ScrapbookStore().load();
    expect(back.frames, [null, null, null]);
    expect(back.stickers, isEmpty);
  });

  test('broken storage falls back to an empty page', () async {
    SharedPreferences.setMockInitialValues({ScrapbookStore.key: 'not json'});
    final back = await ScrapbookStore().load();
    expect(back.stickers, isEmpty);
  });

  test('a sticker index outside the sheet is clamped', () {
    final p = StickerPlacement.fromJson({'s': 99, 'x': 2.0, 'y': -1.0});
    expect(p, isNotNull);
    expect(p!.sticker, ScrapbookStore.stickerCount - 1);
    expect(p.x, 1.0);
    expect(p.y, 0.0);
  });

  test('sticker assets point at the sliced sheet', () {
    expect(ScrapbookStore.stickerAsset(0), 'assets/art/sticker_0.webp');
    expect(ScrapbookStore.stickerAsset(11), 'assets/art/sticker_11.webp');
    expect(ScrapbookStore.stickerAsset(40), 'assets/art/sticker_11.webp');
  });
}
