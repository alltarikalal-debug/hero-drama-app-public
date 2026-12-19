// The arena lobby at 320x568 and 200% text, in both languages: frames for the
// register, and ink assertions for the three defects that screen carried.
//
// D8  the title shared a row with the fixed-size "Simulated rivals" badge and
//     was left 102.3 dp wide for a 64 sp Cinzel line, so it painted as a block
//     with no legible letter. The badge now sits below the title at every scale.
// D3  the CTA was a fixed 46 dp box around a 74 dp label at 200%: ink bottom
//     586.9 on a 568 screen. The box now follows the label.
// D28 the rounds card sat under the pinned CTA with its stat line running to
//     ink bottom 612.5. This file prints where that card and the CTA actually
//     are, so the fix is made against a frame and not against a description.
//
// Every assertion here can fail on the tree before the fixes: the title box
// width, the CTA label ink leaving the button's box, and the CTA label ink
// leaving the screen.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/core/zt.dart';
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/arena/arena_lobby_screen.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/theme/app_theme.dart';

import 'support/render_fonts.dart';

const _w = 320.0;
const _h = 568.0;
const _scale = 2.0;

Future<void> _shot(WidgetTester t, GlobalKey k, String path) async {
  await t.runAsync(() async {
    final b = k.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 2);
    final d = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(d!.buffer.asUint8List());
  });
}

/// The ink a paragraph actually paints, in its own local coordinates.
Rect _ink(RenderParagraph p) {
  final plain = p.text.toPlainText();
  final boxes = p.getBoxesForSelection(
      TextSelection(baseOffset: 0, extentOffset: plain.length));
  if (boxes.isEmpty) return Rect.zero;
  var r = boxes.first.toRect();
  for (final b in boxes.skip(1)) {
    r = r.expandToInclude(b.toRect());
  }
  return r;
}

String _rt(Rect r) => '${r.left.toStringAsFixed(1)},${r.top.toStringAsFixed(1)} '
    '${r.width.toStringAsFixed(1)}x${r.height.toStringAsFixed(1)}';

