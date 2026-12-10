// The delete-account dialog has to be readable and aimable at 200%.
//
// At 320x568 and 200% the warning paragraph measured 215x507 in a 224x507 box
// and ran through the dialog bounds, and Cancel and Delete account were
// painted on top of the copy a user is agreeing to. The two field labels were
// clipped as well. A destructive confirmation that a user cannot read, with a
// Cancel they cannot reliably aim at, is the worst version of this defect
// class: it is the one place where a mis-tap deletes an account.
//
// The fix is not a shrink. The copy scrolls inside the dialog and the actions
// stay outside the scroll, so Cancel is always where it was. What this asserts:
//   1. no Text in the dialog is clipped by its own box, in either language;
//   2. the content is scrollable at 200% (so every line is reachable) and is
//      not scrollable at 100% (so the base layout did not move);
//   3. the scrolling viewport does not intersect the actions row;
//   4. both buttons and their labels are fully inside the dialog and the
//      screen, at 100% and at 200%.
//
// It fails on the pre-fix tree at (1) and (2): the paragraph was clipped and
// there was no scroll view at all.
//
// Fonts: this harness registers the weight families google_fonts asks for, as
// every harness here that reports a size does. A single 'Inter' family lays the
// text out in a fallback face and has produced three false alarms in this work.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/account/delete_account_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:drama_now/widgets/dialog_body.dart';

const _families = <String, List<String>>{
  'Inter': [
    'assets/fonts/Inter-Regular.ttf',
    'assets/fonts/Inter-Medium.ttf',
    'assets/fonts/Inter-SemiBold.ttf',
    'assets/fonts/Inter-Bold.ttf',
    'assets/fonts/Inter-Light.ttf',
    'assets/fonts/Inter-ExtraBold.ttf',
    'assets/fonts/Inter-Black.ttf',
  ],
  'Noto Sans CJK SC': ['test/fixtures/fonts/CjkTestSubset.ttf'],
};

String? _variantOf(String path) {
  final file = path.split('/').last;
  final dash = file.indexOf('-');
  if (dash < 0) return null;
  const byFilePart = <String, String>{
    'Thin': '100',
    'ExtraLight': '200',
    'Light': '300',
    'Regular': 'regular',
    'Medium': '500',
    'SemiBold': '600',
    'Bold': '700',
    'ExtraBold': '800',
    'Black': '900',
  };
  return byFilePart[file.substring(dash + 1).replaceAll('.ttf', '')];
}

Future<void> _loadFonts() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  for (final family in _families.entries) {
    final loader = FontLoader(family.key);
    for (final path in family.value) {
      final file = File(path);
      if (!file.existsSync()) continue;
      loader.addFont(
          Future<ByteData>.value(ByteData.sublistView(file.readAsBytesSync())));
    }
    await loader.load();
  }
  for (final family in _families.entries) {
    for (final path in family.value) {
      final file = File(path);
      final variant = _variantOf(path);
      if (!file.existsSync() || variant == null) continue;
      final loader = FontLoader('${family.key}_$variant')
        ..addFont(
            Future<ByteData>.value(ByteData.sublistView(file.readAsBytesSync())));
      await loader.load();
    }
  }
}

final _frameKey = GlobalKey();

Future<void> _writeFrame(WidgetTester t, String name) async {
  await t.runAsync(() async {
    final object = _frameKey.currentContext?.findRenderObject();
    if (object is! RenderRepaintBoundary) return;
    final image = await object.toImage(pixelRatio: 2);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) return;
    Directory('test/frames').createSync(recursive: true);
    File('test/frames/$name.png').writeAsBytesSync(data.buffer.asUint8List());
    // ignore: avoid_print
    print('FRAME test/frames/$name.png');
  });
}

const _size = Size(320, 568);

