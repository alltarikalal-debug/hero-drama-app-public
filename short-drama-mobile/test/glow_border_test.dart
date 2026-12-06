import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drama_now/widgets/glow_border.dart';

void main() {
  test('every world has explicit glow colours', () {
    for (final id in ['huoling', 'shenyue', 'fengyu', 'xuelian', 'jinlei', 'classic']) {
      expect(WorldGlow.byId.containsKey(id), isTrue, reason: id);
    }
    expect(WorldGlow.of('unknown'), WorldGlow.byId['classic']);
  });
  testWidgets('glow paints and animates without error', (t) async {
    await t.pumpWidget(MaterialApp(
        home: Center(
            child: SizedBox(
                width: 100,
                height: 120,
                child: GlowBorder(glow: WorldGlow.of('huoling'), child: const SizedBox.expand())))));
    await t.pump();
    await t.pump(const Duration(milliseconds: 900));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 3));
  });
}
