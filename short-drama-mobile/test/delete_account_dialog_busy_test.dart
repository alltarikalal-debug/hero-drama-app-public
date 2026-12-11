// D29: while the delete is in flight the dialog has to say so, and it must not
// be able to send the request twice.
//
// The state under test is the one the user sees between tapping Delete account
// and the backend answering. Three things have to hold at once there:
//   1. the confirm button shows the spinner and cannot be pressed again, so a
//      second tap cannot start a second deletion;
//   2. Cancel is disabled, because the request is already in flight and there
//      is nothing left to cancel - but the failure path re-enables it (pinned
//      in delete_account_dialog_200_test.dart);
//   3. exactly one call reaches onConfirm.
//
// Before the fix the busy state could not be asserted at all: _canConfirm was
// false in a harness mount, _confirm never ran, and the spinner never appeared.
// The seam this needs is the dialog's own controller, reachable by typing into
// the field - the same route delete_account_dialog_200_test.dart takes - so
// this test does not use DeleteAccountDialog.confirmController at all. The
// injected controller exists for harnesses that mount the dialog without a text
// input connection; this file pins the plain path.
import 'dart:async';

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/account/delete_account_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _open(
  WidgetTester t, {
  required Future<void> Function(String?) onConfirm,
}) async {
  await t.pumpWidget(MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: const Scaffold(body: SizedBox()),
  ));
  final ctx = t.element(find.byType(Scaffold));
  DeleteAccountDialog.show(ctx, onConfirm: onConfirm);
  await t.pumpAndSettle();
}

void main() {
  testWidgets('a delete in flight shows the spinner, cannot be sent twice, '
      'and disables Cancel until it resolves', (t) async {
    var calls = 0;
    final gate = Completer<void>();
    await _open(t, onConfirm: (pw) async {
      calls++;
      await gate.future;
    });

    final confirm = find.byKey(const ValueKey('delete_confirm_button'));
    await t.enterText(
        find.byKey(const ValueKey('delete_confirm_field')), 'DELETE');
    await t.pump();
    expect(t.widget<ElevatedButton>(confirm).onPressed, isNotNull,
        reason: 'the confirm button never enabled, so nothing below can be '
            'measured');

    await t.tap(confirm);
    await t.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget,
        reason: 'the delete is in flight and the button shows no spinner');
    expect(t.widget<ElevatedButton>(confirm).onPressed, isNull,
        reason: 'the confirm button is pressable again mid-flight: a second '
            'tap starts a second deletion');

    final l10n = lookupAppLocalizations(const Locale('en'));
    final cancel = t.widget<TextButton>(
        find.widgetWithText(TextButton, l10n.cancel));
    expect(cancel.onPressed, isNull,
        reason: 'Cancel is live while the request is in flight');

    // Second tap, aimed at the button that is still on screen.
    await t.tap(confirm, warnIfMissed: false);
    await t.pump();
    expect(calls, 1, reason: 'the delete was sent $calls times, not once');

    gate.complete();
    await t.pumpAndSettle();
  });

  // The injected-controller seam, pinned so it cannot rot into dead code. A
  // harness that mounts the dialog without a text input connection (the shape
  // the design lane hit) cannot type into the field at all, so with an injected
  // controller already holding "DELETE" the button must be live on the first
  // frame. On the pre-seam tree this file does not compile: the parameter does
  // not exist.
  testWidgets('an injected controller with DELETE already in it enables the '
      'confirm button on the first frame', (t) async {
    final controller = TextEditingController(text: 'DELETE');
    addTearDown(controller.dispose);
    await t.pumpWidget(MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: DeleteAccountDialog(
        confirmController: controller,
        onConfirm: (_) async {},
      ),
    ));
    await t.pumpAndSettle();
    expect(
        t
            .widget<ElevatedButton>(
                find.byKey(const ValueKey('delete_confirm_button')))
            .onPressed,
        isNotNull,
        reason: 'the injected controller is ignored, so a harness mount cannot '
            'reach the confirm state at all');
  });
}
