// The rewards card at 200% text: the price cluster and the buy button stack
// instead of running off the right edge.
//
// Filed by the register's text survey, which measured a RenderFlex 103 px past
// the right edge on a 320 phone (89 at 360, 70 at 412) with 250 coins against a
// 560 coin offer - a brand new player's state, not an edge case. The card sits
// below the fold at 320, so only a test that holds that balance and that width
// sees it.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'package:drama_now/presentation/drama/widgets/weekly_offer_card.dart';
import 'package:drama_now/services/coins/weekly_offer.dart';
import 'package:drama_now/services/coins/weekly_offer_service.dart';
import 'package:drama_now/theme/app_theme.dart';

// One 800 coin item: its offer price is 560, more than the 250 coin balance, so
// the button carries its widest label, "Not enough coins".
const items = [WeeklyOfferItem(id: 'a', label: 'Crown', normalPrice: 800)];

Widget host({required int balance}) => ProviderScope(
      child: Sizer(
        builder: (_, __, ___) => MaterialApp(
          theme: AppTheme.darkTheme,
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
            child: Scaffold(
              body: SingleChildScrollView(
                child: WeeklyOfferCard(balance: balance, itemsForTest: items),
              ),
            ),
          ),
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

  for (final size in const [Size(320, 568), Size(360, 640), Size(412, 915)]) {
    final w = size.width.toInt();
    testWidgets('200% text at $w: no overflow, the button stacks under the price',
        (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.reset);

      await t.pumpWidget(host(balance: 250));
      await t.pumpAndSettle();

      expect(service.state.offerPrice, greaterThan(250));
      expect(find.text('Not enough coins'), findsOneWidget);

      // A RenderFlex overflow lands here as a thrown FlutterError.
      expect(t.takeException(), isNull);

      final card = t.getRect(find.byKey(const Key('weekly_offer_card')));
      final price = t.getRect(find.byKey(const Key('weekly_offer_price')));
      final buy = t.getRect(find.byKey(const Key('weekly_offer_buy')));
      expect(buy.right, lessThanOrEqualTo(card.right + 0.01));
      expect(buy.left, greaterThanOrEqualTo(card.left - 0.01));
      expect(buy.top, greaterThan(price.bottom),
          reason: 'at enlarged text the button goes under the price');
      expect(buy.width, greaterThan(card.width * 0.8),
          reason: 'and takes the full width of the card');
    });
  }
}
