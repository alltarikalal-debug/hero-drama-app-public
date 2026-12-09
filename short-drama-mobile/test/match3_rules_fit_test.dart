import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/match3/match3_screen.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'support/render_fonts.dart';

ThemeData _theme() {
  final t = AppTheme.darkTheme;
  return t.copyWith(
    textTheme: t.textTheme
        .apply(fontFamily: 'Inter', fontFamilyFallback: const ['Noto Sans CJK SC']),
    primaryTextTheme: t.primaryTextTheme
        .apply(fontFamily: 'Inter', fontFamilyFallback: const ['Noto Sans CJK SC']),
  );
}

/// The rules under the board are the only explanation of the game, so a line
/// the box has no room for is a rule nobody can read - it used to be cut to
/// "swap a special to fi...". The layout gives the text a line allowance (3 at
/// 100%, ceil(3 x scale) capped at 9 at large text) and takes the height from
/// the board; this gate holds the other half of that bargain: the text must
/// never need more lines than it is allowed.
///
/// Chinese is the case to hold: it is the translation that can lay out longer
/// than the English on a 320 screen, and it is the one nobody had measured.
void main() {
  setUpAll(loadRenderFonts);
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  for (final code in const ['en', 'zh']) {
    for (final scale in const [1.0, 2.0]) {
      final tag = '${code.toUpperCase()} at ${(scale * 100).toInt()}%';
      testWidgets('match3 rules fit $tag', (t) async {
        final l = lookupAppLocalizations(Locale(code));
        t.view.physicalSize = const Size(320, 568);
        t.view.devicePixelRatio = 1.0;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        await t.pumpWidget(ProviderScope(
          child: Sizer(
            builder: (_, __, ___) => MaterialApp(
              theme: _theme(),
              locale: Locale(code),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              builder: (context, w) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: w!,
              ),
              home: const Scaffold(body: Match3Screen()),
            ),
          ),
        ));
        await t.pump(const Duration(milliseconds: 300));
        final f = find.text(l.match3HowToPlay);
        expect(f, findsOneWidget);
        final para = t.renderObject<RenderParagraph>(f);
        final box = t.getRect(f);
        // ignore: avoid_print
        print('M3FIT $tag box=${box.top.toStringAsFixed(1)}..${box.bottom.toStringAsFixed(1)} '
            'maxLines=${para.maxLines} didExceed=${para.didExceedMaxLines}');
        expect(para.didExceedMaxLines, isFalse,
            reason: 'the $code rules need more lines than the box allows at '
                '${(scale * 100).toInt()}% text on a 320 screen');
        expect(box.bottom, lessThanOrEqualTo(568.0),
            reason: 'the $code rules run past the bottom of the screen');
        expect(t.takeException(), isNull);
      });
    }
  }
}
