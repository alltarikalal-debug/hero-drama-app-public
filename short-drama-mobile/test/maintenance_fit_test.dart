// The maintenance screen is the one screen a user cannot leave, and at 200%
// text its copy ran past the fold: English stopped after "for maintenance."
// and Chinese stopped before 试！, with nothing on screen saying the text
// scrolls. A viewer read a complete-looking sentence and never learned there
// was another one.
//
// The decorative icon costs 120 px (a 92 px circle plus its 28 px gap), which
// is more than the line it pushes under. Above 1.5 text scale it is dropped,
// so the message and the one button fit without a scroll at 320x568. The
// scroll stays as the safety net for anything beyond 2.0.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/maintenance/maintenance_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _harness(Locale locale, double scale) => MaterialApp(
      theme: ThemeData.dark(useMaterial3: true),
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(size: const Size(320, 568), textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: const MaintenanceScreen(),
    );

Future<void> _mount(WidgetTester t, Locale locale, double scale) async {
  t.view.physicalSize = const Size(320, 568);
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  await t.pumpWidget(_harness(locale, scale));
  for (var i = 0; i < 4; i++) {
    await t.pump(const Duration(milliseconds: 100));
    t.takeException();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Diagnostic only, no assertions: prints what the screen actually measures so
  // the 472 px scroll extent in the two 2.0 cases can be explained rather than
  // guessed at. Removed once the number is understood.
  testWidgets('DIAG what the screen measures at 200% on 320x568', (t) async {
    await _mount(t, const Locale('en'), 2.0);
    final mq = t.widget<MediaQuery>(find.byType(MediaQuery).first).data;
    // ignore: avoid_print
    print('DIAG mediaquery size=${mq.size} scaler=${mq.textScaler.scale(10)}');
    final scroll = find.byType(SingleChildScrollView);
    // ignore: avoid_print
    print('DIAG scrolls found=${scroll.evaluate().length} '
        'scrollables=${find.byType(Scrollable).evaluate().length}');
    // ignore: avoid_print
    print('DIAG scroll rect=${t.getRect(scroll)}');
    // Which Scrollable did the finder resolve, and what does its viewport say?
    final scrollableFinder = find.descendant(
        of: scroll, matching: find.byType(Scrollable));
    for (final e in scrollableFinder.evaluate()) {
      final box = e.renderObject is RenderBox ? e.renderObject as RenderBox : null;
      // ignore: avoid_print
      print('DIAG scrollable ${e.widget.runtimeType} size=${box?.size} '
          'at=${box?.localToGlobal(Offset.zero)}');
    }
    final column = find.descendant(of: scroll, matching: find.byType(Column)).first;
    // ignore: avoid_print
    print('DIAG content column rect=${t.getRect(column)}');
    final texts = find.descendant(of: scroll, matching: find.byType(Text));
    for (final e in texts.evaluate()) {
      final r = t.getRect(find.byWidget(e.widget));
      final w = e.widget as Text;
      // ignore: avoid_print
      print('DIAG text "${(w.data ?? '').substring(0, (w.data ?? '').length.clamp(0, 24))}" rect=$r');
    }
    // What text is actually on the screen, and how big is its box?
    final messageFinder =
        find.descendant(of: scroll, matching: find.byType(Text));
    final lastText = messageFinder.evaluate().last.widget as Text;
    // ignore: avoid_print
    print('DIAG last text="${(lastText.data ?? '').substring(0, (lastText.data ?? '').length.clamp(0, 60))}" '
        'chars=${(lastText.data ?? '').length} '
        'rect=${t.getRect(find.byWidget(lastText))} '
        'fontSize=${lastText.style?.fontSize} height=${lastText.style?.height}');
    final retry = find.byKey(const ValueKey('maintenance-retry'));
    if (retry.evaluate().isNotEmpty) {
      // ignore: avoid_print
      print('DIAG retry rect=${t.getRect(retry)}');
    }
    final scrollable = find.descendant(
        of: scroll, matching: find.byType(Scrollable));
    final pos = t.state<ScrollableState>(scrollable).position;
    // ignore: avoid_print
    print('DIAG extent=${pos.maxScrollExtent} viewport=${pos.viewportDimension}');
  });

  testWidgets('the decorative icon stays at normal text', (t) async {
    await _mount(t, const Locale('en'), 1.0);
    expect(find.byIcon(Icons.build_circle_outlined), findsOneWidget,
        reason: 'the screen lost its icon at 1.0 text');
  });

  // The boundary, not a second idea: the icon is dropped above 1.5, so at
  // exactly 1.5 it is still there. Pinning this side catches the off-by-one
  // where the icon disappears at 1.6 while the copy still did not fit at 1.5.
  for (final locale in const [Locale('en'), Locale('zh')]) {
    testWidgets('at exactly 1.5 the icon stays and the copy still fits '
        '(${locale.languageCode})', (t) async {
      await _mount(t, locale, 1.5);

      expect(find.byIcon(Icons.build_circle_outlined), findsOneWidget,
          reason: 'the icon went at 1.5; it is supposed to go above 1.5');

      final scrollable = find.descendant(
          of: find.byType(SingleChildScrollView),
          matching: find.byType(Scrollable));
      final position = t.state<ScrollableState>(scrollable).position;
      expect(position.maxScrollExtent, 0,
          reason: 'at 1.5 the icon stays, so the copy has to still fit: it '
              'does not, which is the case where this would ship broken');

      final retryRect = t.getRect(find.byKey(const ValueKey('maintenance-retry')));
      expect(retryRect.bottom, lessThanOrEqualTo(568.5),
          reason: 'the retry button is below the fold at 1.5: $retryRect');
    });
  }

  for (final locale in const [Locale('en'), Locale('zh')]) {
    testWidgets('the whole message and the retry fit at 200% on 320x568 '
        '(${locale.languageCode})', (t) async {
      await _mount(t, locale, 2.0);

      expect(find.byIcon(Icons.build_circle_outlined), findsNothing,
          reason: 'the icon is still taking 120 px at 200% text');

      // Nothing left to scroll: the message is fully on screen, not just
      // reachable. This is the assertion the design lane's frame was about.
      final scrollable = find.descendant(
          of: find.byType(SingleChildScrollView),
          matching: find.byType(Scrollable));
      expect(scrollable, findsOneWidget,
          reason: 'the message is not inside a scroll view any more');
      final position = t.state<ScrollableState>(scrollable).position;
      expect(position.maxScrollExtent, 0,
          reason: 'the copy still needs a scroll at 200% text, so the last '
              'line is below the fold and nothing says so');

      // And the one action is on screen, not scrolled to.
      final retry = find.byKey(const ValueKey('maintenance-retry'));
      expect(retry, findsOneWidget, reason: 'the retry button is not mounted');
      final retryRect = t.getRect(retry);
      expect(retryRect.bottom, lessThanOrEqualTo(568.5),
          reason: 'the retry button is below the fold: $retryRect');
    });
  }
}
