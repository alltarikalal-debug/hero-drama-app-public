import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:drama_now/services/arena/arena_synth.dart';

void main() {
  test('every sound renders a valid WAV, audible, no NaN', () {
    for (final id in ArenaSynth.allIds) {
      final w = ArenaSynth.render(id);
      final b = ByteData.sublistView(w);
      expect(String.fromCharCodes(w.sublist(0, 4)), 'RIFF', reason: id);
      expect(String.fromCharCodes(w.sublist(8, 12)), 'WAVE', reason: id);
      expect(b.getUint32(24, Endian.little), kArenaRate, reason: id);
      expect(b.getUint32(40, Endian.little), w.length - 44, reason: id);
      final s = ArenaSynth.samples(id);
      expect(s.any((v) => v.isNaN || v.isInfinite), isFalse, reason: id);
      expect(s.map((v) => v.abs()).reduce((a, b) => a > b ? a : b),
          inInclusiveRange(0.3, 1.0), reason: id);
    }
  });

  test('rendering is deterministic', () {
    expect(ArenaSynth.render('fire_attack'), ArenaSynth.render('fire_attack'));
  });

  test('element mapping covers both id sets', () {
    expect(ArenaSynth.elementOf('blaze'), 'fire');
    expect(ArenaSynth.elementOf('huoling'), 'fire');
    expect(ArenaSynth.elementOf('frost'), 'ice');
    expect(ArenaSynth.elementOf('thunder'), 'thunder');
    expect(ArenaSynth.elementOf('viper'), 'poison');
    expect(ArenaSynth.elementOf('luna'), 'moon');
    expect(ArenaSynth.elementOf(null), 'moon');
  });

  test('ambient loops are 10 s and end/start without a jump', () {
    for (final id in ArenaSynth.ambientIds) {
      final s = ArenaSynth.samples(id);
      expect(s.length, kArenaRate * 10, reason: id);
      expect((s.last - s.first).abs(), lessThan(0.9), reason: id);
    }
  });
}
