import 'package:flutter_test/flutter_test.dart';
import 'package:drama_now/services/media/audio_service.dart';

bool ok({bool m = false, bool p = false, bool b = false, bool s = false, double v = .35}) =>
    AudioService.musicAllowed(muted: m, inPlayer: p, background: b, splash: s, volume: v);

void main() {
  test('music plays only when nothing else owns the audio', () {
    expect(ok(), isTrue);
    expect(ok(s: true), isFalse, reason: 'intro video owns the speakers');
    expect(ok(p: true), isFalse, reason: 'nothing plays during video');
    expect(ok(b: true), isFalse);
    expect(ok(m: true), isFalse);
    expect(ok(v: 0), isFalse);
  });
  test('every world and classic has a bundled track', () {
    for (final id in ['classic', 'huoling', 'jinlei', 'shenyue', 'fengyu', 'xuelian']) {
      expect(AudioService.worldTrack[id], isNotNull);
    }
  });
}
