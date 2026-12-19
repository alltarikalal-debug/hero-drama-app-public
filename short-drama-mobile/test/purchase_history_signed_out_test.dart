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
    // No Firebase app exists under test, so the load fails. The screen must
    // leave its spinner, say something in words, and never print the platform
    // exception it caught - "Error loading purchase history: [core/no-app] No
    // Firebase App '[DEFAULT]' has been created" was reaching the viewer.
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.textContaining('['), findsNothing,
        reason: 'a bracketed platform error must never reach the screen');
    expect(find.textContaining('Firebase'), findsNothing);
    expect(
        find.textContaining(RegExp(
            'not authenticated|unavailable right now|No Purchase History')),
        findsOneWidget);
  });
}
