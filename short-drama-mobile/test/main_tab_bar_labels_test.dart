// The six tab labels at large text: words, not DIS... / SH... / RE...
//
// main_tab_bar.dart drew every label on one ellipsised line inside a fixed
// column. At 200% the label paints at 20 px in a 53 dp column on a 320 phone,
// so the navigation read DIS... SH... RE... MY... PR... GA... - the labels
// are the navigation and they have to stay words.
//
// This mounts the real bar in the shape the shell mounts it (a Column with an
// Expanded above it, so the bar's growth has somewhere to come from) and asks,
// for every label, the question the finding asked: did the label take more
// lines than it was given, and was it painted in the box it sits in?
//
// The detector is a TextPainter built from the paragraph's own inputs - its
// merged style, the ambient textScaler, its maxLines, softWrap, ellipsis and
// textAlign - laid out at the width the paragraph was given. That is the same
// layout call the widget made, so didExceedMaxLines is the widget's own answer
// rather than a proxy for it. A control renders the pre-fix cell (one
// ellipsised line, no slot, no wrap) at the same size and must report the
// ellipsis: an instrument that stops seeing the defect fails here instead of
// passing quietly.
//
// Rule since the pin came out (Main, Dec 9): at 200% the bar follows the phone
// only up to 1.3 (kTabBarMaxTextScale), keeps its height, and every label is
// one whole line. A device at font_scale 2.0 painted DISC/OVER, SHOR/TS,
// REWA/RDS, PROFI/LE, GAME/S, and this file's old assertions (did the label
// fit the lines it was given) could not see it. The 200% test now also asks
// the survey's word-break question of the bar, and holds the bar's height to
// its 100% height.
//
// Frames of the bar go to test/frames/ and are uploaded by the suite job, so a
// fix can be shown as a picture and not only as numbers.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/providers/app/locale_provider.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:drama_now/widgets/main_tab_bar.dart';
import 'package:drama_now/widgets/main_tab_bar_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'support/ink_survey.dart';

/// The families the app declares in pubspec.yaml, and the same list the 200%
/// survey registers: google_fonts names each weight as its own family, so
/// GoogleFonts.inter(fontWeight: w500) asks the engine for 'Inter_500'. The
/// theme gives the label its family, so a harness that registers only 'Inter'
/// measures a fallback face with different metrics. Registering both is what
/// makes these numbers the app's numbers.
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
  'Cinzel': ['assets/fonts/Cinzel-Regular.ttf', 'assets/fonts/Cinzel-Bold.ttf'],
  // The app bundles no CJK face; the audit's subset stands in for the system
  // one, so the Chinese frames are real words and not notdef boxes.
  'Noto Sans CJK SC': ['test/fixtures/fonts/CjkTestSubset.ttf'],
};

String? _variantOf(String path) {
  final file = path.split('/').last;
  final dash = file.indexOf('-');
  if (dash < 0) return null;
  final part = file.substring(dash + 1).replaceAll('.ttf', '');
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
  return byFilePart[part];
}

String? _sdkFile(String relative) {
  var dir = File(Platform.resolvedExecutable).parent;
  for (var i = 0; i < 8; i++) {
    final candidate = File('${dir.path}/$relative');
    if (candidate.existsSync()) return candidate.path;
    if (dir.parent.path == dir.path) break;
    dir = dir.parent;
  }
  return null;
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
  final icons =
      _sdkFile('bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (icons != null) {
    final loader = FontLoader('MaterialIcons')
      ..addFont(
          Future<ByteData>.value(ByteData.sublistView(File(icons).readAsBytesSync())));
    await loader.load();
  }
}

void _log(String line) {
  // ignore: avoid_print
  print(line);
}

/// One label, measured.
class _Label {
  _Label({
    required this.text,
    required this.maxLines,
    required this.softWrap,
    required this.styleHeight,
    required this.widgetHeight,
    required this.lines,
    required this.exceeded,
    required this.rect,
    required this.paintedHeight,
    required this.neededHeight,
    required this.fontSize,
    required this.columnWidth,
  });

  final String text;
  final int? maxLines;
  final bool? softWrap;
  /// Line height on the style the paragraph resolved to, which merges in the
  /// ambient DefaultTextStyle. It is never null in this app (the ambient sets
  /// 1.43), so it cannot answer "did the widget set a line height".
  final double? styleHeight;

  /// Line height on the style the Text widget was handed. This is the one that
  /// answers whether the bar changed its own line box.
  final double? widgetHeight;
  final int lines;
  final bool exceeded;
  final Rect rect;
  final double paintedHeight;
  final double neededHeight;
  final double fontSize;
  final double columnWidth;

