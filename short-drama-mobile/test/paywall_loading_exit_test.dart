// V4: the paywall's loading state is not a dead end.
//
// The empty state always had a Continue button; the loading state was a bare
// spinner on an empty shell, so a store that hung left the viewer with nothing
// to press. Both states share the same way out now.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/pricing/revenuecat_paywall_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the loading state carries the same way out as the empty state',
      (t) async {
    var dismissed = 0;
    await t.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: RevenueCatPaywallView(onDismiss: () => dismissed++),
    ));

    // First frame: the store has not answered yet.
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byKey(const Key('paywall_continue')), findsOneWidget,
        reason: 'a store that hangs must still leave the viewer a way out');

    await t.tap(find.byKey(const Key('paywall_continue')));
    expect(dismissed, 1);
  });
}