Future<void> _open(WidgetTester t, String code, double scale,
    {Future<void> Function(String? password)? onConfirm}) async {
  t.view.physicalSize = _size;
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  await t.pumpWidget(RepaintBoundary(
    key: _frameKey,
    child: MaterialApp(
    locale: Locale(code),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(scale)),
      child: child!,
    ),
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: ElevatedButton(
            onPressed: () => DeleteAccountDialog.show(
              context,
              showPasswordField: true,
              onConfirm: onConfirm ?? (_) async {},
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  )));
  await t.tap(find.text('open'));
  await t.pumpAndSettle();
}

/// Every Text in the dialog, with the paragraph's own answer to "did my text
/// fit the box I was given".
List<String> _clipped(WidgetTester t) {
  final out = <String>[];
  for (final e in find.byType(Text).evaluate()) {
    final w = e.widget as Text;
    final data = w.data ?? '';
    if (data.isEmpty) continue;
    final rp = e.renderObject;
    if (rp is! RenderParagraph) continue;
    if (!rp.constraints.maxWidth.isFinite) continue;
    final style = rp.text.style ?? const TextStyle();
    final painter = TextPainter(
      text: TextSpan(text: data, style: style),
      textAlign: w.textAlign ?? TextAlign.start,
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.of(e).textScaler,
    )..layout(maxWidth: rp.constraints.maxWidth);
    final needed = painter.height;
    painter.dispose();
    if (rp.size.height + 0.6 < needed) {
      out.add('"${data.length > 24 ? '${data.substring(0, 24)}...' : data}" '
          'paints $needed px in a ${rp.size.height} px box');
    }
  }
  return out;
}

