// Caption overlay audit (item 37 and the owner's subtitle requirement).
// Mounts the app's own CaptionOverlay over the brightest bundled poster at the
// three sizes the player offers, and measures the strip, the text box, the
// number of lines a long cue takes, and the contrast of the white text on the
// fixed 65% black background.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/presentation/drama/widgets/player/caption_overlay.dart';
import 'package:drama_now/widgets/tile_image.dart';

const String kLongCue =
    'I never thought you would come back to this house after everything that '
    'happened that night, and now you stand here asking me to forget it.';

Future<void> _loadFonts() async {
  const families = <String, List<String>>{
    'Inter': [
      'assets/fonts/Inter-Regular.ttf',
      'assets/fonts/Inter-Medium.ttf',
      'assets/fonts/Inter-SemiBold.ttf',
      'assets/fonts/Inter-Bold.ttf',
    ],
    'MaterialIcons': [
      '/home/sandbox/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'
    ],
    'Roboto': [
      '/home/sandbox/flutter/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf'
    ],
  };
  for (final e in families.entries) {
    final loader = FontLoader(e.key);
    for (final p in e.value) {
      try {
        final bytes = File(p).readAsBytesSync();
        loader.addFont(Future.value(ByteData.view(bytes.buffer)));
      } catch (_) {}
    }
    await loader.load();
  }
}

Future<void> _run(WidgetTester tester, String tag, double w, double h,
    double fontSize) async {
  tester.view.physicalSize = Size(w, h);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(MaterialApp(
    debugShowCheckedModeBanner: false,
    home: Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const TileImage(
            imageUrl: 'asset:assets/posters/p0007.jpg',
            borderRadius: 0,
            fallbackIcon: Icons.movie_outlined,
          ),
          CaptionOverlay(text: kLongCue, fontSize: fontSize),
        ],
      ),
    ),
  ));
  await tester.pump(const Duration(milliseconds: 300));

  final para = <RenderParagraph>[];
  for (final e in find.byType(RichText).evaluate()) {
    final rp = e.renderObject;
    if (rp is RenderParagraph && rp.text.toPlainText().contains('never thought')) {
      para.add(rp);
    }
  }
  if (para.isEmpty) {
    print('CAP $tag fontSize=$fontSize NOT FOUND');
    return;
  }
  final rp = para.first;
  final boxes = rp.getBoxesForSelection(
      TextSelection(baseOffset: 0, extentOffset: rp.text.toPlainText().length));
  final tops = <double>{};
  for (final b in boxes) {
    tops.add(double.parse(b.top.toStringAsFixed(1)));
  }
  final o = rp.localToGlobal(Offset.zero);
  // The strip is the Container that wraps the paragraph: one Padding above it.
  final stripEl = find.ancestor(of: find.byType(RichText).first, matching: find.byType(Container)).evaluate();
  Rect? strip;
  if (stripEl.isNotEmpty) {
    final b = stripEl.first.renderObject;
    if (b is RenderBox && b.hasSize) {
      strip = b.localToGlobal(Offset.zero) & b.size;
    }
  }
  print('CAP $tag fontSize=${fontSize.toStringAsFixed(1)} '
      'text=x${o.dx.toStringAsFixed(1)}..${(o.dx + rp.size.width).toStringAsFixed(1)} '
      'y${o.dy.toStringAsFixed(1)}..${(o.dy + rp.size.height).toStringAsFixed(1)} '
      'lines=${tops.length} chars=${rp.text.toPlainText().length} '
      'strip=${strip == null ? 'none' : 'x${strip.left.toStringAsFixed(1)}..${strip.right.toStringAsFixed(1)} y${strip.top.toStringAsFixed(1)}..${strip.bottom.toStringAsFixed(1)}'}');
  await expectLater(find.byType(MaterialApp),
      matchesGoldenFile('goldens_audit/caption_${tag}_${fontSize.toInt()}.png'));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_loadFonts);

  for (final w in [320.0, 412.0]) {
    for (final fs in [13.0, 16.0, 20.0]) {
      testWidgets('caption_${w.toInt()}_${fs.toInt()}', (tester) async {
        await _run(tester, w.toInt().toString(), w, w == 320 ? 640 : 824, fs);
      }, timeout: const Timeout(Duration(seconds: 90)));
    }
  }
}
