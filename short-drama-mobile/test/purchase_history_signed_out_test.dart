import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/purchase_history/purchase_history_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

/// Opened with no signed-in user, the screen used to read AppLocalizations in
/// initState, which throws in debug and left the spinner up forever.
void main() {
  testWidgets('signed out: shows the not-signed-in message, not a spinner',
      (t) async {
    await t.pumpWidget(Sizer(
      builder: (_, __, ___) => MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const PurchaseHistoryScreen(),
      ),
    ));
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
    // No Firebase app exists under test, so AuthService throws and the catch
    // path shows the load error; release shows the not-signed-in text. Either
    // way the screen must leave its spinner and say something.
    expect(find.textContaining(RegExp('not authenticated|Error loading')), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });
}
