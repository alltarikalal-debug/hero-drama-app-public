// INST-13: the coin chip has to be visible and tappable in both header states.
//
// The owner's report was "there is no coin vault visible in the header": the
// chip only existed in the expanded header and could not be tapped there
// either. These tests drive the shared chip widget itself - the one both the
// expanded header and the collapsed slim bar now use - so the balance, the
// live update and the tap are pinned without depending on the whole tab shell.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'package:drama_now/presentation/account/coin_history_screen.dart';
import 'package:drama_now/providers/app/user_provider.dart';
import 'package:drama_now/services/api/mock_api.dart';
import 'package:drama_now/widgets/app_header.dart';

Widget host(Widget child) => Sizer(
      builder: (context, _, __) => MaterialApp(
        home: Scaffold(body: Center(child: child)),
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    MockApi.balanceFeed.value = null;
  });

  tearDown(() {
    MockApi.balanceFeed.value = null;
  });

  testWidgets('shows the profile balance until the feed has one', (tester) async {
    await tester.pumpWidget(host(const HeaderCoinChip(
      isDark: false,
      badgeHeight: 26,
      fallbackBalance: 42,
    )));
    await tester.pump();

    expect(find.text('42'), findsOneWidget);
  });

  testWidgets('follows the live balance feed', (tester) async {
    await tester.pumpWidget(host(const HeaderCoinChip(
      isDark: false,
      badgeHeight: 26,
      fallbackBalance: 42,
    )));
    await tester.pump();

    MockApi.balanceFeed.value = 99;
    await tester.pump();

    expect(find.text('99'), findsOneWidget);
    expect(find.text('42'), findsNothing);
  });

  testWidgets('carries the word Coins in the collapsed bar', (tester) async {
    await tester.pumpWidget(host(const HeaderCoinChip(
      isDark: false,
      badgeHeight: 26,
      fallbackBalance: 42,
      showLabel: true,
    )));
    await tester.pump();

    expect(find.text('Coins 42'), findsOneWidget);
  });

  testWidgets('is a real touch target', (tester) async {
    await tester.pumpWidget(host(const HeaderCoinChip(
      isDark: false,
      badgeHeight: 26,
      fallbackBalance: 42,
    )));
    await tester.pump();

    final size = tester.getSize(find.byKey(const Key('header_coin_chip')));
    expect(size.height, greaterThanOrEqualTo(40));
    expect(size.width, greaterThanOrEqualTo(40));
  });

  testWidgets('a tap opens the wallet history', (tester) async {
    await tester.pumpWidget(host(const HeaderCoinChip(
      isDark: false,
      badgeHeight: 26,
      fallbackBalance: 42,
    )));
    await tester.pump();

    await tester.tap(find.byKey(const Key('header_coin_chip')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(CoinHistoryScreen), findsOneWidget);
  });
}
