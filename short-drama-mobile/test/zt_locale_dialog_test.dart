// Can ZT.code be stale in the real app? It is a static, written only by
// ZT.sync(context) inside main.dart's MaterialApp builder, so it is correct
// for anything built under that builder and suspect for anything built
// outside it: dialogs, bottom sheets, overlays, nested navigators.
//
// This proves or disproves it by painting, not by reading the code. The mount
// uses the app's own mechanism - the builder that calls ZT.sync - and never
// sets ZT.code by hand. The last case is the control: without that builder the
// same dialog paints English, which is the failure the design lane's harness
// hit and the reason this test can fail at all.
import 'package:drama_now/core/zt.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

const _zh = '中文文案';
const _en = 'English copy';

Widget _app({required bool withSync, required Locale locale}) => MaterialApp(
      locale: locale,
      supportedLocales: const [Locale('en'), Locale('zh')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: withSync
          ? (context, child) {
              ZT.sync(context);
              return child!;
            }
          : null,
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: Column(children: [
              ElevatedButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => AlertDialog(content: Text(zt(_zh, _en))),
                ),
                child: const Text('open dialog'),
              ),
              ElevatedButton(
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  builder: (_) => Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(zt(_zh, _en)),
                  ),
                ),
                child: const Text('open sheet'),
              ),
            ]),
          ),
        ),
      ),
    );

void main() {
  setUp(() => ZT.code = 'en');

  testWidgets('a dialog under zh paints Chinese', (t) async {
    await t.pumpWidget(_app(withSync: true, locale: const Locale('zh')));
    await t.pumpAndSettle();
    await t.tap(find.text('open dialog'));
    await t.pumpAndSettle();
    expect(find.text(_zh), findsOneWidget,
        reason: 'a dialog opened under a Chinese locale painted English: '
            'ZT.code was ${ZT.code}');
  });

  testWidgets('a bottom sheet under zh paints Chinese', (t) async {
    await t.pumpWidget(_app(withSync: true, locale: const Locale('zh')));
    await t.pumpAndSettle();
    await t.tap(find.text('open sheet'));
    await t.pumpAndSettle();
    expect(find.text(_zh), findsOneWidget,
        reason: 'a bottom sheet under a Chinese locale painted English: '
            'ZT.code was ${ZT.code}');
  });

  testWidgets('control: without the builder the same dialog paints English',
      (t) async {
    await t.pumpWidget(_app(withSync: false, locale: const Locale('zh')));
    await t.pumpAndSettle();
    await t.tap(find.text('open dialog'));
    await t.pumpAndSettle();
    expect(find.text(_en), findsOneWidget,
        reason: 'the control did not reproduce the harness failure, so this '
            'test cannot tell the two states apart');
  });
}
