// INST-13 + 2026-12-19: the coin chip shows the ACCOUNT's balance.
//
// The owner's first report was "there is no coin vault visible in the header".
// The second, on 19 December, was that his balance reads zero. Both are the same
// widget, and the old test could not tell a working chip from a broken one: it
// built the chip with `fallbackBalance: 42` and asserted the text 42, so it
// passed whatever the account said, including when the profile had never loaded.
//
// These cases drive the real path instead. The chip reads UserProvider, the
// provider holds a profile, and the assertion is that the number on screen is
// the profile's number. If the chip goes back to a parameter or to the mock
// feed, the first case fails, because nothing but the provider carries 300.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'package:drama_now/models/user/user_model.dart';
import 'package:drama_now/presentation/account/coin_history_screen.dart';
import 'package:drama_now/providers/app/user_provider.dart';
import 'package:drama_now/services/api/mock_api.dart';
import 'package:drama_now/widgets/app_header.dart';

Widget host(Widget child, UserProvider provider) => ChangeNotifierProvider<UserProvider>.value(
      value: provider,
      child: Sizer(
        builder: (context, _, __) => MaterialApp(
          home: Scaffold(body: Center(child: child)),
        ),
      ),
    );

UserModel profile(int coins) => UserModel.fromApi(
      <String, dynamic>{'id': 'guest-1', 'coinBalance': coins},
      firebaseUid: 'guest',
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

  testWidgets('shows the account balance', (tester) async {
    await tester.pumpWidget(host(
      const HeaderCoinChip(isDark: false, badgeHeight: 26),
      UserProvider.withProfile(profile(300)),
    ));
    await tester.pump();

    expect(find.text('300'), findsOneWidget,
        reason: 'the chip must render the profile the provider holds');
  });

  testWidgets('follows the account when the balance changes', (tester) async {
    final provider = UserProvider.withProfile(profile(300));
    await tester.pumpWidget(host(
      const HeaderCoinChip(isDark: false, badgeHeight: 26),
      provider,
    ));
    await tester.pump();
    expect(find.text('300'), findsOneWidget);

    provider.applyCoinBalance(451);
    await tester.pump();

    expect(find.text('451'), findsOneWidget,
        reason: 'a credit that reaches the profile must reach the chip');
    expect(find.text('300'), findsNothing);
  });

  testWidgets('an empty profile is an empty account, not a stand-in number',
      (tester) async {
    await tester.pumpWidget(host(
      const HeaderCoinChip(isDark: false, badgeHeight: 26),
      UserProvider.withProfile(null),
    ));
    await tester.pump();

    // 0 is the honest reading of an account that is not loaded. What this case
    // pins is that no other number appears: the old widget could show a value
    // the caller invented, and that is how a broken balance looked healthy.
    expect(find.text('0'), findsOneWidget);
    expect(find.text('300'), findsNothing);
  });

  testWidgets('the mock feed cannot override the account', (tester) async {
    await tester.pumpWidget(host(
      const HeaderCoinChip(isDark: false, badgeHeight: 26),
      UserProvider.withProfile(profile(300)),
    ));
    await tester.pump();

    MockApi.balanceFeed.value = 99;
    await tester.pump();

    expect(find.text('300'), findsOneWidget,
        reason: 'the device-local mock ledger must never outrank the account');
    expect(find.text('99'), findsNothing);
  });

  testWidgets('carries the word Coins in the collapsed bar', (tester) async {
    await tester.pumpWidget(host(
      const HeaderCoinChip(
          isDark: false, badgeHeight: 26, showLabel: true),
      UserProvider.withProfile(profile(300)),
    ));
    await tester.pump();

    expect(find.text('Coins 300'), findsOneWidget);
  });

  testWidgets('is a real touch target', (tester) async {
    await tester.pumpWidget(host(
      const HeaderCoinChip(isDark: false, badgeHeight: 26),
      UserProvider.withProfile(profile(300)),
    ));
    await tester.pump();

    final size = tester.getSize(find.byKey(const Key('header_coin_chip')));
    expect(size.height, greaterThanOrEqualTo(40));
    expect(size.width, greaterThanOrEqualTo(40));
  });

  testWidgets('a tap opens the wallet history on the account balance',
      (tester) async {
    await tester.pumpWidget(host(
      const HeaderCoinChip(isDark: false, badgeHeight: 26),
      UserProvider.withProfile(profile(300)),
    ));
    await tester.pump();

    await tester.tap(find.byKey(const Key('header_coin_chip')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(CoinHistoryScreen), findsOneWidget);
    final screen = tester.widget<CoinHistoryScreen>(find.byType(CoinHistoryScreen));
    expect(screen.balance, 300,
        reason: 'the wallet it opens must open on the same number the chip shows');
  });
}
