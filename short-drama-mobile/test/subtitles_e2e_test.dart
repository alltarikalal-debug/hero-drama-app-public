import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:drama_now/presentation/drama/widgets/player/caption_overlay.dart';

void main() {
  // /tmp/ar.vtt and /tmp/en.vtt are downloaded from the real backend after an
  // admin upload of an .srt (Arabic) and a .vtt (English); skipped when absent.
  for (final lang in ['ar', 'en']) {
    final f = File('test/fixtures/server_$lang.vtt');
    test('app parses the backend-served $lang subtitle track', () {
      final cues = parseWebVtt(f.readAsStringSync());
      expect(cues.length, 2);
      expect(activeCaptionText(cues, const Duration(seconds: 2)), isNotEmpty);
      expect(activeCaptionText(cues, const Duration(seconds: 10)), isNull);
    });
  }
}
