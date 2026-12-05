// ignore_for_file: invalid_use_of_visible_for_testing_member

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/presentation/character/widgets/smooth_clip_player.dart';
import '../../test/fixtures/fonts/cjk_coverage.dart';

/// The before/after pair for one clip.
///
/// Left is what the app shows today: one of the twelve frames, held for its
/// 125ms. Right is the same instant with the cross-fade half way between that
/// frame and the next one. Same character, same motion, same width.
///
/// The frame is chosen where the clip moves most, so the pair is the honest
/// worst case rather than a moment that happens to look good.

const double kBoxW = 150;
const double kBoxH = 225;

final GlobalKey kBoundary = GlobalKey();

Future<void> _loadFonts() async {
  const families = <String, List<String>>{
    'NotoSansSC': ['test/fixtures/fonts/CjkTestSubset.ttf'],
    'Inter': [
      'assets/fonts/Inter-Regular.ttf',
      'assets/fonts/Inter-SemiBold.ttf',
      'assets/fonts/Inter-Bold.ttf',
    ],
  };
  for (final e in families.entries) {
    final loader = FontLoader(e.key);
    for (final f in e.value) {
      final bytes = File(f).readAsBytesSync();
      loader.addFont(Future.value(ByteData.view(bytes.buffer)));
    }
    await loader.load();
  }
}

void _requireGlyphs(String text) {
  final missing = <int>[];
  for (final r in text.runes) {
    if (r < 0x3000) continue;
    if (!cjkCoverage.contains(r)) missing.add(r);
  }
  if (missing.isNotEmpty) {
    throw StateError('CJK face is missing '
        '${missing.map((c) => 'U+${c.toRadixString(16).toUpperCase()}').join(', ')}');
  }
}

Future<List<ui.Image>> _decode(WidgetTester tester, String asset) async {
  final images = <ui.Image>[];
  await tester.runAsync(() async {
    final data = await rootBundle.load(asset);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    for (var i = 0; i < codec.frameCount; i++) {
      images.add((await codec.getNextFrame()).image);
    }
  });
  return images;
}

Widget _pair(ui.Image held, String asset, String label) {
  return Directionality(
    textDirection: TextDirection.ltr,
    child: ColoredBox(
      color: const Color(0xFF141821),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Column(children: [
                  SizedBox(
                    width: kBoxW,
                    height: kBoxH,
                    child: RawImage(image: held, fit: BoxFit.contain),
                  ),
                  const SizedBox(height: 4),
                  const Text('stepped 原样',
                      style: TextStyle(
                          fontFamily: 'Inter',
                          fontFamilyFallback: ['NotoSansSC'],
                          fontSize: 12,
                          color: Colors.white70)),
                ]),
                const SizedBox(width: 8),
                Column(children: [
                  SizedBox(
                    width: kBoxW,
                    height: kBoxH,
                    child: SmoothClipPlayer(
                      asset: asset,
                      width: kBoxW,
                      height: kBoxH,
                      running: false,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text('smoothed 平滑',
                      style: TextStyle(
                          fontFamily: 'Inter',
                          fontFamilyFallback: ['NotoSansSC'],
                          fontSize: 12,
                          color: Colors.white)),
                ]),
              ],
            ),
            const SizedBox(height: 6),
            Text(label,
                style: const TextStyle(
                    fontFamily: 'Inter',
                    fontFamilyFallback: ['NotoSansSC'],
                    fontSize: 11,
                    color: Colors.white54)),
          ],
        ),
      ),
      ),
    );
}

Future<Uint8List> _shot(WidgetTester tester) async {
  final boundary =
      kBoundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final out = await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return bytes!.buffer.asUint8List();
  });
  return out!;
}

