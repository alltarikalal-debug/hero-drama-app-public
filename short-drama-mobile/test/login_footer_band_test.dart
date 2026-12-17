import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/auth/login_screen.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// D44: at 200% the pinned guest footer covered the recovery link.
///
/// The measurement is the ink of "Forgot Password?" against the footer's own
/// top edge, at the two 320-wide surfaces. Both are painted rects, so a
/// FittedBox or a transform cannot make this pass by shrinking the text.
void main() {
  for (final size in const [Size(320, 640), Size(320, 568)]) {
    testWidgets(
        'login ${size.width.toInt()}x${size.height.toInt()}: the recovery link '
        'is not under the guest footer at 200%', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1.0;
      await t.pumpWidget(ProviderScope(
        child: MediaQuery(
          data: MediaQueryData(
              size: size, textScaler: const TextScaler.linear(2.0)),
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
            supportedLocales: AppLocalizations.supportedLocales,
            home: const LoginScreen(),
          ),
        ),
      ));
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }

      final guest = t.getRect(find.byKey(const Key('auth_guest_button')));
      // The way in without an account must stay on screen: it is pinned, not
      // scrolled to.
      expect(guest.top, greaterThanOrEqualTo(0));
      expect(guest.bottom, lessThanOrEqualTo(size.height + 0.5),
          reason: 'the guest button is off the screen at 200%');

      // The footer's opaque surface is the Container that holds the button.
      final footer = t.getRect(find
          .ancestor(
            of: find.byKey(const Key('auth_guest_button')),
            matching: find.byType(Container),
          )
          .first);

      RenderParagraph? link;
      for (final ro in t.allRenderObjects.whereType<RenderParagraph>()) {
        if (ro.hasSize &&
            ro.text.toPlainText().toLowerCase().contains('forgot')) {
          link = ro;
          break;
        }
      }
      expect(link, isNotNull, reason: 'no recovery link on the login screen');
      var local = Offset.zero & link!.size;
      final boxes = link.getBoxesForSelection(TextSelection(
          baseOffset: 0, extentOffset: link.text.toPlainText().length));
      if (boxes.isNotEmpty) {
        local = boxes.first.toRect();
        for (final b in boxes.skip(1)) {
          local = local.expandToInclude(b.toRect());
        }
      }
      final ink = MatrixUtils.transformRect(link.getTransformTo(null), local);
      expect(ink.bottom, lessThanOrEqualTo(footer.top + 0.5),
          reason: 'the recovery link is painted under the guest footer: ink '
              'bottom ${ink.bottom.toStringAsFixed(1)} against footer top '
              '${footer.top.toStringAsFixed(1)}');
    });
  }
}
