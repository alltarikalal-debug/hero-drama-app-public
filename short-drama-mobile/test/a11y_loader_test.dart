// Accessibility for the app-wide spinner: it used to announce the bare
// character 福 to a screen reader, in every locale, on every pull-to-refresh,
// every remote image, and the discover and search loading states. The ring
// announces itself now and the glyph is excluded from semantics.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/widgets/glyph_loader.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

Widget host(Widget child, {Locale locale = const Locale('en')}) {
  return MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: Center(child: child)),
  );
}

/// Every label a screen reader would read from the tree.
List<String> spokenLabels(WidgetTester tester) {
  final labels = <String>[];
  void walk(SemanticsNode node) {
    if (node.label.isNotEmpty) labels.add(node.label);
    if (node.value.isNotEmpty) labels.add(node.value);
    node.visitChildren((child) {
      walk(child);
      return true;
    });
  }

  walk(tester.binding.pipelineOwner.semanticsOwner!.rootSemanticsNode!);
  return labels;
}

void main() {

  testWidgets('the spinner announces Loading, not the 福 glyph',
      (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(host(const GlyphLoader()));
    await tester.pump(const Duration(milliseconds: 20));

    final node = tester.getSemantics(find.byKey(const Key('glyph_loader')));
    expect(node.label, 'Loading');
    expect(node.hasFlag(SemanticsFlag.isLiveRegion), isTrue,
        reason: 'a loading state has to be announced when it appears');
    // The glyph is decoration: no screen reader should ever read it.
    expect(spokenLabels(tester), isNot(contains('福')));

    // The visual is unchanged - this was a semantics-only fix.
    expect(find.text('福'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('the spinner speaks the app language', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(host(const GlyphLoader(), locale: const Locale('zh')));
    await tester.pump(const Duration(milliseconds: 20));

    final node = tester.getSemantics(find.byKey(const Key('glyph_loader')));
    expect(node.label, '正在加载');
    expect(node.label, isNot('Loading'),
        reason: 'a Chinese-locale screen reader must not be handed English');
    handle.dispose();
  });
}
