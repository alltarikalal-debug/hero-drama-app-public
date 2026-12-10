// D49: at 200% text scale the like count under the heart split across two
// lines ("No" over "likes"). The box it sits in was 18.w wide with the count
// clamped to two lines, so at 320 dp the count got 57.6 dp and needed 98.2 in
// English and 76.2 in Chinese. The box is now a floor with no ceiling: the
// count lays out on one line and the caption beside it takes the slack.
//
// This is the D49 test, and it fails on the box as it was: with the same
// ConstrainedBox given maxWidth: 18.w, the count lays out on two lines.
//
// The feed is loaded through the bundled mock. The first page does not resolve
// inside fake-async on its own, so the retry is driven the way
// shorts_loading_state_test drives it: runAsync for the real event loop, pump
// for the frame, alternating.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/drama/shorts_content.dart';
import 'package:drama_now/services/api/mock_api.dart';
import 'package:drama_now/theme/app_theme.dart';

const Size _viewport = Size(320, 568);

Future<void> _mountFeed(WidgetTester t, {double scale = 2.0}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  await MockApi.instance.ensureLoaded();
  ShortsContent.firstLoadLimit = const Duration(seconds: 12);
  addTearDown(() => ShortsContent.firstLoadLimit = const Duration(seconds: 12));

  t.view.physicalSize = _viewport;
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);

  await t.pumpWidget(ProviderScope(
    child: Sizer(
      builder: (_, __, ___) => MediaQuery(
        data: MediaQueryData(
          size: _viewport,
          textScaler: TextScaler.linear(scale),
        ),
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: ThemeMode.dark,
          locale: const Locale('en'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          home: const Scaffold(body: ShortsContent()),
        ),
      ),
    ),
  ));
  await t.pump();
  await t.pump(const Duration(milliseconds: 50));

  // A first page that has not landed offers a retry; driving it is what makes
  // the feed arrive under fake-async.
  final retry = find.byKey(const ValueKey('network_retry_button'));
  if (retry.evaluate().isNotEmpty) {
    await t.tap(retry);
  }
  for (var i = 0; i < 20; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await t.pump(const Duration(milliseconds: 40));
  }
}

void main() {
  testWidgets('the like count holds one line at 200% in a 320 dp viewport',
      (t) async {
    await _mountFeed(t);

    final count = find.byKey(const ValueKey('short-like-count'));
    expect(count, findsOneWidget,
        reason: 'the feed did not render an action rail, so this measures '
            'nothing (check the retry drive, not the layout)');

    final para = t.renderObject<RenderParagraph>(count);
    final scaler = MediaQuery.textScalerOf(t.element(count));

    // What the string needs on one line, measured in the paragraph's own span,
    // scale and direction with no width bound.
    final oneLine = TextPainter(
      text: para.text,
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    addTearDown(oneLine.dispose);

    final given = para.size;
    // ignore: avoid_print
    print('D49 rail count: given ${given.width.toStringAsFixed(1)}x'
        '${given.height.toStringAsFixed(1)}, one line needs '
        '${oneLine.width.toStringAsFixed(1)}x'
        '${oneLine.height.toStringAsFixed(1)}');

    expect(given.width + 0.5, greaterThanOrEqualTo(oneLine.width),
        reason: 'D49: the like count needs '
            '${oneLine.width.toStringAsFixed(1)} dp on one line and was given '
            '${given.width.toStringAsFixed(1)} dp at 200% text scale, so it '
            'wraps; the caption beside it has the slack');
    expect(given.height, lessThanOrEqualTo(oneLine.height + 0.5),
        reason: 'D49: the count laid out on more than one line '
            '(${given.height.toStringAsFixed(1)} dp against one line\'s '
            '${oneLine.height.toStringAsFixed(1)} dp)');
    expect(given.width, greaterThanOrEqualTo(0.18 * _viewport.width - 0.5),
        reason: 'the rail floor stopped applying');

    t.takeException();
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 30));
  });
}