  @override
  String toString() => '$text fs=${fontSize.toStringAsFixed(2)} '
      'col=${columnWidth.toStringAsFixed(1)} '
      'maxLines=$maxLines wrap=$softWrap '
      'lines=$lines ellipsised=$exceeded '
      'rect=${rect.left.toStringAsFixed(1)},${rect.top.toStringAsFixed(1)} '
      '${rect.width.toStringAsFixed(1)}x${rect.height.toStringAsFixed(1)} '
      'painted=${paintedHeight.toStringAsFixed(1)} '
      'needs=${neededHeight.toStringAsFixed(1)}';
}

/// Every label under [of], measured, in tree order.
List<_Label> _labels(WidgetTester t, List<String> expected,
    {required Finder of}) {
  final out = <_Label>[];
  for (final e in find
      .descendant(of: of, matching: find.byType(Text))
      .evaluate()) {
    final w = e.widget as Text;
    // The scaler the label's own context gives it. The bar caps the phone's
    // scale at 1.3 for its labels, so the Scaffold's 2.0 is not the number the
    // paragraph was laid out with; measuring with it called every label
    // ellipsised (CI run 48283464927) and measured a different layout than the
    // one painted. This is the file's own rule: the paragraph's inputs.
    final scaler = MediaQuery.textScalerOf(e);
    final data = w.data ?? '';
    if (!expected.contains(data)) continue;
    final finder = find.byWidget(w);
    final rp = t.renderObject<RenderParagraph>(finder);
    final style = rp.text.style ?? const TextStyle();
    final painter = TextPainter(
      text: TextSpan(text: data, style: style),
      textAlign: w.textAlign ?? TextAlign.start,
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: w.maxLines,
      ellipsis: w.overflow == TextOverflow.ellipsis ? '\u2026' : null,
      // TextPainter has no softWrap: with maxLines set, a Text that does not
      // wrap and a painter with maxLines 1 truncate the same string the same
      // way, which is the comparison this makes.
    )..layout(maxWidth: rp.constraints.maxWidth);
    out.add(_Label(
      text: data,
      maxLines: w.maxLines,
      softWrap: w.softWrap,
      styleHeight: style.height,
      widgetHeight: w.style?.height,
      // Line metrics come from the painter, not from RenderParagraph.
      lines: painter.computeLineMetrics().length,
      exceeded: painter.didExceedMaxLines,
      rect: t.getRect(finder),
      paintedHeight: rp.size.height,
      neededHeight: painter.height,
      fontSize: style.fontSize ?? 0,
      columnWidth: rp.constraints.maxWidth,
    ));
  }
  return out;
}

/// The label cell exactly as d1fa732 had it: one ellipsised line, no slot and
/// no wrap. This is the positive control. If it stops reporting an ellipsis at
/// 200%, the instrument has stopped seeing the defect the finding was about
/// and every green result in this file is worthless.
class _OldBar extends StatelessWidget {
  const _OldBar({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context) ??
        lookupAppLocalizations(const Locale('en'));
    final labels = [
      l10n.tabDiscover,
      l10n.tabShorts,
      l10n.tabRewards,
      l10n.tabMyList,
      l10n.tabProfile,
      l10n.tabGames,
    ];
    return Container(
      color: isDark ? const Color(0xFF000000) : AppTheme.surfaceLight,
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).padding.bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: 7.h),
        child: Row(
          children: List.generate(labels.length, (index) {
            return Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // The icon is 22 in both trees; only its size matters to the
                  // label's column width.
                  const SizedBox(width: 22, height: 22),
                  SizedBox(height: 0.4.h),
                  Text(
                    labels[index].toUpperCase(),
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: (7.sp).clamp(10.0, 12.0),
                      fontWeight: FontWeight.w500,
                      letterSpacing: 0.1,
                    ),
                  ),
                ],
              ),
            );
          }),
        ),
      ),
    );
  }
}

Future<void> _mount(
  WidgetTester t, {
  required Size size,
  required double scale,
  required String code,
  required Widget bar,
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  await t.pumpWidget(ChangeNotifierProvider<LocaleProvider>(
    create: (_) => LocaleProvider(),
    child: Sizer(
      builder: (_, __, ___) => MediaQuery(
        data: MediaQueryData(size: size, textScaler: TextScaler.linear(scale)),
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: ThemeMode.dark,
          locale: Locale(code),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            backgroundColor: const Color(0xFF0B0B10),
            // The shell's own shape: the bar is the last child of a Column and
            // the feed above it is the Expanded, so a taller bar takes its room
            // from the feed instead of overflowing the screen.
            body: Column(children: [
              const Expanded(child: ColoredBox(color: Color(0xFF14141B))),
              bar,
            ]),
          ),
        ),
      ),
    ),
  ));
  await t.pump(const Duration(milliseconds: 200));
}

