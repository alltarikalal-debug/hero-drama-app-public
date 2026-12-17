import 'package:drama_now/services/hero/share_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('share link format and parsing', () {
    expect(HeroShare.link('42'), 'https://www.herodramaapp.com/series/42');
    expect(HeroShare.link('42', episode: 3), 'https://www.herodramaapp.com/series/42?ep=3');
    expect(HeroShareLinks.seriesIdOf(Uri.parse('https://www.herodramaapp.com/series/42?ep=3')), '42');
    expect(HeroShareLinks.seriesIdOf(Uri.parse('com.shortdrama.watch://series/7')), '7');
    expect(HeroShareLinks.seriesIdOf(Uri.parse('com.shortdrama.watch://login-callback?x=1')), isNull);
  });
}
