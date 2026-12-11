// The chest strip: everything a card draws has to be inside the strip.
//
// D16, as measured: the strip was 17.h around cards whose coin line and Claim
// button grow with the text scale, so at 200% the Claim button was painted
// outside the strip entirely - a reward the user can see they earned and cannot
// tap.
//
// The acceptance is the same one the sort strips got: at 320x568, 100% and
// 200%, every label and the Claim button sit inside the strip's box. The 100%
// height is pinned by the helper's floor.
//
// Fails on the pre-fix tree at 200%: the Claim button's rect ends below the
// strip.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/models/drama/reward_models.dart';
import 'package:drama_now/presentation/drama/widgets/chest_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

const _size = Size(320, 568);

const _chests = [
  // claimable: draws the Claim button
  ChestState(id: 'c1', threshold: 3, coins: 50, unlocked: true),
  ChestState(id: 'c2', threshold: 6, coins: 120),
  ChestState(id: 'c3', threshold: 9, coins: 200, claimed: true, unlocked: true),
];

Future<void> _mount(WidgetTester t, String code, double scale) async {
  t.view.physicalSize = _size;
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  await t.pumpWidget(Sizer(
    builder: (_, __, ___) => MediaQuery(
      data: MediaQueryData(size: _size, textScaler: TextScaler.linear(scale)),
      child: MaterialApp(
        locale: Locale(code),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ChestRow(chests: _chests, onClaim: (_) async {}),
        ),
      ),
    ),
  ));
  await t.pump();
}

void main() {
  for (final code in ['en', 'zh']) {
    for (final scale in [1.0, 2.0]) {
      final tag = '320x568 $code at ${(scale * 100).round()}%';

      testWidgets('$tag: every chest card is inside the strip', (t) async {
        await _mount(t, code, scale);
        final strip = t.getRect(find.byType(ChestRow));

        final labels = find.descendant(
            of: find.byType(ChestRow), matching: find.byType(Text));
        expect(labels, findsWidgets, reason: 'the strip rendered no labels');

        for (final e in labels.evaluate()) {
          final text = (e.widget as Text).data ?? '';
          if (text.isEmpty) continue;
          final rect = t.getRect(find.text(text).first);
          expect(rect.top, greaterThanOrEqualTo(strip.top - 0.5),
              reason: '"$text" starts above the chest strip at $tag: $rect '
                  'against $strip');
          expect(rect.bottom, lessThanOrEqualTo(strip.bottom + 0.5),
              reason: '"$text" runs past the bottom of the chest strip at '
                  '$tag: $rect against $strip');
        }

        // The Claim button is the thing that was painted out of the strip, and
        // it is the only control on the card.
        final claim = find.byType(ElevatedButton);
        expect(claim, findsOneWidget,
            reason: 'no claimable chest drew a Claim button at $tag, so the '
                'control this defect is about is not on screen to measure');
        final rect = t.getRect(claim);
        expect(rect.top, greaterThanOrEqualTo(strip.top - 0.5),
            reason: 'Claim starts above the chest strip at $tag: $rect against '
                '$strip');
        expect(rect.bottom, lessThanOrEqualTo(strip.bottom + 0.5),
            reason: 'Claim is painted outside the chest strip at $tag: $rect '
                'against $strip');
      });
    }
  }
}