Future<void> _run(WidgetTester t, String code) async {
  ZT.code = code;
  SharedPreferences.setMockInitialValues({});
  late CharacterService svc;
  await t.runAsync(() async {
    svc = CharacterService();
    await svc.ready;
  });
  t.view.physicalSize = const Size(_w, _h);
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  addTearDown(() => ZT.code = 'en');

  final k = GlobalKey();
  await t.pumpWidget(const SizedBox.shrink());
  await t.pumpWidget(ChangeNotifierProvider<CharacterService>.value(
    value: svc,
    child: Sizer(
      builder: (_, __, ___) => MediaQuery(
        data: const MediaQueryData(
            size: Size(_w, _h), textScaler: TextScaler.linear(_scale)),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.darkTheme,
          // The tree says which language it is in, not a global: the lobby
          // reads AppLocalizations now, so ZT.code alone draws English under a
          // "zh" run. This is the frame a Chinese phone would see.
          locale: Locale(code),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: RepaintBoundary(
              key: k,
              child: ArenaLobbyScreen(now: () => DateTime(2026, 12, 5, 12))),
        ),
      ),
    ),
  ));
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 150));
  }
  await t.runAsync(() => Future.delayed(const Duration(milliseconds: 400)));
  await t.pump(const Duration(milliseconds: 200));

  // D8: the title owns its row.
  final titleFinder = find.text(code == 'zh' ? '擂台大厅' : 'Arena lobby');
  expect(titleFinder, findsOneWidget, reason: 'the lobby title is not on screen');
  final title = t.renderObject<RenderParagraph>(titleFinder);
  final titleInk = _ink(title);
  // 320 wide, minus 12+12 list padding and the safe padding on each side: a
  // title that owns its row has the full content width, not the ~102 dp it had
  // beside the badge.
  expect(title.size.width, greaterThan(260),
      reason: 'the title is only ${title.size.width.toStringAsFixed(1)} dp wide '
          'at 320/200%: it is sharing its row again');
  expect(titleInk.bottom, lessThanOrEqualTo(title.size.height + 0.5),
      reason: 'the title ink ${_rt(titleInk)} is taller than its box '
          '${_rt(Offset.zero & title.size)}: it is being cut');

  // D3: the CTA's label is inside the button's box and inside the screen.
  final cta = find.byKey(const ValueKey('arena-start-round'));
  expect(cta, findsOneWidget);
  final ctaBox = t.getRect(cta);
  final label = t.renderObject<RenderParagraph>(
      find.descendant(of: cta, matching: find.byType(RichText)));
  final labelInk = _ink(label);
  final labelGlobal = label.localToGlobal(Offset.zero);
  final labelRect = Rect.fromLTRB(
      labelGlobal.dx + labelInk.left,
      labelGlobal.dy + labelInk.top,
      labelGlobal.dx + labelInk.right,
      labelGlobal.dy + labelInk.bottom);
  // ignore: avoid_print
  print('LOBBY $code cta box ${_rt(ctaBox)} label ink ${_rt(labelRect)} '
      'screen ${_w.toInt()}x${_h.toInt()}');
  expect(ctaBox.bottom, lessThanOrEqualTo(_h + 0.5),
      reason: 'the start button runs off the bottom: ${_rt(ctaBox)}');
  expect(labelRect.bottom, lessThanOrEqualTo(ctaBox.bottom + 0.5),
      reason: 'the CTA label ${_rt(labelRect)} paints below its own button '
          '${_rt(ctaBox)}');
  expect(labelRect.top, greaterThanOrEqualTo(ctaBox.top - 0.5),
      reason: 'the CTA label ${_rt(labelRect)} paints above its own button '
          '${_rt(ctaBox)}');
  expect(labelRect.bottom, lessThanOrEqualTo(_h + 0.5),
      reason: 'the CTA label runs off the bottom of the screen: '
          '${_rt(labelRect)}');

  // D28: where the rounds card and the pinned CTA actually are, so the next
  // decision is made on a frame rather than on a description.
  final rounds = find.byKey(const ValueKey('arena-rounds-card'));
  if (rounds.evaluate().isNotEmpty) {
    final rb = t.getRect(rounds);
    final list = find.byType(ListView).evaluate().isNotEmpty
        ? t.getRect(find.byType(ListView).first)
        : null;
    // ignore: avoid_print
    print('LOBBY $code rounds card ${_rt(rb)} list ${list == null ? '-' : _rt(list)} '
        'cta ${_rt(ctaBox)}');
    final viewportBottom = list?.bottom ?? _h;
    for (final p in t.allRenderObjects.whereType<RenderParagraph>()) {
      final txt = p.text.toPlainText().trim();
      if (txt.isEmpty) continue;
      if (!p.localToGlobal(Offset.zero).dy.isFinite) continue;
      final at = p.localToGlobal(Offset.zero);
      if (at.dy < rb.top - 1 || at.dy > rb.bottom + 200) continue;
      final ink = _ink(p);
      // ignore: avoid_print
      print('LOBBY $code rounds text "$txt" at y'
          '${(at.dy + ink.top).toStringAsFixed(1)}..'
          '${(at.dy + ink.bottom).toStringAsFixed(1)} '
          'viewport ends ${viewportBottom.toStringAsFixed(1)}');
    }
    // The card used to live inside the list and this test asserted it could be
    // scrolled fully into view. It is pinned with the CTA now, outside the
    // list's clip, so the property is stronger and simpler: it never has to be
    // scrolled to, and no clip can cut it. The old assertion would now fail on
    // a card that is permanently whole.
    final after = t.getRect(rounds);
    final viewport = t.getRect(find.byType(ListView).first);
    // ignore: avoid_print
    print('LOBBY $code rounds card ${_rt(after)} viewport ${_rt(viewport)}');
    expect(
        find.descendant(
            of: find.byType(ListView).first,
            matching: find.byKey(const ValueKey('arena-rounds-card'))),
        findsNothing,
        reason: 'the rounds card is inside the scrolling list again, where a '
            'clip can cut it');
    expect(after.top, greaterThanOrEqualTo(viewport.bottom - 0.5),
        reason: 'the rounds card overlaps the list viewport: ${_rt(after)} '
            'against ${_rt(viewport)}');
    expect(after.bottom, lessThanOrEqualTo(568 + 0.5),
        reason: 'the rounds card runs off the bottom of the screen: '
            '${_rt(after)}');
  }

  await _shot(t, k, 'test/frames/arena_lobby_200_$code.png');
  expect(t.takeException(), isNull);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => loadRenderFonts());
  setUp(() {
    HeroConfig.apply(null);
    Directory('test/frames').createSync(recursive: true);
  });

  testWidgets('arena lobby, 320x568 200%, en', (t) => _run(t, 'en'),
      timeout: const Timeout(Duration(seconds: 240)));
  testWidgets('arena lobby, 320x568 200%, zh', (t) => _run(t, 'zh'),
      timeout: const Timeout(Duration(seconds: 240)));
}
