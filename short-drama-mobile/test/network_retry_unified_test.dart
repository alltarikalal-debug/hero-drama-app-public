// Defect 126: the same no-network state offered two different retry controls.
// The series detail page showed the filled red pill; search passed compact: true
// and got a thin outlined button with red text and a smaller icon and label, so
// the same failure looked like two products.
//
// One shared control now. This asserts both variants render the same widget type
// under the same key, and that the outlined one is gone.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/widgets/network_state_view.dart';

void main() {
  Future<void> pump(WidgetTester t, {required bool compact}) async {
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: NetworkStateView(
          error: 'no network',
          compact: compact,
          onRetry: () {},
        ),
      ),
    ));
    await t.pump(const Duration(milliseconds: 50));
  }

  for (final compact in const [true, false]) {
    testWidgets('the retry control is the filled pill, compact=$compact',
        (t) async {
      await pump(t, compact: compact);
      final button = find.byKey(const Key('network_retry_button'));
      expect(button, findsOneWidget);
      // The key is on the button itself, so read it rather than look below it.
      expect(t.widget(button), isA<FilledButton>(),
          reason: 'compact=$compact must use the same filled pill as the '
              'series page, not an outlined button');
      // Same control means the same icon: the compact one had none.
      expect(
          find.descendant(
              of: button, matching: find.byIcon(Icons.refresh_rounded)),
          findsOneWidget);
    });
  }
}
