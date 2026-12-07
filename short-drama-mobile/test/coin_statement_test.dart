// Item 10: the coin history has to read like a statement, not a log.
//
// Every row already said what it was and how much, but the reader still had to
// add the rows up to answer the only question a statement exists for: what did
// this day do to my balance. This pins the day headers and their nets.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/models/user/coin_transaction.dart';
import 'package:drama_now/models/user/user_model.dart';
import 'package:drama_now/presentation/account/coin_history_screen.dart';
import 'package:drama_now/services/account_service.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

class _FakeAccount extends AccountServiceBase {
  _FakeAccount(this.items);
  final List<CoinTransaction> items;

  @override
  Future<UserModel> updateProfile({
    String? name,
    String? image,
    bool? autoplayNext,
    String? videoQuality,
    String? locale,
    bool? notificationsEnabled,
  }) async =>
      throw UnimplementedError();

  @override
  Future<({List<CoinTransaction> items, int total})> fetchTransactions({
    int limit = 50,
    int offset = 0,
  }) async =>
      (items: items, total: items.length);
}

// Two days, newest first, the way the endpoint returns them.
final rows = [
  CoinTransaction(
      id: '1',
      amount: 30,
      type: 'checkin',
      balanceAfter: 1180,
      createdAt: DateTime(2026, 12, 6, 9, 10)),
  CoinTransaction(
      id: '2',
      amount: 20,
      type: 'ad_reward',
      balanceAfter: 1150,
      createdAt: DateTime(2026, 12, 6, 8, 5)),
  CoinTransaction(
      id: '3',
      amount: -150,
      type: 'episode_unlock',
      balanceAfter: 1130,
      createdAt: DateTime(2026, 12, 5, 22, 40)),
  CoinTransaction(
      id: '4',
      amount: 100,
      type: 'mission',
      balanceAfter: 1280,
      createdAt: DateTime(2026, 12, 5, 20, 15)),
];

Widget harness() => Sizer(
      builder: (_, __, ___) => MaterialApp(
        theme: AppTheme.darkTheme,
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: CoinHistoryScreen(balance: 1180, service: _FakeAccount(rows)),
      ),
    );

void main() {
  testWidgets('one header per day, carrying that day net', (t) async {
    await t.pumpWidget(harness());
    await t.pumpAndSettle();

    expect(find.byKey(const Key('statement_day_2026-12-06')), findsOneWidget);
    expect(find.byKey(const Key('statement_day_2026-12-05')), findsOneWidget);
    expect(find.byKey(const Key('statement_day_2026-12-04')), findsNothing);

    // 6 Dec: +30 and +20 = +50. 5 Dec: -150 and +100 = -50.
    expect(
        t
            .widget<Text>(
                find.byKey(const Key('statement_day_net_2026-12-06')))
            .data,
        'Net +50');
    expect(
        t
            .widget<Text>(
                find.byKey(const Key('statement_day_net_2026-12-05')))
            .data,
        'Net -50');
  });

  testWidgets('the rows are still all there under their days', (t) async {
    await t.pumpWidget(harness());
    await t.pumpAndSettle();

    expect(find.text('Daily check-in'), findsOneWidget);
    expect(find.text('Ad reward'), findsOneWidget);
    expect(find.text('Episode unlocked'), findsOneWidget);
    expect(find.text('Mission reward'), findsOneWidget);
  });
}
