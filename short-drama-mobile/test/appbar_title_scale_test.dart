// The bar titles are not ellipsized, they are clamped.
//
// AppBar wraps its title in MediaQuery.withClampedTextScaling(1.34), so every
// title in the app laid out at 1.34x while the setting was 2.0x and the body on
// the same screen was at 2.0x - 40 of 40 cells, measured by the design lane.
// appBarTitle() re-asserts the scale read above the bar, inside it.
//
// The check is the ratio: the same string in the same theme, mounted once
// through appBarTitle and once bare, must lay out at 2.0x against 1.34x. The
// bare case is what the app did before, so the two cannot agree by accident.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:drama_now/widgets/app_bar_title.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/render_fonts.dart';

const _size = Size(360, 640);

/// The scale the paragraph laid out at, times ten, and its intrinsic ink width.
/// Measured before the next mount replaces the tree: the RenderParagraph from
/// an earlier pump is disposed as soon as the widget is rebuilt.
Future<(double, double)> _mount(
    WidgetTester t, String title, {required bool wrapped, double scale = 2.0}) async {
  t.view.physicalSize = _size;
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  await t.pumpWidget(MediaQuery(
    data: MediaQueryData(size: _size, textScaler: TextScaler.linear(scale)),
    child: MaterialApp(
      theme: AppTheme.darkTheme,
      locale: const Locale('zh'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => Scaffold(
          appBar: AppBar(
            title: wrapped
                ? appBarTitle(context, Text(title))
                : Text(title),
          ),
          body: const SizedBox(),
        ),
      ),
    ),
  ));
  await t.pump();
  final para = find.text(title).evaluate().first.renderObject as RenderParagraph;
  return (para.textScaler.scale(10), para.getMaxIntrinsicWidth(double.infinity));
}

void main() {
  setUpAll(loadRenderFonts);

  testWidgets('appBarTitle re-asserts the 2.0 scale inside the bar', (t) async {
    final (wrappedScale, wrappedInk) = await _mount(t, '声音', wrapped: true);
    final (bareScale, bareInk) = await _mount(t, '声音', wrapped: false);
    expect(wrappedScale, closeTo(20.0, 0.1),
        reason: 'the wrapped title lays out at ${wrappedScale / 10}x, not 2.0x');
    expect(bareScale, closeTo(13.4, 0.1),
        reason: 'the bare title lays out at ${bareScale / 10}x; if this is 2.0x '
            'the framework no longer clamps and this test proves nothing');

    expect(wrappedInk / bareInk, closeTo(2.0 / 1.34, 0.02),
        reason: 'wrapped ${wrappedInk.toStringAsFixed(1)} against bare '
            '${bareInk.toStringAsFixed(1)} is a ratio of '
            '${(wrappedInk / bareInk).toStringAsFixed(3)}, not the 1.49 the '
            'clamp accounts for');
  });

  testWidgets('at 100% the bar title is unchanged', (t) async {
    final (_, wrappedInk) = await _mount(t, '声音', wrapped: true, scale: 1.0);
    final (_, bareInk) = await _mount(t, '声音', wrapped: false, scale: 1.0);
    expect(wrappedInk, closeTo(bareInk, 0.1),
        reason: 'the helper changed the 100% layout, which it must not');
  });

  // The clamp existed to keep a title inside a fixed 56 dp bar. Re-asserting
  // the scale without giving the bar the room would trade a small title for a
  // cut one, so the height helper is checked against the widest titles in en,
  // where a 200% title needs up to 309 dp inside a 320 dp screen.
  for (final width in <double>[320, 360]) {
    testWidgets('the bar holds its title at 200% on a ${width.toInt()} screen',
        (t) async {
      for (final title in <String>[
        'Purchase History', // 297.1 dp needed at 2.0x
        'Arena \u00b7 Social', // 309.1
        'Recap \u00b7 Gallery', // 288.8
        'Notifications', // 221.5
      ]) {
        t.view.physicalSize = Size(width, 640);
        t.view.devicePixelRatio = 1.0;
        addTearDown(t.view.reset);
        late double barHeight;
        await t.pumpWidget(MediaQuery(
          data: MediaQueryData(
              size: Size(width, 640), textScaler: const TextScaler.linear(2.0)),
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Builder(
              builder: (context) {
                barHeight = appBarTitleHeight(context)!;
                return Scaffold(
                  appBar: AppBar(
                    toolbarHeight: barHeight,
                    leading: const BackButton(),
                    title: appBarTitle(context, Text(title)),
                  ),
                  body: const SizedBox(),
                );
              },
            ),
          ),
        ));
        await t.pump();
        expect(t.takeException(), isNull,
            reason: '"$title" threw while laying out its bar');
        final para =
            find.text(title).evaluate().first.renderObject as RenderParagraph;
        expect(barHeight, closeTo(128.0, 0.1),
            reason: 'the bar is ${barHeight.toStringAsFixed(1)} tall at 2.0x');
        expect(para.size.height, lessThanOrEqualTo(barHeight - 8),
            reason: '"$title" lays out ${para.size.height.toStringAsFixed(1)} '
                'tall in a ${barHeight.toStringAsFixed(1)} bar');
        expect(para.textScaler.scale(10), closeTo(20.0, 0.1),
            reason: '"$title" is still clamped');
      }
    });
  }
}
