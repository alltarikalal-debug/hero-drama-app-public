// Pass 114: the coin ledger printed raw numbers, English labels that were the
// capitalised slug, and a "+0" credit that never happened.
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

List<CoinTransaction> _rows() {
  final now = DateTime.now();
  return [
    CoinTransaction(
        id: '1',
        amount: 12500,
        type: 'mission',
        balanceAfter: 12550,
        createdAt: now),
    // An older row: the full date plus the balance is what used to wrap at
    // 320 and leave the figure alone on a second line.
    CoinTransaction(
        id: '2',
        amount: 0,
        type: 'admin_adjust',
        balanceAfter: 12550,
        createdAt: DateTime(2024, 11, 20)),
    CoinTransaction(
        id: '3',
        amount: -300,
        type: 'episode_unlock',
        balanceAfter: 12250,
        createdAt: now),
  ];
}

Widget _harness(Locale locale, {double width = 412}) => Sizer(
      builder: (_, __, ___) => MediaQuery(
        data: MediaQueryData(size: Size(width, 800)),
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: CoinHistoryScreen(balance: 1250, service: _FakeAccount(_rows())),
        ),
      ),
    );

void main() {
  test('every type with a Chinese label has an English one (150)', () {
    final missing = CoinTransaction.zhLabels.keys
        .where((k) => !CoinTransaction.enLabels.containsKey(k))
        .toList();
    expect(missing, isEmpty,
        reason: 'these types would fall back to the capitalised slug: $missing');
    final english = CoinTransaction.enLabels.values.toList();
    expect(english.toSet().length, english.length,
        reason: 'two types share one English label');
  });

  testWidgets('the wallet card is grouped, not raw (146)', (t) async {
    await t.pumpWidget(_harness(const Locale('en')));
    await t.pumpAndSettle();
    expect(find.text('1,250'), findsOneWidget,
        reason: 'the card still prints the raw balance');
    expect(find.text('1250'), findsNothing);
  });

  testWidgets('every row shows a grouped balance and a signed amount (146)',
      (t) async {
    await t.pumpWidget(_harness(const Locale('en')));
    await t.pumpAndSettle();

    expect(find.text('+12,500'), findsOneWidget,
        reason: 'the credit is not grouped');
    expect(find.text('-300'), findsOneWidget,
        reason: 'the spend lost its sign or its digits');
    // The balance line carries the grouped figure and no breakable space
    // between the word and the number.
    final subs = t
        .widgetList<Text>(find.byType(Text))
        .map((w) => w.data ?? '')
        .where((d) => d.contains('Balance'))
        .toList();
    expect(subs, isNotEmpty);
    for (final line in subs) {
      expect(line, contains('\u00A0'),
          reason: 'the balance can break away from its label: "$line"');
      expect(RegExp(r'\u00A0\d{1,3}(,\d{3})+').hasMatch(line), isTrue,
          reason: 'the row balance is not grouped: "$line"');
    }
  });

  testWidgets('a zero adjustment is neutral and unsigned (151)', (t) async {
    await t.pumpWidget(_harness(const Locale('en')));
    await t.pumpAndSettle();

    expect(find.text('+0'), findsNothing,
        reason: 'a zero adjustment still reads as a credit');
    expect(find.text('0'), findsOneWidget);

    final zeroTrailing = t.widget<Text>(find.text('0'));
    expect(zeroTrailing.style?.color, Colors.white70,
        reason: 'the zero row is still tinted as a credit or a spend');
    expect(find.byIcon(Icons.horizontal_rule), findsOneWidget,
        reason: 'the zero row still wears a plus or minus icon');
  });

  testWidgets('English labels say what happened (150)', (t) async {
    await t.pumpWidget(_harness(const Locale('en')));
    await t.pumpAndSettle();
    expect(find.text('Mission reward'), findsOneWidget);
    expect(find.text('Adjustment'), findsOneWidget);
    expect(find.text('Episode unlocked'), findsOneWidget);
    for (final slug in const ['Mission', 'Admin adjust', 'Episode unlock']) {
      expect(find.text(slug), findsNothing,
          reason: 'the raw slug "$slug" is still on screen');
    }
  });

  testWidgets('both screens say Your coins (title)', (t) async {
    await t.pumpWidget(_harness(const Locale('en')));
    await t.pumpAndSettle();
    expect(find.text('Your coins'), findsWidgets);
    expect(find.text('My coins'), findsNothing,
        reason: 'the ledger app bar still says My coins');
  });

  testWidgets('the date is the same at 320 and 412 (159)', (t) async {
    Future<List<String>> datesAt(double width) async {
      await t.pumpWidget(_harness(const Locale('en'), width: width));
      await t.pumpAndSettle();
      return t
          .widgetList<Text>(find.byType(Text))
          .map((w) => w.data ?? '')
          .where((d) => d.contains('Balance'))
          .toList();
    }

    final narrow = await datesAt(320);
    final wide = await datesAt(412);
    expect(narrow, isNotEmpty);
    // The full four-digit year, on every row, at every width: a money screen
    // may not say "11/20" on one phone and "Nov 20, 2025" on another.
    for (final line in narrow) {
      expect(RegExp(r'\d{4}').hasMatch(line), isTrue,
          reason: 'a 320 row has no four-digit year: "$line"');
      expect(line, contains('\u00A0'),
          reason: 'the balance can break away from its label: "$line"');
    }
    expect(narrow, wide,
        reason: 'the same rows read differently at 320 and 412:\n'
            '320: $narrow\n412: $wide');

    // And the rows come out the same height.
    final tiles = find.byType(ListTile);
    expect(tiles, findsNWidgets(3));
    final heights = [
      for (var i = 0; i < 3; i++) t.getSize(tiles.at(i)).height,
    ];
    expect(heights.toSet().length, 1,
        reason: 'rows differ in height at 412: $heights');
  });
}
