import 'package:drama_now/presentation/drama/widgets/player/player_scrims.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// White chrome text over a bright frame is unreadable, which is how the
/// player's title lost its ellipsis at 200%: it was drawn over a white window in
/// the video. The scrim is the fix, and it has to do two things at once - darken
/// the ends of the frame and let every tap through to the controls under it.
void main() {
  Future<void> mount(WidgetTester t) async {
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 320,
          height: 640,
          child: Stack(children: [
            Positioned.fill(
              child: ColoredBox(color: const Color(0xFFFFFFFF)),
            ),
            Positioned.fill(child: PlayerScrims()),
            Align(
              alignment: Alignment.topCenter,
              child: TextButton(
                key: const Key('under_top'),
                onPressed: () {},
                child: const Text('top control'),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: TextButton(
                key: const Key('under_bottom'),
                onPressed: () {},
                child: const Text('bottom control'),
              ),
            ),
          ]),
        ),
      ),
    ));
    await t.pump();
  }

  testWidgets('both ends of the frame are darkened', (t) async {
    await mount(t);
    for (final key in ['player_scrim_top', 'player_scrim_bottom']) {
      final box = t.widget<DecoratedBox>(find.byKey(Key(key)));
      final d = box.decoration as BoxDecoration;
      expect(d.gradient, isA<LinearGradient>(), reason: '$key is not a scrim');
      final g = d.gradient as LinearGradient;
      expect(g.colors.first.a, greaterThan(0.6),
          reason: '$key is too faint to help white text');
      expect(g.colors.last.a, 0.0,
          reason: '$key has to fade out, or it is a bar');
    }
  });

  testWidgets('the scrims never take a tap from the controls', (t) async {
    await mount(t);
    // Both buttons sit inside the scrimmed bands: the top one inside the top
    // 132 px, the bottom one inside the last 200 px.
    await t.tap(find.byKey(const Key('under_top')));
    await t.tap(find.byKey(const Key('under_bottom')));
    expect(t.takeException(), isNull);
    final top = t.getCenter(find.byKey(const Key('under_top')));
    final bottom = t.getCenter(find.byKey(const Key('under_bottom')));
    expect(top.dy, lessThan(PlayerScrims.topHeight),
        reason: 'the top control is not under the top scrim, so this proves '
            'nothing');
    expect(bottom.dy, greaterThan(640 - PlayerScrims.bottomHeight),
        reason: 'the bottom control is not under the bottom scrim, so this '
            'proves nothing');
  });
}
