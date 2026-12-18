import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drama_now/presentation/thief/thief_card.dart';
import 'package:drama_now/services/thief/coin_thief.dart';
import 'package:drama_now/services/thief/thief_runtime.dart';

void main() {
  tearDown(() => ThiefRuntime.instance.state.value = null);

  Widget host(Widget w) => MaterialApp(home: Scaffold(body: SingleChildScrollView(child: w)));

  testWidgets('active quest shows progress, strike time and the rules', (t) async {
    final strike = DateTime.now().add(const Duration(minutes: 83));
    ThiefRuntime.instance.state.value = ThiefState(
        phase: ThiefPhase.active, progress: 1, needed: 3,
        remaining: const Duration(minutes: 83), strikeAt: strike);
    await t.pumpWidget(host(const ThiefCard()));
    expect(find.text('THE COIN THIEF IS HERE'), findsOneWidget);
    expect(find.textContaining('1 of 3 today'), findsOneWidget);
    expect(find.textContaining('He strikes at'), findsOneWidget);
    expect(find.textContaining('he takes 50% (max 300)'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('warning card and banner say stay in the app', (t) async {
    ThiefRuntime.instance.state.value = ThiefState(
        phase: ThiefPhase.warning, needed: 3,
        spawnAt: DateTime.now().add(const Duration(minutes: 40)), free: true);
    await t.pumpWidget(host(Column(children: [const ThiefCard(), ThiefBanner(onTap: () {})])));
    // The banner no longer carries "Stay in the app": its sentence was the
    // thing the 320 ellipsis ate. The card still says it.
    expect(find.textContaining('Stay in the app'), findsOneWidget);
    expect(find.textContaining('Coin Thief arrives in'), findsOneWidget);
    expect(find.byKey(const ValueKey('thief-banner-countdown')), findsOneWidget);
    expect(find.textContaining('Learning visit'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('result cards: robbed shows refund date, nothing shows when none', (t) async {
    ThiefRuntime.instance.state.value = const ThiefState(
        phase: ThiefPhase.robbed, amount: 100, refundAmount: 25, refundDay: '2026-12-04');
    await t.pumpWidget(host(const ThiefCard()));
    expect(find.textContaining('took 100 coins'), findsOneWidget);
    expect(find.textContaining('2026-12-04'), findsOneWidget);
    ThiefRuntime.instance.state.value = const ThiefState(phase: ThiefPhase.none);
    await t.pump();
    expect(find.byType(Text), findsNothing);
    await t.pumpWidget(const SizedBox());
  });
}
