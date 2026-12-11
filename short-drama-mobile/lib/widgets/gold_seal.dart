import '../core/zt.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Which series the viewer has finished (one gold seal each). Feeds the seal
/// gallery and the title every 5 seals.
class SealBook {
  static final _k = 'gold_seals_v1';

  /// Records [seriesId]. Returns true only the first time (a new seal).
  static Future<bool> award(String seriesId) async {
    final p = await SharedPreferences.getInstance();
    final list = p.getStringList(_k) ?? <String>[];
    if (list.contains(seriesId)) return false;
    await p.setStringList(_k, [...list, seriesId]);
    return true;
  }

  static Future<List<String>> all() async =>
      (await SharedPreferences.getInstance()).getStringList(_k) ?? <String>[];

  /// A title for every 5 seals.
  static String? titleFor(int seals) {
    final titles = [zt('初出茅庐', 'Rookie'), zt('小有名气', 'Rising star'), zt('剧坛行者', 'Drama regular'), zt('追剧达人', 'Binge master'), zt('一代剧神', 'Drama legend')];
    if (seals < 5) return null;
    return titles[((seals ~/ 5) - 1).clamp(0, titles.length - 1)];
  }
}

/// The gold seal that stamps onto the screen when a series is finished.
class GoldSealStamp extends StatefulWidget {
  const GoldSealStamp({super.key, required this.onDone, this.title});
  final VoidCallback onDone;
  final String? title;

  @override
  State<GoldSealStamp> createState() => _GoldSealStampState();
}

class _GoldSealStampState extends State<GoldSealStamp>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2400))
    ..forward().whenComplete(() {
      if (mounted) widget.onDone();
    });

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: const ValueKey('gold-seal'),
      onTap: widget.onDone,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) {
          final t = _c.value;
          final drop = Curves.bounceOut.transform((t / 0.3).clamp(0.0, 1.0));
          final fade = t > 0.85 ? (1 - (t - 0.85) / 0.15) : 1.0;
          return Opacity(
            opacity: fade.clamp(0.0, 1.0),
            child: Container(
              color: Colors.black.withValues(alpha: 0.45),
              alignment: Alignment.center,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Transform.scale(
                  scale: 2.2 - 1.2 * drop,
                  child: Transform.rotate(
                    angle: -0.12,
                    child: const SizedBox(
                        width: 150,
                        height: 150,
                        child: CustomPaint(painter: SealPainter())),
                  ),
                ),
                const SizedBox(height: 14),
                Text(zt('全剧终', 'The End'),
                    style: TextStyle(
                        color: Color(0xFFFFD36B),
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        decoration: TextDecoration.none)),
                if (widget.title != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(zt('获得称号：${widget.title}', 'Title earned: ${widget.title}'),
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            decoration: TextDecoration.none)),
                  ),
              ]),
            ),
          );
        },
      ),
    );
  }
}

class SealPainter extends CustomPainter {
  const SealPainter();

  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero);
    final r = s.width / 2;
    canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = const RadialGradient(
                  colors: [Color(0xFFFFE08A), Color(0xFFD9A021), Color(0xFF9C6A0A)])
              .createShader(Rect.fromCircle(center: c, radius: r)));
    canvas.drawCircle(
        c,
        r * 0.82,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = const Color(0xFF8E1B1B));
    final tp = TextPainter(
      text: const TextSpan(
          text: '完',
          style: TextStyle(
              color: Color(0xFF8E1B1B), fontSize: 86, fontWeight: FontWeight.w900)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
    for (var i = 0; i < 12; i++) {
      final a = i * math.pi / 6;
      canvas.drawCircle(c + Offset(math.cos(a), math.sin(a)) * (r * 0.92), 2.2,
          Paint()..color = const Color(0xFF8E1B1B));
    }
  }

  @override
  bool shouldRepaint(covariant SealPainter old) => false;
}