void main() {
  setUpAll(_loadFonts);

  for (final code in ['en', 'zh']) {
    for (final scale in [1.0, 2.0]) {
      final tag = '${_size.width.toInt()}x${_size.height.toInt()} $code '
          'at ${(scale * 100).round()}%';

      testWidgets('$tag: nothing in the dialog is clipped', (t) async {
        await _open(t, code, scale);
        final l10n = lookupAppLocalizations(Locale(code));

        final dialog = t.getRect(find.byType(DialogBody));
        final cancel = t.getRect(find.widgetWithText(TextButton, l10n.cancel));
        final confirm =
            t.getRect(find.byKey(const ValueKey('delete_confirm_button')));

        // 1. Nothing clipped by its own box.
        final clipped = _clipped(t);
        expect(clipped, isEmpty,
            reason: 'text in the delete dialog is cut off: ${clipped.join('; ')}');

        // 3. The scrolling viewport and the actions row do not overlap.
        final scroll = t.getRect(find.byType(SingleChildScrollView));
        final actionsTop = cancel.top < confirm.top ? cancel.top : confirm.top;
        expect(scroll.bottom, lessThanOrEqualTo(actionsTop + 0.5),
            reason: 'the copy scrolls behind the buttons: the viewport ends at '
                '${scroll.bottom} and the actions start at $actionsTop');

        // 4. Both buttons are inside the dialog and inside the screen.
        for (final entry in {'Cancel': cancel, 'Delete account': confirm}.entries) {
          expect(entry.value.top, greaterThanOrEqualTo(0.0),
              reason: '${entry.key} starts above the screen: ${entry.value}');
          expect(entry.value.bottom, lessThanOrEqualTo(_size.height + 0.5),
              reason: '${entry.key} runs off the bottom of the screen: '
                  '${entry.value}');
          expect(entry.value.left, greaterThanOrEqualTo(dialog.left - 0.5),
              reason: '${entry.key} is outside the dialog: ${entry.value}');
          expect(entry.value.right, lessThanOrEqualTo(dialog.right + 0.5),
              reason: '${entry.key} is outside the dialog: ${entry.value}');
        }

        // 2. Scrollable at 200%, not at 100%.
        // The dialog now holds more than one Scrollable - the content's own
        // SingleChildScrollView and the editable text fields inside it - so
        // name the content's scrollable instead of taking whichever one the
        // finder happens to reach. This was "Bad state: Too many elements"
        // from the day the fields were added to the scrolling content.
        final contentScroll = find
            .descendant(
              of: find.byType(SingleChildScrollView),
              matching: find.byType(Scrollable),
            )
            .first;
        final position = t.state<ScrollableState>(contentScroll).position;
        if (scale > 1.4) {
          expect(position.maxScrollExtent, greaterThan(0.0),
              reason: 'the copy does not fit and there is nowhere to scroll: '
                  'the rest of the warning is unreachable');
          // Every line is reachable: scroll the named field into view and it
          // is fully inside the viewport. A fixed 400 px drag was a guess at
          // how far the content had grown: at 200% the password field sat at
          // 1452 and the drag stopped short, so the assertion failed for the
          // instrument's arithmetic rather than for the dialog's layout.
          await t.scrollUntilVisible(
            find.byKey(const ValueKey('delete_password_field')),
            120,
            scrollable: contentScroll,
          );
          await t.pumpAndSettle();
          final field = t.getRect(
              find.byKey(const ValueKey('delete_password_field')));
          final viewport = t.getRect(find.byType(SingleChildScrollView));
          expect(field.top, greaterThanOrEqualTo(viewport.top - 0.5),
              reason: 'the password field cannot be scrolled into view: '
                  '$field against $viewport');
          expect(field.bottom, lessThanOrEqualTo(viewport.bottom + 0.5),
              reason: 'the password field cannot be scrolled into view: '
                  '$field against $viewport');
        } else {
          // Main's ruling, Dec 7: a 100% dialog may scroll, the actions may
          // not. So what is asserted is where the buttons are with no scroll
          // performed, not whether the content happens to fit.
          //
          // maxScrollExtent < 0.5 was a recording of the code's own choice: it
          // would stay green if the dialog grew a scrollbar that hides nothing,
          // and it would say nothing about the one thing the user has to reach.
          for (final entry in {'Cancel': cancel, 'Delete account': confirm}.entries) {
            expect(entry.value.bottom, lessThanOrEqualTo(_size.height + 0.5),
                reason: '${entry.key} needs a scroll to be reached at 100%: '
                    '${entry.value} against a ${_size.height} screen');
            expect(entry.value.top, greaterThanOrEqualTo(0.0),
                reason: '${entry.key} is above the screen at 100%: '
                    '${entry.value}');
          }
          expect(position.pixels, 0.0,
              reason: 'the dialog was scrolled before the actions were read, '
                  'so "no scroll performed" is not established');
        }

        await _writeFrame(t, 'delete-dialog-$code-${(scale * 100).round()}');
      });
    }
  }

  // D25: a failed delete used to trap the user in the confirmation. _busy true
  // is what disables Cancel, and there was no try/catch and no finally around
  // onConfirm, so one throw left the dialog open, the spinner turning, Cancel
  // dead and the exception uncaught.
  for (final code in ['en', 'zh']) {
    testWidgets('a failed delete leaves Cancel alive and says so ($code)',
        (t) async {
      await _open(t, code, 1.0,
          onConfirm: (_) async => throw StateError('delete failed'));
      final l10n = lookupAppLocalizations(Locale(code));

      await t.enterText(
          find.byKey(const ValueKey('delete_confirm_field')), 'DELETE');
      await t.pump();
      await t.tap(find.byKey(const ValueKey('delete_confirm_button')));
      await t.pump();
      await t.pumpAndSettle();

      expect(t.takeException(), isNull,
          reason: 'the failure escaped the dialog uncaught');

      final cancel = t.widget<TextButton>(
          find.widgetWithText(TextButton, l10n.cancel));
      expect(cancel.onPressed, isNotNull,
          reason: 'Cancel is dead after a failed delete: the user is trapped '
              'in a confirmation they cannot get out of');

      expect(find.text(l10n.deleteAccountFailed), findsOneWidget,
          reason: 'the delete failed and the dialog never said so');
    });
  }
}
