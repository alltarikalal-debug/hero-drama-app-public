import 'package:drama_now/presentation/match3/match3_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

/// Match-3 board size per screen (audit 28) and header label size (audit 30).
/// The board is an 8 x 9 grid and is bound by whichever of width and height
/// runs out first; this prints which, and the cell it gives.
void main() {
  const sizes = [Size(320, 568), Size(320, 544), Size(360, 640), Size(412, 892)];
  for (final sz in sizes) {
    testWidgets('match3 board ${sz.width.toInt()}x${sz.height.toInt()}', (t) async {
      t.view.physicalSize = sz;
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(ProviderScope(
          child: Sizer(
              builder: (_, __, ___) => const MaterialApp(
                  home: Scaffold(body: Match3Screen(seed: 7))))));
      await t.pump(const Duration(milliseconds: 300));
      final b = t.getRect(find.byType(AspectRatio).first);
      final cell = b.width / 8;
      final label = (t.widget<Text>(find.text('SCORE')).style!.fontSize)!;
      // ignore: avoid_print
      print('M3GRID ${sz.width.toInt()}x${sz.height.toInt()} board '
          '${b.width.toStringAsFixed(1)}x${b.height.toStringAsFixed(1)} '
          'cell ${cell.toStringAsFixed(1)} label ${label}sp');
      // The rules line (audit 29) must fit vertically too: every line of it
      // above the bottom edge of the screen, and not under the board.
      final rules = find.textContaining('Tap two tiles');
      if (rules.evaluate().isNotEmpty) {
        final r = t.getRect(rules);
        // ignore: avoid_print
        print('M3RULES ${sz.width.toInt()}x${sz.height.toInt()} top ${r.top.toStringAsFixed(1)} bottom ${r.bottom.toStringAsFixed(1)} h ${r.height.toStringAsFixed(1)} board bottom ${b.bottom.toStringAsFixed(1)}');
        expect(r.bottom, lessThanOrEqualTo(sz.height));
        expect(r.top, greaterThanOrEqualTo(b.bottom));
      }
      expect(b.height / 9, closeTo(cell, 0.01));
      expect(label, greaterThanOrEqualTo(12));
      expect(t.takeException(), isNull);
    });
  }
}
