import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Plays one of the pack's short clips as continuous motion.
///
/// The clips are twelve frames at 8 fps: 125ms each, 1.5s for a whole motion.
/// Played as an animated image they read as stop-motion, because the eye sees
/// twelve stills rather than movement. There is no more art and there will not
/// be more: the fix is in the widget.
///
/// Every transition is a cross-fade between the frame on screen and the one
/// after it, eased with a smoothstep so the eye is carried through the step
/// instead of catching it. Nothing is invented: only the two real frames that
/// bracket the moment are ever drawn, and the art is untouched.
///
/// The loop seam is handled from the clip's own frames rather than by a rule
/// per character. Four of the five idles repeat their first frame as their
/// last, so that frame is dropped: keeping it would hold the same picture for
/// two frame intervals and read as a hitch once every loop. A clip whose last
/// frame is genuinely different keeps every frame, because dropping one there
/// would delete real motion.
class SmoothClipPlayer extends StatefulWidget {
  const SmoothClipPlayer({
    super.key,
    required this.asset,
    required this.height,
    required this.width,
    this.fit = BoxFit.contain,
    this.alignment = Alignment.bottomCenter,
    this.placeholder,
    this.onFailed,
    this.running = true,
    this.seamTolerance = 1.0,
  });

  /// The clip to play, e.g. `assets/characters/pack/blaze/idle.webp`.
  final String asset;
  final double height;
  final double width;
  final BoxFit fit;
  final Alignment alignment;

  /// Drawn until the clip has decoded, so the slot is never an empty box.
  final Widget? placeholder;

  /// Called once if the clip cannot be decoded, so the caller can fall back.
  final VoidCallback? onFailed;

  /// Off holds the current frame: the harness sets this to compare a stepped
  /// frame against a blended one at the same instant.
  final bool running;

  /// Mean absolute difference under which the last frame counts as a copy of
  /// the first. The looping idles measure 0.02 to 0.36; thunder measures 8.66,
  /// so it keeps its twelfth frame.
  final double seamTolerance;

  @override
  State<SmoothClipPlayer> createState() => SmoothClipPlayerState();
}

class SmoothClipPlayerState extends State<SmoothClipPlayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));

  List<ui.Image> _frames = const [];
  Duration _frameDuration = const Duration(milliseconds: 125);
  bool _ready = false;
  bool _failed = false;

  /// How many frame intervals the whole clip covers: the number of decoded
  /// frames after the duplicate seam frame, if there was one.
  int get frameCount => _frames.length;

  /// The seam difference the player measured, for the harness to print.
  double seam = -1;

  /// The clip's own frame interval, once it has decoded.
  Duration get frameDuration => _frameDuration;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(SmoothClipPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.asset != widget.asset) {
      for (final f in _frames) {
        f.dispose();
      }
      _frames = const [];
      _ready = false;
      _failed = false;
      _c.stop();
      _load();
    } else if (oldWidget.running != widget.running) {
      _sync();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    for (final f in _frames) {
      f.dispose();
    }
    super.dispose();
  }

  void _sync() {
    if (!_ready) return;
    if (widget.running) {
      if (!_c.isAnimating) _c.repeat();
    } else if (_c.isAnimating) {
      _c.stop();
    }
  }

  Future<void> _load() async {
    try {
      final data = await rootBundle.load(widget.asset);
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final frames = <ui.Image>[];
      var frameDuration = const Duration(milliseconds: 125);
      for (var i = 0; i < codec.frameCount; i++) {
        final info = await codec.getNextFrame();
        frames.add(info.image);
        if (info.duration > Duration.zero) frameDuration = info.duration;
      }
      if (!mounted) {
        for (final f in frames) {
          f.dispose();
        }
        return;
      }
      if (frames.length > 1) {
        seam = await _meanDifference(frames.first, frames.last);
        // A repeated first frame as the last one is not motion: it is the
        // loop's own seam, and playing it holds one picture for two intervals.
        if (seam <= widget.seamTolerance) frames.removeLast().dispose();
      }
      setState(() {
        _frames = frames;
        _frameDuration = frameDuration;
        _ready = true;
        _c.duration = frameDuration * _frames.length;
      });
      _sync();
    } catch (_) {
      if (!mounted) return;
      setState(() => _failed = true);
      widget.onFailed?.call();
    }
  }

  /// Mean absolute difference between two frames, sampled: the seam decision
  /// only needs to know whether two pictures are the same picture.
  Future<double> _meanDifference(ui.Image a, ui.Image b) async {
    if (a.width != b.width || a.height != b.height) return 255;
    final da = await a.toByteData(format: ui.ImageByteFormat.rawRgba);
    final db = await b.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (da == null || db == null) return 255;
    final x = da.buffer.asUint8List();
    final y = db.buffer.asUint8List();
    final pixels = a.width * a.height;
    const step = 37; // a coprime stride: samples every part of the frame
    var sum = 0;
    var n = 0;
    for (var p = 0; p < pixels; p += step) {
      final o = p * 4;
      sum += (x[o] - y[o]).abs() + (x[o + 1] - y[o + 1]).abs() + (x[o + 2] - y[o + 2]).abs();
      n += 3;
    }
    return n == 0 ? 0 : sum / n;
  }

  /// Sets the position in the clip, 0 to 1. The harness uses it to compare the
  /// same instant of two players.
  void seek(double t) {
    _c.value = t.clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready || _frames.isEmpty) {
      if (_failed) return SizedBox(width: widget.width, height: widget.height);
      return widget.placeholder ??
          SizedBox(width: widget.width, height: widget.height);
    }
    return RepaintBoundary(
      child: SizedBox(
        width: widget.width,
        height: widget.height,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => CustomPaint(
            painter: _ClipBlendPainter(
              frames: _frames,
              t: _c.value,
              alignment: widget.alignment,
              fit: widget.fit,
            ),
          ),
        ),
      ),
    );
  }
}

