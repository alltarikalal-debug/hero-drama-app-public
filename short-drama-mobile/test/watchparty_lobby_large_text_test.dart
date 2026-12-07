// Large-text regression for the watchparty lobby header.
//
// At 320 dp wide and 200% text the drama's name shared the row with the
// room-code button, got a 121.9 dp box and ellipsised. The name now takes the
// full row and wraps, and the code button stacks under it. At 100% nothing
// moves.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/watchparty/watchparty_lobby_screen.dart';
import 'package:drama_now/providers/app/user_provider.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sizer/sizer.dart';

import 'support/render_fonts.dart';

const _name = 'The Alpha Heir Returns';

void main() {
  setUpAll(loadRenderFonts);

  Future<void> mount(WidgetTester t, Size size, double scale, String loc) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1.0;
    late CharacterService chars;
    await t.runAsync(() async {
      chars = CharacterService();
      await chars.ready;
    });
    await t.pumpWidget(ProviderScope(
      child: MultiProvider(
        providers: [
          ChangeNotifierProvider<CharacterService>.value(value: chars),
          ChangeNotifierProvider(create: (_) => UserProvider()),
        ],
        child: Sizer(
          builder: (_, __, ___) => MediaQuery(
            data: MediaQueryData(size: size, textScaler: TextScaler.linear(scale)),
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              locale: Locale(loc),
              localizationsDelegates: const [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              supportedLocales: AppLocalizations.supportedLocales,
              home: const WatchPartyLobbyScreen(dramaTitle: _name),
            ),
          ),
        ),
      ),
    ));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
  }

  for (final width in const [320.0, 360.0]) {
    for (final loc in const ['en', 'zh']) {
      testWidgets('name whole at ${width.toInt()} @200% $loc', (t) async {
        await mount(t, Size(width, 640), 2.0, loc);
        final f = find.text(_name);
        expect(f, findsOneWidget);
        final ro = f.evaluate().first.renderObject;
        expect(ro, isA<RenderParagraph>());
        final p = ro as RenderParagraph;
        expect(p.didExceedMaxLines, isFalse,
            reason: 'the drama name ellipsised at $width @200% $loc');
        // Two lines are allowed; the code button gives up the row and stacks
        // under the name instead of squeezing it.
        final name = t.getRect(f.first);
        final code = t.getRect(find.byKey(const ValueKey('party-room-code')));
        expect(code.top, greaterThanOrEqualTo(name.bottom - 1),
            reason: 'the code button still shares the row at $width @200% $loc');
        expect(name.width, greaterThan(200),
            reason: 'the name did not get the row at $width @200% $loc');
      });

      testWidgets('100% unchanged at ${width.toInt()} $loc', (t) async {
        await mount(t, Size(width, 640), 1.0, loc);
        final f = find.text(_name);
        final p = f.evaluate().first.renderObject as RenderParagraph;
        expect(p.didExceedMaxLines, isFalse);
        final name = t.getRect(f.first);
        expect(name.height, lessThan(24),
            reason: 'the name wrapped at 100% at $width $loc');
        final code = t.getRect(find.byKey(const ValueKey('party-room-code')));
        expect(code.top, lessThan(name.bottom),
            reason: 'the header stopped sharing the row at 100% at $width $loc');
      });
    }
  }
}
