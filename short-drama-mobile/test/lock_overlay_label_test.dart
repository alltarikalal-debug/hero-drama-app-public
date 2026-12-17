// Defect 104: the locked player showed a padlock with no words, and the only
// way out was a long press nobody was told about.
//
// The hint is now on screen from the moment the lock appears, and the hold
// target is a 56dp square. This asserts both without any pointer interaction:
// the old code had no hint until a touch, so the first assertion cannot pass on
// it.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/drama/widgets/player/lock_overlay.dart';

void main() {
  Future<void> pump(WidgetTester t) async {
    await t.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
          body: Stack(children: [LockOverlay(onUnlock: () {})])),
    ));
    await t.pump();
  }

  testWidgets('the lock says how to unlock before anyone touches it',
      (t) async {
    await pump(t);
    final hint = find.byKey(const ValueKey('player_lock_hint'));
    expect(hint, findsOneWidget,
        reason: 'a padlock with no words is the defect');
    final text = t.widget<Text>(hint).data ?? '';
    expect(text.toLowerCase(), contains('unlock'));
    expect(text.toLowerCase(), contains('long'));

    final target = t.getRect(find.byKey(const ValueKey('player_unlock_hold')));
    expect(target.width, greaterThanOrEqualTo(48));
    expect(target.height, greaterThanOrEqualTo(48));

    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });
}
