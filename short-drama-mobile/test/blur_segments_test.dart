import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drama_now/models/drama/playback_model.dart';
import 'package:drama_now/presentation/drama/widgets/blur_overlay.dart';

void main() {
  test('parses segments, drops invalid ones', () {
    final p = EpisodePlayback.fromJson({
      'videoUrl': 'x',
      'blurSegments': [
        {'from': 3, 'to': 6, 'x': 0.1, 'y': 0.3, 'w': 0.8, 'h': 0.2},
        {'from': 5, 'to': 4},
        'bad',
      ]
    });
    expect(p.blurSegments.length, 1);
    expect(p.blurSegments.first.activeAt(3), isTrue);
    expect(p.blurSegments.first.activeAt(6), isFalse);
  });

  testWidgets('blur shows only inside the segment time range', (t) async {
    final pos = ValueNotifier<Duration>(const Duration(seconds: 1));
    await t.pumpWidget(MaterialApp(
        home: SizedBox(
            width: 300,
            height: 600,
            child: BlurSegmentsOverlay(
              listenable: pos,
              positionOf: () => pos.value,
              segments: const [BlurSegment(from: 3, to: 6, h: 0.5)],
            ))));
    expect(find.byKey(const ValueKey('blur-region')), findsNothing);
    pos.value = const Duration(seconds: 4);
    await t.pump();
    expect(find.byKey(const ValueKey('blur-region')), findsOneWidget);
    pos.value = const Duration(seconds: 7);
    await t.pump();
    expect(find.byKey(const ValueKey('blur-region')), findsNothing);
  });
}
