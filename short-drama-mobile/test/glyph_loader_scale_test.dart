// The 福 in the loading ring is decoration, and decoration must not take the
// user's text scale.
//
// At 200% the glyph's fontSize doubled to 37 inside a 44 dp box, and 福's ink
// is about 1.3 em - 48 px - so the mark was cut top and bottom by the Stack's
// hardEdge clip while it spun. Every loading state, every pull-to-refresh and
// every image placeholder draws this widget, in every locale.
//
// This is a pixel test on purpose: the paragraph's own box (37x37) was inside
// the 44 box, so every geometric assertion about boxes passed while the ink
// was being cut. The only honest check is whether ink touches the edge of the
// box, which is what the clip does.
//
// It fails on the pre-fix tree: gold pixels on the first and last row of the
// 44x44 image.
import 'dart:ui' as ui;

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/widgets/glyph_loader.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

const _box = 44.0;
final _key = GlobalKey();

/// Rows of the 44x44 image that carry ink, as pixel indices from the top.
Future<List<int>> _inkRows(WidgetTester t) async {
  var rows = <int>[];
  await t.runAsync(() async {
    final boundary =
        _key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 1.0);
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final bytes = data!.buffer.asUint8List();
    final w = image.width;
    final h = image.height;
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final i = (y * w + x) * 4;
        final r = bytes[i];
        final g = bytes[i + 1];
        final b = bytes[i + 2];
        final a = bytes[i + 3];
        // The surface under the loader is white; anything that is not white
        // (and not fully transparent) is ink.
        if (a > 8 && (r < 245 || g < 245 || b < 245)) {
          rows.add(y);
          break;
        }
      }
    }
  });
  return rows;
}

Future<void> _mount(WidgetTester t, double scale) async {
  t.view.physicalSize = const Size(200, 200);
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(scale),
        // Static ring: the pixel scan is of a still frame.
        disableAnimations: true,
      ),
      child: child!,
    ),
    home: Scaffold(
      body: Center(
        child: RepaintBoundary(
          key: _key,
          child: const ColoredBox(
            color: Colors.white,
            child: GlyphLoader(),
          ),
        ),
      ),
    ),
  ));
  await t.pump();
}

void main() {
  for (final scale in [1.0, 2.0]) {
    testWidgets('the 福 is not cut by the ring at ${scale}x', (t) async {
      await _mount(t, scale);
      final rows = await _inkRows(t);

      expect(rows, isNotEmpty,
          reason: 'nothing was drawn: a blank loader would pass an edge test '
              'for the wrong reason');
      expect(rows.first, greaterThan(0),
          reason: 'ink touches the top edge of the ${_box.toInt()} box at '
              '${scale}x: the glyph is clipped');
      expect(rows.last, lessThan(_box.toInt() - 1),
          reason: 'ink touches the bottom edge of the ${_box.toInt()} box at '
              '${scale}x: the glyph is clipped');
    });
  }
}
