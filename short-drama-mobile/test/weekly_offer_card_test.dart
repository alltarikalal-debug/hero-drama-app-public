// Item 9: the card shows what the charge will take, and refuses politely.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:drama_now/presentation/drama/widgets/weekly_offer_card.dart';
import 'package:drama_now/services/coins/weekly_offer.dart';
import 'package:drama_now/services/coins/weekly_offer_service.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:sizer/sizer.dart';

const items = [
  WeeklyOfferItem(id: 'a', label: 'Hairpin', normalPrice: 300),
  WeeklyOfferItem(id: 'b', label: 'Crown', normalPrice: 900),
  WeeklyOfferItem(id: 'c', label: 'Cape', normalPrice: 800),
];

Widget host({required int balance}) => ProviderScope(
      child: Sizer(
        builder: (_, __, ___) => MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
              body: WeeklyOfferCard(balance: balance, itemsForTest: items)),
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

  testWidgets('the price on the card is the price the charge takes', (t) async {
    await t.pumpWidget(host(balance: 100000));
    await t.pumpAndSettle();

    final state = service.state;
    expect(state.hasOffer, isTrue);
    expect(t.widget<Text>(find.byKey(const Key('weekly_offer_price'))).data,
        '${state.offerPrice}');
    expect(
        t.widget<Text>(find.byKey(const Key('weekly_offer_normal_price'))).data,
        '${state.normalPrice}');
    // The charge path, summed over the same bundle, is the same number.
    final charged = service.chargeFor(
        itemId: state.itemId!, normalPrice: state.normalPrice);
    expect('$charged', '${state.offerPrice}');
  });

  testWidgets('a short balance disables the buy button and says why',
      (t) async {
    await t.pumpWidget(host(balance: 0));
    await t.pumpAndSettle();

    final button = t.widget<FilledButton>(
        find.byKey(const Key('weekly_offer_buy')));
    expect(button.onPressed, isNull);
    expect(find.byKey(const Key('weekly_offer_short')), findsOneWidget);
  });

  testWidgets('enough coins enables it', (t) async {
    await t.pumpWidget(host(balance: 100000));
    await t.pumpAndSettle();

    final button = t.widget<FilledButton>(
        find.byKey(const Key('weekly_offer_buy')));
    expect(button.onPressed, isNotNull);
  });
}