/// Collect any RenderFlex overflow the pump raised.
List<String> _withErrors(void Function() body, List<String> into) {
  final previous = FlutterError.onError;
  FlutterError.onError = (details) => into.add(details.toString());
  try {
    body();
  } finally {
    FlutterError.onError = previous;
  }
  return into;
}

Future<void> _frame(WidgetTester t, GlobalKey key, String name) async {
  await t.runAsync(() async {
    final object = key.currentContext?.findRenderObject();
    if (object is! RenderRepaintBoundary) return;
    final image = await object.toImage(pixelRatio: 2);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) return;
    Directory('test/frames').createSync(recursive: true);
    File('test/frames/$name.png').writeAsBytesSync(data.buffer.asUint8List());
    _log('FRAME test/frames/$name.png');
  });
}

void main() {
  setUpAll(_loadFonts);

  setUp(() => SharedPreferences.setMockInitialValues({}));

  const sizes = <Size>[Size(320, 568), Size(360, 640), Size(480, 854)];

  List<String> expectedLabels(String code) {
    final l10n = lookupAppLocalizations(Locale(code));
    return [
      l10n.tabDiscover.toUpperCase(),
      l10n.tabShorts.toUpperCase(),
      l10n.tabRewards.toUpperCase(),
      l10n.tabMyList.toUpperCase(),
      l10n.tabProfile.toUpperCase(),
      l10n.tabGames.toUpperCase(),
    ];
  }

  for (final size in sizes) {
    final at = '${size.width.toInt()}x${size.height.toInt()}';
    for (final code in ['en', 'zh']) {
      testWidgets('$at $code at 200%: every tab label is a whole word',
          (t) async {
        final expected = expectedLabels(code);
        final frameKey = GlobalKey();
        final errors = <String>[];
        _withErrors(() {}, errors);
        await _mount(
          t,
          size: size,
          scale: 2.0,
          code: code,
          bar: RepaintBoundary(
            key: frameKey,
            child: MainTabBar(currentIndex: 0, onTap: (_) {}, isDark: true),
          ),
        );
        final thrown = t.takeException();
        if (thrown != null) errors.add(thrown.toString());

        final labels = _labels(t, expected, of: find.byType(MainTabBar));
        final bar = t.getRect(find.byType(MainTabBar));
        final icons = [
          for (final e in find.byType(MainTabBarIcon).evaluate())
            t.getRect(find.byWidget(e.widget as MainTabBarIcon)),
        ];
        _log('TABBAR $at $code 200% bar='
            '${bar.left.toStringAsFixed(1)},${bar.top.toStringAsFixed(1)} '
            '${bar.width.toStringAsFixed(1)}x${bar.height.toStringAsFixed(1)} '
            'icons=${icons.length} '
            'minHeight=${(size.height * 0.07).toStringAsFixed(1)}');
        for (final l in labels) {
          _log('TABLABEL $at $code 200% $l');
        }
        for (final e in errors) {
          if (e.contains('overflowed by')) _log('TABOVERFLOW $at $code: $e');
        }

        expect(labels.length, 6,
            reason: 'the bar must render all six labels, not '
                '${labels.length}');
        for (final l in labels) {
          expect(l.exceeded, isFalse,
              reason: '${l.text} at $at $code 200% did not fit the lines it '
                  'was given: $l');
          // One line, a whole word: the bar caps its text scale at 1.3 and
          // sizes the label to its cell, it does not wrap.
          expect(l.lines, 1,
              reason: '${l.text} took ${l.lines} lines at $at $code 200%: $l');
          // Still a label a person can read: the size painted is the style's
          // size times the capped scale, and nine is the floor below which the
          // old widget said a label is not a label.
          expect(l.fontSize * kTabBarMaxTextScale, greaterThanOrEqualTo(9.0),
              reason: '${l.text} paints under 9 dp at $at $code 200%: $l');
          // Painted, not clipped: the paragraph got the box it needed.
          expect(l.paintedHeight + 0.6, greaterThanOrEqualTo(l.neededHeight),
              reason: '${l.text} paints ${l.neededHeight} px of text in a '
                  '${l.paintedHeight} px box: $l');
          // Inside the bar and inside the screen.
          expect(l.rect.top, greaterThanOrEqualTo(bar.top - 0.5),
              reason: '${l.text} starts above the bar: $l');
          expect(l.rect.bottom, lessThanOrEqualTo(bar.bottom + 0.5),
              reason: '${l.text} runs past the bottom of the bar: $l');
          expect(l.rect.left, greaterThanOrEqualTo(-0.5), reason: '$l');
          expect(l.rect.right, lessThanOrEqualTo(size.width + 0.5),
              reason: '${l.text} runs off the screen: $l');
        }
        // The nav keeps its height: the 200% bar is the 100% bar.
        await _mount(
          t,
          size: size,
          scale: 1.0,
          code: code,
          bar: MainTabBar(currentIndex: 0, onTap: (_) {}, isDark: true),
        );
        final height100 = t.getRect(find.byType(MainTabBar)).height;
        _log('TABBAR $at $code height 100%=$height100 200%=${bar.height}');
        expect(bar.height, closeTo(height100, 0.5),
            reason: 'the bar grew at 200%: $height100 -> ${bar.height}');
        // Back to the 200% mount for the checks that follow, with the frame.
        await _mount(
          t,
          size: size,
          scale: 2.0,
          code: code,
          bar: RepaintBoundary(
            key: frameKey,
            child: MainTabBar(currentIndex: 0, onTap: (_) {}, isDark: true),
          ),
        );
        // The survey's own question, asked of this bar: is any Latin word on
        // more than one line.
        expect(wordBreakFindings(t, 'tab bar $at $code'), isEmpty,
            reason: 'a tab label word is broken across lines at 200%');

        // Every icon on one row: a tab whose label needs one line must not
        // lift its icon above a tab whose label needs two.
        for (final icon in icons) {
          expect(icon.top, closeTo(icons.first.top, 0.5),
              reason: 'icons sit on different rows: '
                  '${icons.map((r) => r.top).toList()}');
        }
        expect(errors.where((e) => e.contains('overflowed by')), isEmpty,
            reason: 'the shell overflowed at $at $code 200%: $errors');

        if ((size.width == 320 || size.width == 480)) {
          await _frame(t, frameKey, 'tabbar_${at}_${code}_200');
        }

        // The control: the pre-fix cell, same size, same locale, same fonts.
        final controlErrors = <String>[];
        _withErrors(() {}, controlErrors);
        await _mount(t, size: size, scale: 2.0, code: code, bar: const _OldBar(isDark: true));
        final control = _labels(t, expected, of: find.byType(_OldBar));
        final clipped = control.where((l) => l.exceeded).length;
        _log('TABCONTROL $at $code 200%: $clipped of ${control.length} labels '
            'ellipsised');
        for (final l in control.where((l) => l.exceeded)) {
          _log('TABCONTROL-DROP $at $code 200% $l');
        }
        expect(control.length, 6);
        expect(clipped, greaterThan(0),
            reason: 'the control did not report a single ellipsised label, so '
                'this instrument cannot see the defect it is here to gate');
      });

      testWidgets('$at $code at 100%: the bar and every label sit where they did',
          (t) async {
        final expected = expectedLabels(code);
        final frameKey = GlobalKey();
        final errors = <String>[];
        await _mount(
          t,
          size: size,
          scale: 1.0,
          code: code,
          bar: RepaintBoundary(
            key: frameKey,
            child: MainTabBar(currentIndex: 0, onTap: (_) {}, isDark: true),
          ),
        );
        final thrown = t.takeException();
        if (thrown != null) errors.add(thrown.toString());

        final labels = _labels(t, expected, of: find.byType(MainTabBar));
        final bar = t.getRect(find.byType(MainTabBar));
        _log('TABBAR $at $code 100% bar='
            '${bar.left.toStringAsFixed(1)},${bar.top.toStringAsFixed(1)} '
            '${bar.width.toStringAsFixed(1)}x${bar.height.toStringAsFixed(1)}');
        for (final l in labels) {
          _log('TABLABEL $at $code 100% $l');
        }

        expect(labels.length, 6);
        for (final l in labels) {
          // The base size is frozen by configuration, not by a picture: below
          // 1.4 the cell is one ellipsised line with no wrap, no fixed slot
          // and no line-box height, which is exactly what d1fa732 built.
          expect(l.maxLines, 1, reason: '${l.text} changed at 100%: $l');
          expect(l.softWrap, isFalse, reason: '${l.text} wraps at 100%: $l');
          expect(l.widgetHeight, isNull,
              reason: '${l.text} took a line-box height at 100%: $l');
        }
        expect(errors.where((e) => e.contains('overflowed by')), isEmpty,
            reason: 'the shell overflowed at $at $code 100%: $errors');

        if (size.width == 320 || size.width == 480) {
          await _frame(t, frameKey, 'tabbar_${at}_${code}_100');
        }
      });
    }
  }
}
