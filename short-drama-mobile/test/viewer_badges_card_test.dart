import 'dart:async';

import 'package:drama_now/presentation/drama/widgets/viewer_badges_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

typedef Stats = ({int eps, int favs, int series, int mins});

Widget _app(Widget child) => Sizer(
      builder: (_, __, ___) => MaterialApp(home: Scaffold(body: child)),
    );

Future<void> _settle(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 50));
  // Nothing is expected to throw here. Emptying the queue would also swallow a
  // layout failure, which is the defect this card exists to avoid.
  expect(t.takeException(), isNull);
}

void main() {
  // A returning viewer's card: the failure this guards against is the app
  // telling someone with 40 episodes behind them that their progress is gone.
  testWidgets('a viewer with history sees the earned badge, not an invitation',
      (t) async {
    await t.pumpWidget(_app(ViewerBadgesCard(
      loader: () async => (eps: 40, favs: 1, series: 12, mins: 900),
    )));
    await _settle(t);
    expect(find.text('First episode'), findsOneWidget,
        reason: 'a viewer with episodes behind them has earned it');
    expect(find.text('40 episodes · 12 series · 900 min'), findsOneWidget);
    expect(find.text('0 episodes · 0 series · 0 min'), findsNothing);
    expect(find.byKey(const Key('viewer_badges_card_placeholder')), findsNothing);
  });

  testWidgets('while the load is unresolved the card draws nothing, not zeros',
      (t) async {
    final pending = Completer<Stats>();
    await t.pumpWidget(_app(ViewerBadgesCard(loader: () => pending.future)));
    await t.pump();
    // The reserved empty card became a 185px unlabelled panel at 412; the
    // owner's ruling (97) is to collapse it while unresolved rather than label
    // it. So: no card, and still no zeros.
    expect(find.byKey(const Key('viewer_badges_card')), findsNothing);
    expect(find.byKey(const Key('viewer_badges_card_placeholder')), findsNothing);
    expect(find.text('0 episodes · 0 series · 0 min'), findsNothing,
        reason: 'unresolved is not empty');
    expect(find.text('First episode'), findsNothing);

    pending.complete((eps: 40, favs: 1, series: 12, mins: 900));
    await _settle(t);
    expect(find.text('First episode'), findsOneWidget);
    expect(find.byKey(const Key('viewer_badges_card_placeholder')), findsNothing);
  });

  testWidgets('a failed load does not become the zero state either', (t) async {
    await t.pumpWidget(_app(ViewerBadgesCard(
      loader: () async => throw Exception('offline'),
    )));
    await _settle(t);
    expect(find.text('0 episodes · 0 series · 0 min'), findsNothing,
        reason: 'a failure is not evidence that the account is empty');
    expect(find.text('First episode'), findsNothing);
    // Nothing drawn while there are no numbers: the old placeholder was a
    // 185px unlabelled panel, which read as a broken section (97).
    expect(find.byKey(const Key('viewer_badges_card')), findsNothing);
    expect(find.byKey(const Key('viewer_badges_card_placeholder')), findsNothing);
  });
}
