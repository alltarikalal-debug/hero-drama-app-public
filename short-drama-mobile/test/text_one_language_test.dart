import 'package:drama_now/core/zt.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => ZT.code = 'en');

  test('the English synopsis keeps only its English half', () {
    ZT.code = 'en';
    expect(
        ztOneLanguage(
            'Modern family / 现代家庭. Trial set: 3 bundled episode(s) play offline.'),
        'Modern family. Trial set: 3 bundled episode(s) play offline.');
  });

  test('a stray Chinese segment is dropped', () {
    ZT.code = 'en';
    expect(ztOneLanguage('Horror, mystery 恐怖悬疑. Trial set: 1 episode.'),
        'Horror, mystery. Trial set: 1 episode.');
  });

  test('English-only text is untouched, and zh keeps the whole line', () {
    ZT.code = 'en';
    const plain = 'Horror, mystery. Trial set: 1 bundled episode.';
    expect(ztOneLanguage(plain), plain);
    ZT.code = 'zh';
    expect(ztOneLanguage('Modern family / 现代家庭.'), 'Modern family / 现代家庭.');
  });
}
