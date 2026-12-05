import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:drama_now/core/coin_bubble_config.dart';
import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/services/coin_bubble.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:drama_now/widgets/bubble_keepout.dart';
import 'package:drama_now/widgets/coin_bubble_layer.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/render_fonts.dart';

/// Where the coin bubble actually paints, at the two widths the audit uses.
///
/// Audit item 6: at 320 the caption pill set the column width while the
/// position was computed from the 108dp ball alone, so the column - ball and
/// all - ran past the right edge. These tests measure the painted rect of the
/// ball and of the pill over a full sway cycle and print both, so the fix is a
/// number and not an impression.

final _key = GlobalKey();

SeriesModel _s(String id) => SeriesModel.fromJson({
      'id': id,
      'slug': id,
      'title': 'T$id',
      'totalEpisodes': 5,
    });

class _Env {
  _Env() {
    now = DateTime(2026, 12, 3, 10, 0);
    credits = [];
  }
  late DateTime now;
  late List<Map<String, Object>> credits;

  CoinBubbleService make() => CoinBubbleService(
        clock: () => now,
        catalogue: () async => [_s('a'), _s('b'), _s('c')],
        rand: math.Random(7),
        credit:
            ({required source, required sourceId, required points, units = 0}) async {
          credits.add({'source': source, 'id': sourceId, 'points': points, 'units': units});
          return CoinGrant(requested: points, granted: points, balance: 500);
        },
      );
}

