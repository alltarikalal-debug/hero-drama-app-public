// The Rewards surface, in the language of the screen it is drawn on.
//
// The weekly offer and the home reward chip printed zt('中文', 'English') pairs,
// which read the process-wide ZT.code rather than the widget tree: a zh tree
// with the code left at 'en' drew English copy under a Chinese heading. They
// read AppLocalizations now, so mounting them under a locale is enough to know
// which language they will draw.
//
// The numbers inside those strings are ARB placeholders, not a number glued to
// a translated half: the countdown is a plural, so English says "1 day left"
// and "3 days left" while Chinese says the same sentence both times.

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/models/drama/reward_models.dart';
import 'package:drama_now/presentation/drama/widgets/daily_reward_chip.dart';
import 'package:drama_now/presentation/drama/widgets/weekly_offer_card.dart';
import 'package:drama_now/providers/drama/drama_providers.dart';
import 'package:drama_now/services/coins/weekly_offer.dart';
import 'package:drama_now/services/coins/weekly_offer_service.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

const items = [
  WeeklyOfferItem(id: 'a', label: 'Hairpin', normalPrice: 300),
  WeeklyOfferItem(id: 'b', label: 'Crown', normalPrice: 900),
  WeeklyOfferItem(id: 'c', label: 'Cape', normalPrice: 800),
];

Widget offerHost({required int balance, required Locale locale}) => ProviderScope(
      child: Sizer(
        builder: (_, __, ___) => MaterialApp(
          theme: AppTheme.darkTheme,
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
              body: WeeklyOfferCard(balance: balance, itemsForTest: items)),
        ),
      ),
    );

RewardsState rewards() => RewardsState(
      currentStreak: 5,
      claimedToday: false,
      days: [
        CheckinDay(dayIndex: 1, coins: 10, claimed: true),
        CheckinDay(dayIndex: 2, coins: 20, isToday: true),
      ],
    );

Widget chipHost({required Locale locale}) => ProviderScope(
      overrides: [
        rewardsProvider.overrideWith((ref) async => rewards()),
      ],
      child: Sizer(
        builder: (_, __, ___) => MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: DailyRewardChip()),
        ),
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final service = WeeklyOfferService.instance;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    service.resetForTest();
  });

  testWidgets('a Chinese weekly offer is Chinese, with the numbers in place',
      (t) async {
    await t.pumpWidget(offerHost(balance: 100000, locale: const Locale('zh')));
    await t.pumpAndSettle();

    expect(find.text('本周优惠'), findsOneWidget);
    expect(find.text("This week's offer"), findsNothing,
        reason: 'an English heading survived on a Chinese card');

    // The discount carries the number as a placeholder, not as a glued-on half.
    expect(
        find.textContaining(
            '原价立减 ${WeeklyOffer.discountPercent}%'),
        findsOneWidget,
        reason: 'the discount line is not the Chinese one with the number in it');

    final countdown = t
        .widget<Text>(find.byKey(const Key('weekly_offer_countdown')))
        .data!;
    expect(RegExp(r'^还剩 \d+ 天$').hasMatch(countdown), isTrue,
        reason: 'the countdown read "$countdown", which is not the Chinese '
            'sentence with a number in it');
  });

  testWidgets('an English weekly offer reads exactly as it did', (t) async {
    await t.pumpWidget(offerHost(balance: 100000, locale: const Locale('en')));
    await t.pumpAndSettle();

    expect(find.text("This week's offer"), findsOneWidget);
    expect(find.textContaining('原价立减'), findsNothing);

    final countdown = t
        .widget<Text>(find.byKey(const Key('weekly_offer_countdown')))
        .data!;
    expect(RegExp(r'^\d+ days? left$').hasMatch(countdown), isTrue,
        reason: 'the English countdown changed: "$countdown"');

    // One day is singular and the rest plural, in the entry the card reads.
    final en = lookupAppLocalizations(const Locale('en'));
    expect(en.weeklyOfferDaysLeft(1), '1 day left');
    expect(en.weeklyOfferDaysLeft(3), '3 days left');
    expect(lookupAppLocalizations(const Locale('zh')).weeklyOfferDaysLeft(3),
        '还剩 3 天');
  });

  testWidgets('the home reward chip speaks the screen language', (t) async {
    await t.pumpWidget(chipHost(locale: const Locale('zh')));
    await t.pumpAndSettle();
    expect(find.text('今天 +20'), findsOneWidget,
        reason: 'the chip did not draw the Chinese line with the coins in it');
    expect(find.text('+20 today'), findsNothing);

    await t.pumpWidget(chipHost(locale: const Locale('en')));
    await t.pumpAndSettle();
    expect(find.text('+20 today'), findsOneWidget,
        reason: 'the English line changed');
  });
}
