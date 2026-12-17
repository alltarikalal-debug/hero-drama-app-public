// Defect 97: while the viewer stats were unresolved the profile drew a 185px
// empty panel with no label. The ruling was to collapse it, not to label it.
//
// This pins both states at 320 and 412: unresolved draws no card at all, and a
// resolved account still gets its card.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/drama/widgets/viewer_badges_card.dart';

void main() {
  Widget app(Widget child) => Sizer(
      builder: (_, __, ___) => MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(body: child),
          ));

  for (final w in const [320.0, 412.0]) {
    testWidgets('unresolved draws nothing and resolved draws the card at $w',
        (t) async {
      t.view.physicalSize = Size(w, 800);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);

      await t.pumpWidget(app(ViewerBadgesCard(loader: () => Future.delayed(
          const Duration(seconds: 30),
          () => (eps: 40, favs: 1, series: 12, mins: 900)))));
      await t.pump();
      expect(find.byKey(const Key('viewer_badges_card')), findsNothing,
          reason: 'an unresolved card must not draw an empty panel');
      expect(find.byKey(const Key('viewer_badges_card_placeholder')), findsNothing);

      // A new key so the state is rebuilt and the loader is read again; the
      // same widget type would keep the pending future.
      await t.pumpWidget(app(ViewerBadgesCard(
          key: const ValueKey('resolved'),
          loader: () async => (eps: 40, favs: 1, series: 12, mins: 900))));
      for (var i = 0; i < 12; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
        await t.pump(const Duration(milliseconds: 30));
      }
      expect(find.byKey(const Key('viewer_badges_card')), findsOneWidget);

      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 40));
    });
  }
}
