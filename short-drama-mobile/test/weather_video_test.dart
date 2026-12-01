import 'package:flutter_test/flutter_test.dart';
import 'package:drama_now/services/weather_service.dart';
import 'package:drama_now/widgets/weather_video_backdrop.dart';

void main() {
  test('clip mapping', () {
    expect(weatherClipFor('huoling', WxKind.clouds), 'assets/art/wxvideo_w1_clouds.mp4');
    expect(weatherClipFor('jinlei', WxKind.storm), 'assets/art/wxvideo_w5_storm.mp4');
    expect(weatherClipFor('xuelian', WxKind.rain), 'assets/art/wxvideo_w4_storm.mp4');
    expect(weatherClipFor('xuelian', WxKind.snow), isNull);
    expect(weatherClipFor('classic', WxKind.storm), isNull);
    expect(weatherClipFor('fengyu', null), isNull);
  });
}