/// Left: the clip cut together at 8 fps, as the app plays it today. Right: the
/// same clip through SmoothClipPlayer. One capture, so both are at the same
/// instant.
Widget _motionPair(List<ui.Image> frames, String asset, String label) {
  return Directionality(
    textDirection: TextDirection.ltr,
    child: ColoredBox(
      color: const Color(0xFF141821),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _SteppedClip(frames: frames, frameMs: 125, width: 150, height: 225),
                const SizedBox(width: 8),
                SmoothClipPlayer(
                    asset: asset, width: 150, height: 225, running: true),
              ],
            ),
            const SizedBox(height: 4),
            const Text('stepped 原样                              smoothed 平滑',
                style: TextStyle(
                    fontFamily: 'Inter',
                    fontFamilyFallback: ['NotoSansSC'],
                    fontSize: 11,
                    color: Colors.white70)),
            Text(label,
                style: const TextStyle(
                    fontFamily: 'Inter',
                    fontFamilyFallback: ['NotoSansSC'],
                    fontSize: 10,
                    color: Colors.white54)),
          ],
        ),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final c in <String>['blaze']) {
    testWidgets('clip_motion_$c', (tester) async {
      await _loadFonts();
      _requireGlyphs('原样平滑');
      tester.view.physicalSize = const Size(330, 280);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final asset = 'assets/characters/pack/$c/idle.webp';
      final frames = await _decode(tester, asset);
      await tester.pumpWidget(RepaintBoundary(
          key: kBoundary, child: _motionPair(frames, asset, '$c idle, 8 fps source, real time')));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 100)));
        await tester.pump();
      }
      final dir = Directory('/tmp/audit/clip_motion_frames');
      dir.createSync(recursive: true);
      for (var i = 0; i < 90; i++) {
        await tester.pump(const Duration(milliseconds: 33));
        final bytes = await _shot(tester);
        File('/tmp/audit/clip_motion_frames/f_${i.toString().padLeft(3, '0')}.png')
            .writeAsBytesSync(bytes);
      }
      print('MOTION frames written');
    }, timeout: const Timeout(Duration(seconds: 120)));
  }

  for (final c in <String>['blaze', 'thunder']) {
    testWidgets('clip_pair_$c', (tester) async {
      await _loadFonts();
      _requireGlyphs('原样平滑');
      tester.view.physicalSize = const Size(380, 420);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final asset = 'assets/characters/pack/$c/idle.webp';
      final frames = await _decode(tester, asset);
      // The frame with the largest step after it: the worst case for a cut.
      var worst = 0;
      var worstDiff = -1.0;
      for (var i = 0; i < frames.length; i++) {
        final a = frames[i];
        final b = frames[(i + 1) % frames.length];
        final da = (await tester.runAsync(
                () async => a.toByteData(format: ui.ImageByteFormat.rawRgba)))!;
        final db = (await tester.runAsync(
                () async => b.toByteData(format: ui.ImageByteFormat.rawRgba)))!;
        final x = da.buffer.asUint8List();
        final y = db.buffer.asUint8List();
        var sum = 0;
        var n = 0;
        for (var p = 0; p < x.length ~/ 4; p += 37) {
          final o = p * 4;
          sum += (x[o] - y[o]).abs() +
              (x[o + 1] - y[o + 1]).abs() +
              (x[o + 2] - y[o + 2]).abs();
          n += 3;
        }
        final d = sum / n;
        if (d > worstDiff) {
          worstDiff = d;
          worst = i;
        }
      }
      final n = frames.length;
      await tester.pumpWidget(RepaintBoundary(
          key: kBoundary,
          child: _pair(frames[worst], asset, '$c idle: frame $worst of $n, held')));
      // Let the player decode, then put it exactly half way between the two
      // frames the cut would jump between.
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      // The clip decodes on real async work (bundle load, then the codec), so
      // the fake clock alone never finishes it.
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 100)));
        await tester.pump();
      }
      final state =
          tester.state<SmoothClipPlayerState>(find.byType(SmoothClipPlayer));
      // The middle of the blend window, which is where the cross-fade is
      // half way: the frame the stepped player holds, and the two frames the
      // smoothed player is carrying at that instant.
      state.seek((worst + (kBlendFrom + (1 - kBlendFrom) / 2)) / state.frameCount);
      await tester.pump();
      print('PAIR $c frames=${state.frameCount} seam=${state.seam.toStringAsFixed(2)} '
          'frame=${state.frameDuration.inMilliseconds}ms '
          'worst=$worst step=${worstDiff.toStringAsFixed(2)}');
      final bytes = await _shot(tester);
      File('/tmp/audit/clip_pair_$c.png').writeAsBytesSync(bytes);

      // A strip of one transition, six samples across four frame intervals:
      // the row above is what the app cuts through, the row below what the
      // player draws.
      await tester.pumpWidget(RepaintBoundary(
          key: kBoundary, child: _strip(frames, asset, worst, c)));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 100)));
        await tester.pump();
      }
      final players = tester
          .stateList<SmoothClipPlayerState>(find.byType(SmoothClipPlayer))
          .toList();
      for (var k = 0; k < players.length; k++) {
        final n2 = players[k].frameCount;
        players[k].seek(((worst + k * 4 / 6) % n2) / n2);
      }
      await tester.pump();
      final stripBytes = await _shot(tester);
      File('/tmp/audit/clip_strip_$c.png').writeAsBytesSync(stripBytes);
    }, timeout: const Timeout(Duration(seconds: 60)));
  }
}

