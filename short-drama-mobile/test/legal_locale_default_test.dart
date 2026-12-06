// Item 103: the legal documents opened in English under a Chinese screen.
//
// The app bar said 服务条款, the effective-date line said 生效日期, the toggle sat
// in the corner, and the body a viewer is asked to accept was English. The
// Chinese text existed and the toggle worked, so nothing was missing: the
// document simply did not default to the app locale.
//
// The test mounts the terms screen in a Chinese app and asserts the FIRST
// painted body is Chinese - no tap, no toggle - because a fix without that
// assertion is one refactor away from coming back. It then checks the toggle
// is still an override and survives a rebuild, so "defaults to Chinese" never
// turns into "cannot be read in English".
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/legal/legal_screens.dart';

// A Chinese-vs-English check has to look for something only one language
// writes. Testing for "any CJK character" is not enough: the English document
// carries the company's Chinese name, so it matches too.
bool _isChinese(String body) =>
    body.contains('服务条款') && !body.contains('Terms of Service');

Widget _app(Locale locale, Widget home) => MaterialApp(
      locale: locale,
      supportedLocales: const [Locale('en'), Locale('zh')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: home,
    );

String _body(WidgetTester t) =>
    t.widget<SelectableText>(find.byType(SelectableText).first).data ?? '';

void main() {
  testWidgets('a Chinese app opens the Chinese terms without a tap', (t) async {
    await t.pumpWidget(_app(const Locale('zh'), const TermsOfServiceScreen()));
    await t.pump();
    expect(_isChinese(_body(t)), isTrue,
        reason: 'the first painted body must be Chinese in a Chinese app');
    expect(find.byKey(const Key('legal_lang_toggle')), findsOneWidget);
    expect(find.text('EN'), findsOneWidget);
  });

  testWidgets('the toggle overrides the locale and survives a rebuild',
      (t) async {
    await t.pumpWidget(_app(const Locale('zh'), const TermsOfServiceScreen()));
    await t.pump();
    await t.tap(find.byKey(const Key('legal_lang_toggle')));
    await t.pump();
    expect(_isChinese(_body(t)), isFalse,
        reason: 'after the tap the body must be the English document');
    expect(find.text('中文'), findsOneWidget,
        reason: 'the toggle offers Chinese once the body is English');
    await t.pumpWidget(_app(const Locale('zh'), const TermsOfServiceScreen()));
    await t.pump();
    expect(_isChinese(_body(t)), isFalse,
        reason: 'the explicit choice must survive a rebuild');
  });

  testWidgets('an English app still opens the English terms', (t) async {
    await t.pumpWidget(_app(const Locale('en'), const TermsOfServiceScreen()));
    await t.pump();
    expect(_isChinese(_body(t)), isFalse,
        reason: 'an English app must not be handed the Chinese document');
    expect(find.text('中文'), findsOneWidget);
  });
}
