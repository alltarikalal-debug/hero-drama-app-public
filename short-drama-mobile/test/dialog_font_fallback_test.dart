// A dialog's title and body are the only text in the theme that dropped the
// app's font chain.
//
// app_theme.dart built dialogTheme's titleTextStyle and contentTextStyle as bare
// GoogleFonts.inter(...), while every other surface goes through AppType, which
// appends AppType.fallback. On a device that meant Chinese dialog text rendered
// in whatever face the platform picked, in a Chinese-market app, while the
// screen behind the dialog used the app's own stack. typography.dart documents
// the same failure for the ad close chip.
//
// The theme is what regressed, so the theme is what is asserted. A rendered case
// follows it to prove the styles are actually inherited by a plain AlertDialog,
// because a non-empty fallback on the theme is only useful if the dialog takes
// it.
import 'package:drama_now/theme/app_theme.dart';
import 'package:drama_now/theme/typography.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the dialog theme carries the app fallback chain', () {
    final dialog = AppTheme.darkTheme.dialogTheme;
    expect(dialog.titleTextStyle, isNotNull,
        reason: 'the theme sets a dialog title style; it must also name the '
            'fallback chain');
    expect(dialog.contentTextStyle, isNotNull);
    expect(dialog.titleTextStyle!.fontFamilyFallback, isNotEmpty,
        reason: 'a Chinese dialog title would fall back to the platform face');
    expect(dialog.contentTextStyle!.fontFamilyFallback, isNotEmpty,
        reason: 'a Chinese dialog body would fall back to the platform face');
    expect(dialog.titleTextStyle!.fontFamilyFallback, AppType.fallback);
    expect(dialog.contentTextStyle!.fontFamilyFallback, AppType.fallback);
  });

  testWidgets('a plain AlertDialog in Chinese inherits that chain', (t) async {
    const title = '金币不足';
    const body = '这一集需要 400 金币，你的余额不够。';
    await t.pumpWidget(MaterialApp(
      theme: AppTheme.darkTheme,
      home: const Scaffold(
        body: Center(
          child: AlertDialog(
            title: Text(title),
            content: Text(body),
          ),
        ),
      ),
    ));
    await t.pump();

    List<String> fallbacksOf(String needle) {
      final found = <String>[];
      for (final element in find.byType(RichText).evaluate()) {
        final rich = element.widget as RichText;
        final text = rich.text.toPlainText();
        if (!text.contains(needle)) continue;
        final style = rich.text.style;
        if (style?.fontFamilyFallback != null) {
          found.addAll(style!.fontFamilyFallback!);
        }
      }
      return found;
    }

    final titleFallback = fallbacksOf('金币不足');
    final bodyFallback = fallbacksOf('这一集需要');
    // ignore: avoid_print
    print('DIALOG FALLBACK title=$titleFallback body=$bodyFallback');
    expect(titleFallback, isNotEmpty,
        reason: 'the dialog title rendered without a fallback chain');
    expect(bodyFallback, isNotEmpty,
        reason: 'the dialog body rendered without a fallback chain');
    expect(titleFallback, containsAll(AppType.fallback),
        reason: 'the title fell back to a face the app did not choose');
  });
}
