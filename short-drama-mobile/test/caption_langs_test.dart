import 'package:flutter_test/flutter_test.dart';
import 'package:drama_now/presentation/drama/widgets/player/caption_sheet.dart';

void main() {
  test('a track in a language the app does not support is never offered', () {
    expect(supportedCaptionLangs(const ['ar', 'en']), const ['en']);
  });

  test('a Chinese track is offered, because the app ships Chinese', () {
    expect(supportedCaptionLangs(const ['en', 'zh']), const ['en', 'zh']);
  });

  test('original is kept even though it is not a locale', () {
    expect(supportedCaptionLangs(const ['orig', 'ar', 'en']),
        const ['orig', 'en']);
  });

  test('the order the backend sent is preserved', () {
    expect(supportedCaptionLangs(const ['zh', 'orig', 'en']),
        const ['zh', 'orig', 'en']);
  });
}
