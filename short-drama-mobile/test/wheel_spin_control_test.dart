import 'package:drama_now/models/drama/reward_models.dart';
import 'package:drama_now/presentation/drama/widgets/wheel_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

/// D18 + defect 172: the spin control is always in the tree and always says
/// what it will do — free spins left, the price of a paid spin, the shortfall
/// when the balance cannot cover it, or that the allowance is spent.
Widget _host(WheelState wheel, {int balance = 0}) => Sizer(
      builder: (context, orientation, deviceType) => MaterialApp(
        home: Scaffold(
          body: WheelWidget(
            wheel: wheel,
            balance: balance,
            onWin: (_) {},
            onRefresh: () async {},
          ),
        ),
      ),
    );

WheelState _wheel({
  int spinsLeft = 0,
  int free = 3,
  int paidPerDay = 0,
  int paidUsed = 0,
  int cost = 20,
}) =>
    WheelState(
      enabled: true,
      spinsLeft: spinsLeft,
      freeSpinsPerDay: free,
      segments: const [2, 5, 10, 20],
      extraSpinCost: cost,
      paidSpinsPerDay: paidPerDay,
      paidUsed: paidUsed,
    );

void main() {
  testWidgets('free spins: the control shows the count and stays enabled',
      (tester) async {
    await tester.pumpWidget(_host(_wheel(spinsLeft: 3)));
    await tester.pump();
    final button = find.byType(ElevatedButton);
    expect(button, findsOneWidget);
    expect(find.text('Spin (3 free)'), findsOneWidget);
    expect(tester.widget<ElevatedButton>(button).onPressed, isNotNull);

    // The count comes from the state, so a refreshed state with one fewer
    // spin re-renders the same control rather than removing it.
    await tester.pumpWidget(_host(_wheel(spinsLeft: 2)));
    await tester.pump();
    expect(find.byType(ElevatedButton), findsOneWidget);
    expect(find.text('Spin (2 free)'), findsOneWidget);
    expect(tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
        isNotNull);
  });

  testWidgets('paid spin: the button carries the route price when affordable',
      (tester) async {
    await tester.pumpWidget(
        _host(_wheel(paidPerDay: 1, cost: 20), balance: 100));
    await tester.pump();
    expect(find.text('Spin (20 coins)'), findsOneWidget);
    expect(tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
        isNotNull);
    expect(find.byKey(const Key('wheel_shortfall')), findsNothing);
  });

  testWidgets('paid spin: short balance disables it and names the shortfall',
      (tester) async {
    await tester.pumpWidget(_host(_wheel(paidPerDay: 1, cost: 20), balance: 5));
    await tester.pump();
    expect(tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
        isNull, reason: 'a spin the balance cannot cover is not pressable');
    expect(find.byKey(const Key('wheel_shortfall')), findsOneWidget);
    expect(find.text('You need 15 more coins for an extra spin'), findsOneWidget);
  });

  testWidgets('paid spins off (0): no paid button is offered at all',
      (tester) async {
    await tester.pumpWidget(_host(_wheel(paidPerDay: 0), balance: 100000));
    await tester.pump();
    expect(find.text('Spin (20 coins)'), findsNothing,
        reason: '0 means off, so the app must not offer a spin that fails');
    expect(tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
        isNull);
    expect(find.text('No spins available right now'), findsOneWidget);
  });

  testWidgets('paid allowance spent for today: no paid button either',
      (tester) async {
    await tester.pumpWidget(
        _host(_wheel(paidPerDay: 1, paidUsed: 1, cost: 20), balance: 100));
    await tester.pump();
    expect(find.text('Spin (20 coins)'), findsNothing);
    expect(tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
        isNull);
  });
}