/// Two rows of six: the frame the app cuts to at each moment, and what the
/// player draws at the same moment.
Widget _strip(List<ui.Image> frames, String asset, int start, String label) {
  final n = frames.length;
  Widget box(Widget child) => Container(
        width: 52,
        height: 78,
        margin: const EdgeInsets.symmetric(horizontal: 2),
        color: const Color(0xFF1B2130),
        child: child,
      );
  return Directionality(
    textDirection: TextDirection.ltr,
    child: ColoredBox(
      color: const Color(0xFF141821),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('stepped 原样',
                style: TextStyle(
                    fontFamily: 'Inter',
                    fontFamilyFallback: ['NotoSansSC'],
                    fontSize: 11,
                    color: Colors.white70)),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var k = 0; k < 6; k++)
                  box(RawImage(
                      image: frames[(start + (k * 4 ~/ 6)) % n],
                      fit: BoxFit.contain)),
              ],
            ),
            const SizedBox(height: 6),
            const Text('smoothed 平滑',
                style: TextStyle(
                    fontFamily: 'Inter',
                    fontFamilyFallback: ['NotoSansSC'],
                    fontSize: 11,
                    color: Colors.white)),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var k = 0; k < 6; k++)
                  box(SmoothClipPlayer(
                    asset: asset,
                    width: 52,
                    height: 78,
                    running: false,
                  )),
              ],
            ),
            const SizedBox(height: 6),
            Text(label,
                style: const TextStyle(
                    fontFamily: 'Inter',
                    fontFamilyFallback: ['NotoSansSC'],
                    fontSize: 11,
                    color: Colors.white54)),
          ],
        ),
      ),
    ),
  );
}

/// Today's behaviour, for the comparison: the clip's frames cut together at
/// the clip's own rate, with no blending.
class _SteppedClip extends StatefulWidget {
  const _SteppedClip({required this.frames, required this.frameMs, this.width = 150, this.height = 225});
  final List<ui.Image> frames;
  final int frameMs;
  final double width;
  final double height;
  @override
  State<_SteppedClip> createState() => _SteppedClipState();
}

class _SteppedClipState extends State<_SteppedClip>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker((elapsed) {
    _elapsed = elapsed;
    setState(() {});
  });
  Duration _elapsed = Duration.zero;

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final i = (_elapsed.inMilliseconds ~/ widget.frameMs) % widget.frames.length;
    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: RawImage(image: widget.frames[i], fit: BoxFit.contain),
    );
  }
}
