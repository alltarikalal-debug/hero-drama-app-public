import 'package:drama_now/widgets/compact_switch.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the settings switch paints at 46x28 and taps at 48x48',
      (t) async {
    var toggles = 0;
    var value = false;
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: StatefulBuilder(
            builder: (context, setState) => CompactSwitch(
              value: value,
              onChanged: (v) {
                toggles++;
                setState(() => value = v);
              },
            ),
          ),
        ),
      ),
    ));

    final painted = t.getRect(find.byType(Switch));
    final target = t.getRect(find.byType(CompactSwitch));
    expect(target.width, greaterThanOrEqualTo(48));
    expect(target.height, greaterThanOrEqualTo(48));
    // The paint stays inside the target on both axes: the target grew, the
    // switch did not. A switch that scaled up to fill the square fails here.
    expect(painted.width, lessThan(target.width - 2),
        reason: 'the painted switch grew to fill the target');
    expect(painted.height, lessThan(target.height - 2),
        reason: 'the painted switch grew to fill the target');

    // The hit area, not the paint: 2 dp inside each corner of the 48 square.
    // The painted switch does not reach these points, so a switch that owns
    // its own gesture and nothing else fails here.
    await t.tapAt(target.topLeft + const Offset(2, 2));
    expect(toggles, 1,
        reason: 'a tap in the corner of the target did not toggle the switch');
    await t.tapAt(target.bottomRight - const Offset(2, 2));
    expect(toggles, 2,
        reason: 'the opposite corner of the target does not toggle the switch');

    // One handler: a tap on the painted switch must not toggle twice.
    await t.tapAt(painted.center);
    expect(toggles, 3,
        reason: 'a tap on the switch itself toggled ${toggles - 2} times, so '
            'the painted switch and the target both handled it');
  });
}
