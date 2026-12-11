import 'package:drama_now/widgets/back_control.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the back control is a 48 dp target with a 24 dp arrow',
      (t) async {
    var taps = 0;
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(MaterialApp(
      navigatorKey: nav,
      home: const Scaffold(body: SizedBox.expand()),
    ));
    nav.currentState!.push(MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        body: Center(child: BackControl(onPressed: () => taps++)),
      ),
    ));
    await t.pumpAndSettle();

    final rect = t.getRect(find.byKey(const Key('back_control')));
    expect(rect.width, greaterThanOrEqualTo(48),
        reason: 'the painted slot is narrower than the 48 dp target');
    expect(rect.height, greaterThanOrEqualTo(48),
        reason: 'the painted slot is shorter than the 48 dp target');

    // The hit area, not the painted one: a tap 2 dp inside the slot's corner
    // only lands if the whole 48 dp square is tappable. A 40 dp control
    // wrapped in a 48 dp box passes the two expects above and fails this.
    await t.tapAt(rect.topLeft + const Offset(2, 2));
    expect(taps, 1,
        reason: 'a tap 2 dp inside the corner of the target did not reach the '
            'control, so the tap area is smaller than the box that holds it');
    await t.tapAt(rect.bottomRight - const Offset(2, 2));
    expect(taps, 2, reason: 'the opposite corner of the target is not tappable');

    final icon = t.widget<Icon>(find.byIcon(Icons.arrow_back_rounded));
    expect(icon.size, 24,
        reason: 'the arrow changed size; the target was supposed to grow and '
            'the arrow was supposed to stay');
  });
}
