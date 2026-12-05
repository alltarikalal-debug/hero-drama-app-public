import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/presentation/drama/widgets/series_poster_card.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

/// Numbers for the 200% card: the cell the test passes in, the resolved text
/// scale, and where the card, poster and title actually land.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  for (final w in const [320.0, 412.0, 800.0]) {
    testWidgets('poster measure ${w.toInt()}', (t) async {
      t.view.physicalSize = Size(w, w * 1.7);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(ProviderScope(
        child: Sizer(
          builder: (_, __, ___) => MaterialApp(
            theme: AppTheme.darkTheme,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2.0)),
              child: child!,
            ),
            home: const Scaffold(
              body: Center(
                child: SizedBox(
                  width: 150,
                  height: 230,
                  child: SeriesPosterCard(
                    series: SeriesModel(
                      id: 'p1',
                      slug: 'p1',
                      title:
                          'The CEO\'s Revenge Is a Very Long Series Title Indeed',
                      coverImageUrl: 'asset:assets/posters/p0012.jpg',
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ));
      await t.pump(const Duration(milliseconds: 300));

      final card = t.getRect(find.byType(SeriesPosterCard));
      final cell = t.getRect(find.byType(SizedBox).last);
      final title = t.getRect(find.text(
          'The CEO\'s Revenge Is a Very Long Series Title Indeed'));
      final poster = t.getRect(find.byType(ClipRRect).first);
      final scaler = MediaQuery.textScalerOf(
          t.element(find.byType(SeriesPosterCard)));
      final ctx = t.element(find.byType(SeriesPosterCard));
      // ignore: avoid_print
      print('MEASURE${w.toInt()} cell=${cell.width.toStringAsFixed(1)}x'
          '${cell.height.toStringAsFixed(1)} '
          'card=${card.left.toStringAsFixed(1)},${card.top.toStringAsFixed(1)} '
          '${card.width.toStringAsFixed(1)}x${card.height.toStringAsFixed(1)} '
          'poster=${poster.width.toStringAsFixed(1)}x'
          '${poster.height.toStringAsFixed(1)} '
          'title=${title.left.toStringAsFixed(1)},${title.top.toStringAsFixed(1)} '
          '${title.width.toStringAsFixed(1)}x${title.height.toStringAsFixed(1)} '
          'scaler=${scaler.scale(10).toStringAsFixed(1)}/10 '
          'titleFont=${DefaultTextStyle.of(ctx).style.fontSize} '
          'defaultFamily=${DefaultTextStyle.of(ctx).style.fontFamily} '
          'defaultFallback=${DefaultTextStyle.of(ctx).style.fontFamilyFallback}');
    });
  }
}
