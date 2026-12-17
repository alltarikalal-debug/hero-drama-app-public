// The companion's toast is a character speaking, not the app reporting a fault.
//
// It used to be painted with the operator accent (AppTheme.accentBlue, which the
// dashboard can point at crimson - the colour the app uses for errors), so a
// friendly line on the player read as a failure banner. It is warm gold now.
// Nothing pinned the colour, so a later "tidy up the toasts" change could put it
// back without a red test.
//
// The second half asserts the error toast is still the error colour: without it,
// a toast system that painted everything gold would pass.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/core/app_export.dart';
import 'package:drama_now/widgets/top_toast.dart';

const Color _companionGold = Color(0xFFC9A24A);

Future<void> _show(WidgetTester t, void Function(BuildContext) show) async {
  late BuildContext ctx;
  await t.pumpWidget(MaterialApp(
    home: Scaffold(
      body: Builder(builder: (c) {
        ctx = c;
        return const SizedBox.expand();
      }),
    ),
  ));
  show(ctx);
  await t.pump(); // let the snack bar insert
  await t.pump(const Duration(milliseconds: 400)); // and finish its entrance
}

Color? _iconColour(WidgetTester t, IconData icon) {
  final f = find.byIcon(icon);
  expect(f, findsOneWidget, reason: 'the toast did not draw $icon');
  return t.widget<Icon>(f).color;
}

void main() {
  testWidgets('the companion toast is warm gold, not the operator accent',
      (t) async {
    await _show(t, (c) => showCompanionToast(c, 'Wait, something feels off here.'));

    expect(find.byKey(const Key('app_toast')), findsOneWidget);
    final colour = _iconColour(t, Icons.chat_bubble_outline_rounded);
    expect(colour, _companionGold,
        reason: 'the companion toast paints $colour, not warm gold');
    expect(colour, isNot(AppTheme.accentBlue),
        reason: 'the companion line is painted with the operator accent again');
    expect(colour, isNot(AppTheme.error),
        reason: 'a friendly line must not be painted as an error');
  });

  testWidgets('the error toast is still the error colour', (t) async {
    await _show(t, (c) => showAppToastError(c, 'Could not open the link.'));

    expect(find.byKey(const Key('app_toast')), findsOneWidget);
    final colour = _iconColour(t, Icons.error_rounded);
    expect(colour, AppTheme.error,
        reason: 'the error toast no longer uses the error colour, so the '
            'companion test above proves nothing');
    expect(colour, isNot(_companionGold));
  });
}
