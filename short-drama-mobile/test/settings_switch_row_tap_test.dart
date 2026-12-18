// Item 50: a settings switch row is a tap target, not just a switch.
//
// The row wraps its content in SettingsOpacityTap with onTap: () =>
// onChanged(!value), while the switch inside it carries onChanged too. Two
// handlers reachable by one tap is a row that can toggle twice and look dead,
// so this pins the invariant: one tap flips the value exactly once, and the
// label area outside the switch acts at all, which is what item 50 adds.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/presentation/app_settings/widgets/settings_opacity_tap.dart';

void main() {
  testWidgets('a tap on the switch and a tap on the label each flip the row once',
      (tester) async {
    var rowTaps = 0;
    var switchTaps = 0;

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 600,
            child: SettingsOpacityTap(
              focusDebugLabel: 'settings_switch_test',
              onTap: () => rowTaps++,
              child: Row(children: [
                const Text('Autoplay next episode'),
                Switch(value: false, onChanged: (_) => switchTaps++),
              ]),
            ),
          ),
        ),
      ),
    ));

    await tester.tap(find.byType(Switch));
    await tester.pump();
    expect(switchTaps, 1, reason: 'the switch handles its own tap');
    expect(rowTaps, 0,
        reason: 'the row must not also act on a switch tap, or one tap toggles twice');

    await tester.tap(find.text('Autoplay next episode'));
    await tester.pump();
    expect(rowTaps, 1, reason: 'the label area toggles the row');
    expect(switchTaps, 1, reason: 'the switch did not also fire');
  });
}
