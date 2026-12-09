// The About block has to say which commit the running binary was built from,
// so a verifier can read it off the phone instead of trusting a file beside the
// artefact. The value is stamped at compile time (kBuildCommit, from
// --dart-define=BUILD_COMMIT), so nothing here fetches anything.
//
// Two properties: the line draws when there is a commit, and it is absent when
// there is not - a blank "Build commit " would be worse than no line at all.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/legal/legal_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

Widget host(Widget child, {String lang = 'en'}) => MaterialApp(
      locale: Locale(lang),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Sizer(builder: (context, _, __) => child),
    );

void main() {
  testWidgets('the About block prints the build commit', (t) async {
    await t.pumpWidget(host(const LicensesScreen(version: '1.1.17+43', commit: 'aed82948')));
    await t.pump(const Duration(milliseconds: 50));

    expect(find.text('Build commit aed82948'), findsOneWidget,
        reason: 'the installed file cannot be traced to a head without this');
    expect(find.byKey(const Key('about_build_commit')), findsOneWidget);
    // The version is still there beside it.
    expect(find.textContaining('1.1.17+43'), findsWidgets);
  });

  testWidgets('no commit, no line', (t) async {
    await t.pumpWidget(host(const LicensesScreen(version: '1.1.17+43', commit: '')));
    await t.pump(const Duration(milliseconds: 50));
    expect(find.byKey(const Key('about_build_commit')), findsNothing);
  });

  testWidgets('the line is localised', (t) async {
    await t.pumpWidget(host(
        const LicensesScreen(version: '1.1.17+43', commit: 'aed82948'),
        lang: 'zh'));
    await t.pump(const Duration(milliseconds: 50));
    expect(find.text('构建提交 aed82948'), findsOneWidget);
  });
}