/// Where in a frame's interval the cross-fade starts. Below it the frame is
/// shown as drawn, above it the next frame is faded in.
const double kBlendFrom = 0.55;

class _ClipBlendPainter extends CustomPainter {
  _ClipBlendPainter({
    required this.frames,
    required this.t,
    required this.alignment,
    required this.fit,
  });

  final List<ui.Image> frames;
  final double t;
  final Alignment alignment;
  final BoxFit fit;

  @override
  void paint(Canvas canvas, Size size) {
    if (frames.isEmpty || size.isEmpty) return;
    final n = frames.length;
    final position = (t.clamp(0.0, 1.0) * n) % n;
    final index = position.floor() % n;
    final phase = position - position.floorToDouble();
    // A short blend, not a slow dissolve: the frame is held for the first
    // part of its interval and the cross-fade runs over the last part, eased
    // with a smoothstep so it is entered and left gently. Blending across a
    // whole 125ms interval would read as a double exposure on steps this
    // large; a ~55ms blend reads as movement and removes the hard cut.
    final p = ((phase - kBlendFrom) / (1 - kBlendFrom)).clamp(0.0, 1.0);
    final blend = p * p * (3 - 2 * p);

    final current = frames[index];
    final next = frames[(index + 1) % n];
    _draw(canvas, size, current, 1.0);
    if (blend > 0.001) _draw(canvas, size, next, blend);
  }

  void _draw(Canvas canvas, Size size, ui.Image image, double alpha) {
    final src = Rect.fromLTWH(
        0, 0, image.width.toDouble(), image.height.toDouble());
    final dst = _destination(size, image);
    canvas.drawImageRect(
      image,
      src,
      dst,
      Paint()
        ..filterQuality = FilterQuality.medium
        ..color = Color.fromRGBO(255, 255, 255, alpha),
    );
  }

  Rect _destination(Size size, ui.Image image) {
    final iw = image.width.toDouble();
    final ih = image.height.toDouble();
    if (fit == BoxFit.cover || fit == BoxFit.fill) return Offset.zero & size;
    final scale =
        math.min(size.width / iw, size.height / ih);
    final w = iw * scale;
    final h = ih * scale;
    final dx = (size.width - w) * (alignment.x + 1) / 2;
    final dy = (size.height - h) * (alignment.y + 1) / 2;
    return Rect.fromLTWH(dx, dy, w, h);
  }

  @override
  bool shouldRepaint(covariant _ClipBlendPainter old) =>
      old.t != t || old.frames != frames;
}