Future<void> _png(WidgetTester t, String name) async {
  await t.runAsync(() async {
    final b = _key.currentContext?.findRenderObject();
    if (b is! RenderRepaintBoundary) return;
    final img = await b.toImage(pixelRatio: 1);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    Directory('/tmp/shots').createSync(recursive: true);
    File('/tmp/shots/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  });
}

class _Swing {
  Rect band = Rect.zero;
  Size ballSize = Size.zero;
  Size colSize = Size.zero;
  double ballLeft = double.infinity, ballRight = -double.infinity;
  double pillLeft = double.infinity, pillRight = -double.infinity;
  double ballTop = double.infinity, pillBottom = -double.infinity;

  void add(Rect b, Rect p) {
    if (b.left < ballLeft) ballLeft = b.left;
    if (b.right > ballRight) ballRight = b.right;
    if (p.left < pillLeft) pillLeft = p.left;
    if (p.right > pillRight) pillRight = p.right;
    if (b.top < ballTop) ballTop = b.top;
    if (p.bottom > pillBottom) pillBottom = p.bottom;
  }
}

/// Pumps the layer over one full sway period (the bob is 5200ms) and reports
/// the extremes of the painted rects, not a single frame's sample.
Future<_Swing> _measure(WidgetTester t, Size size, String tag) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final e = _Env();
  final s = e.make();
  await t.runAsync(() async => s.init());
  BubbleKeepOut.clear();
  await t.pumpWidget(MaterialApp(
    theme: AppTheme.darkTheme,
    // The real bubble lives under a Scaffold, so the ambient text style is the
    // theme's body style; without a Material ancestor the caption is measured
    // in the test's fallback face and the number is fiction.
    home: Material(
      color: const Color(0xFF101014),
      child: RepaintBoundary(
        key: _key,
        child: Stack(children: [
          // A hairline on the right edge, so an overhang is visible in the
          // frame as the bubble being cut, not as an opinion.
          Positioned(
              right: 0,
              top: 0,
              bottom: 0,
              child: Container(width: 1, color: Colors.white38)),
          CoinBubbleLayer(service: s, checkEvery: const Duration(hours: 1)),
        ]),
      ),
    ),
  ));
  await t.pump();
  // The bubble arrives while the layer is mounted, the way it does in the app.
  await t.runAsync(() async {
    e.now = e.now.add(const Duration(seconds: CoinBubbleConfig.firstDropDelaySeconds + 1));
    await s.tick();
  });
  await t.pump();
  await t.pump(const Duration(seconds: 3)); // the fall is over; the bubble rests
  final sw = _Swing();
  for (var i = 0; i < 40; i++) {
    final ball = t.getRect(find.byKey(const ValueKey('coin-bubble-ball')));
    final pill = t.getRect(find.byKey(const ValueKey('coin-bubble-pill')));
    sw.add(ball, pill);
    sw.ballSize = t.getSize(find.byKey(const ValueKey('coin-bubble-ball')));
    sw.colSize = t.getSize(find.byKey(const ValueKey('coin-bubble')));
    await t.pump(const Duration(milliseconds: 130));
  }
  sw.band = BubbleKeepOut.zones.isEmpty ? Rect.zero : BubbleKeepOut.zones.first;
  await _png(t, 'coin_${size.width.round()}');
  // ignore: avoid_print
  print('GEOMETRY $tag w=${size.width} h=${size.height} '
      'ball x ${sw.ballLeft.toStringAsFixed(1)}..${sw.ballRight.toStringAsFixed(1)} '
      'pill x ${sw.pillLeft.toStringAsFixed(1)}..${sw.pillRight.toStringAsFixed(1)} '
      'ball top ${sw.ballTop.toStringAsFixed(1)} '
      'pill bottom ${sw.pillBottom.toStringAsFixed(1)} '
      'band ${sw.band.left.toStringAsFixed(1)}..${sw.band.right.toStringAsFixed(1)} '
      'band y ${sw.band.top.toStringAsFixed(1)}..${sw.band.bottom.toStringAsFixed(1)} '
      'ballSize ${sw.ballSize} colSize ${sw.colSize}');
  await t.pumpWidget(const SizedBox());
  BubbleKeepOut.clear();
  return sw;
}


Future<void> _pumpForFrame(WidgetTester t, Size size) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final e = _Env();
  final s = e.make();
  await t.runAsync(() async => s.init());
  BubbleKeepOut.clear();
  await t.pumpWidget(MaterialApp(
    theme: AppTheme.darkTheme,
    home: Material(
      color: const Color(0xFF101014),
      child: RepaintBoundary(
        key: _key,
        child: Stack(children: [
          CoinBubbleLayer(service: s, checkEvery: const Duration(hours: 1)),
        ]),
      ),
    ),
  ));
  await t.pump();
  await t.runAsync(() async {
    e.now = e.now
        .add(const Duration(seconds: CoinBubbleConfig.firstDropDelaySeconds + 1));
    await s.tick();
  });
  await t.pump();
  await t.pump(const Duration(seconds: 3));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadRenderFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final size in const [Size(320, 568), Size(412, 915)]) {
    testWidgets('coin bubble paints inside ${size.width.round()}', (t) async {
      final sw = await _measure(t, size, 'after');
      final w = size.width;
      // 14dp clear of the edge at the widest point of the sway.
      expect(sw.ballRight, lessThanOrEqualTo(w - 14 + 0.5),
          reason: 'the ball runs past the right edge');
      expect(sw.pillRight, lessThanOrEqualTo(w - 14 + 0.5),
          reason: 'the caption runs past the right edge');
      expect(sw.pillLeft, greaterThanOrEqualTo(14),
          reason: 'the caption runs off the left edge');
      // The keep-out band the layer registers has to cover what it paints, or
      // poster bubbles will spawn on top of the coin bubble.
      expect(sw.band.left, lessThanOrEqualTo(sw.pillLeft),
          reason: 'band does not cover the pill on the left');
      expect(sw.band.right, greaterThanOrEqualTo(sw.ballRight),
          reason: 'band does not cover the ball on the right');
      expect(sw.band.top, lessThanOrEqualTo(sw.ballTop),
          reason: 'band does not cover the ball on top');
      expect(sw.band.bottom, greaterThanOrEqualTo(sw.pillBottom),
          reason: 'band does not cover the pill at the bottom');
    });
  }
  for (final px in const [320.0, 412.0])
    testWidgets('coin bubble gloss $px', (t) async {
      await _pumpForFrame(t, Size(px, px * 1.7));
      await expectLater(find.byKey(_key),
          matchesGoldenFile('goldens/visual/coin_gloss_${px.toInt()}.png'));
    });

}
