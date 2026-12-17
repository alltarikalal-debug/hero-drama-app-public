// Passes 112/113: the Rewards card said "Daily stick" (a twig), the draw
// button wore the theme's red inside a gold card, and the reward pill's coin
// was gold on gold.
import 'package:drama_now/core/zt.dart';
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/models/drama/reward_models.dart';
import 'package:drama_now/presentation/drama/daily_hub.dart';
import 'package:drama_now/presentation/drama/widgets/coin_balance_header.dart';
import 'package:drama_now/presentation/drama/widgets/reward_task_tile.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

const _gold = Color(0xFFE8C65A);

Widget _harness(Widget child, {double width = 412}) => Sizer(
      builder: (_, __, ___) => MediaQuery(
        data: MediaQueryData(size: Size(width, 800)),
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: SingleChildScrollView(child: child)),
        ),
      ),
    );

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ZT.code = 'en';
  });

  testWidgets('the fortune card says fortune, not stick (147)', (t) async {
    await t.pumpWidget(_harness(const DailyHubCard()));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 60));
    }
    expect(find.text('Daily fortune'), findsOneWidget,
        reason: 'the card still reads "Daily stick"');
    expect(find.text('Daily stick'), findsNothing);
    expect(find.text("Draw today's fortune"), findsOneWidget,
        reason: 'the button still reads "Draw today\'s stick"');
    expect(find.text("Draw today's stick"), findsNothing);
  });

  testWidgets('the draw button wears the card gold (148)', (t) async {
    await t.pumpWidget(_harness(const DailyHubCard()));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 60));
    }
    final button = t.widget<FilledButton>(find.byKey(const Key('fortune_draw')));
    final bg = button.style?.backgroundColor?.resolve(<WidgetState>{});
    expect(bg, _gold,
        reason: 'the draw button is ${bg ?? 'theme default'}, not the card gold');
  });

  testWidgets('the reward pill coin is drawn in ink, not gold on gold (149)',
      (t) async {
    await t.pumpWidget(_harness(const RewardTaskTile(
      task: RewardTaskModel(slug: 'watch', title: 'Watch an episode', coins: 50),
    )));
    await t.pump();
    final marks = t.widgetList<CoinMark>(find.byType(CoinMark)).toList();
    expect(marks, isNotEmpty, reason: 'the pill still uses the gold coin art');
    expect(marks.first.color, Colors.black87,
        reason: 'the coin is still gold on the gold pill');
    expect(find.byType(CoinGlyph), findsNothing,
        reason: 'a gold CoinGlyph is still inside the gold pill');
  });
}
