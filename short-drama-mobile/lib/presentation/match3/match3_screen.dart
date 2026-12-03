import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../core/zt.dart';
import 'package:flutter/services.dart';

import '../../core/hero_config.dart';
import '../../services/hero/snake_repository.dart';
import '../snake/snake_painter.dart' show kSnakeGold, kSnakeGoldDeep, kSnakeCrimson;
import 'match3_engine.dart';

/// Match-3 消消乐, native Flutter. Same economy and daily cap as Snake
/// (`hero.snake.*` settings, endpoint /games/match3/score). Playable offline.
class Match3Screen extends StatefulWidget {
  const Match3Screen({super.key});
  @override
  State<Match3Screen> createState() => _Match3ScreenState();
}

class _Match3ScreenState extends State<Match3Screen> {
  final Match3Engine _e = Match3Engine();
  (int, int)? _sel;
  bool _busy = false;
  bool _over = false;
  bool _submitting = false;
  SnakeReward? _reward;
  int _best = 0;
  int _earnedToday = 0;
  final Stopwatch _clock = Stopwatch();
  Set<(int, int)> _flash = {};

  @override
  void initState() {
    super.initState();
    SnakeRepository.instance.best('match3').then((b) => mounted ? setState(() => _best = b) : null);
    SnakeRepository.instance.status(game: 'match3').then((s) {
      if (mounted && s != null) setState(() => _earnedToday = s.earnedToday);
    });
  }

  void _restart() {
    _e.reset();
    _sel = null;
    _over = false;
    _reward = null;
    _clock.reset();
    setState(() {});
  }

  Future<void> _tap(int r, int c) async {
    if (_busy || _over) return;
    if (!_clock.isRunning) _clock.start();
    final cell = (r, c);
    if (_sel == null) {
      setState(() => _sel = cell);
      return;
    }
    final a = _sel!;
    if (a == cell) {
      setState(() => _sel = null);
      return;
    }
    if ((a.$1 - r).abs() + (a.$2 - c).abs() != 1) {
      setState(() => _sel = cell);
      return;
    }
    _busy = true;
    final steps = _e.trySwap(a, cell);
    if (steps == null) {
      HapticFeedback.lightImpact();
      setState(() => _sel = null);
      _busy = false;
      return;
    }
    HapticFeedback.selectionClick();
    setState(() {
      _sel = null;
      _flash = steps.first;
    });
    await Future<void>.delayed(const Duration(milliseconds: 180));
    if (!mounted) return;
    setState(() => _flash = {});
    _busy = false;
    if (_e.over) await _finish();
  }

  Future<void> _finish() async {
    _clock.stop();
    _over = true;
    _submitting = true;
    setState(() {});
    final score = _e.score;
    final r = await SnakeRepository.instance.submit(score, _clock.elapsedMilliseconds, game: 'match3');
    if (!mounted) return;
    setState(() {
      _reward = r;
      _submitting = false;
      if (score > _best) _best = score;
      if (r.credited) _earnedToday = r.earnedToday;
    });
  }

  @override
  Widget build(BuildContext context) {
    final cap = HeroConfig.gameDailyCapCoins;
    final ppc = HeroConfig.gamePointsPerCoin;
    final progress = (_e.score / _e.goal).clamp(0.0, 1.0);
    return Container(
      key: const Key('match3_screen'),
      decoration: const BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2A060B), Color(0xFF0B0205)]),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
        child: Column(children: [
          Text(zt('消消乐', 'Match-3'), style: TextStyle(color: kSnakeGold, fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: _chip(zt('得分', 'SCORE'), '${_e.score}', Colors.white)),
            const SizedBox(width: 8),
            Expanded(child: _chip(zt('步数', 'MOVES'), '${_e.moves}', kSnakeGold)),
            const SizedBox(width: 8),
            Expanded(child: _chip(zt('金币', 'COINS'), '${_e.score ~/ ppc}', Colors.white, coin: true)),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Text(zt('目标', 'Goal'), style: TextStyle(color: Colors.white70, fontSize: 12)),
            const SizedBox(width: 8),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(value: progress, minHeight: 10, backgroundColor: const Color(0xFF3A1015), valueColor: const AlwaysStoppedAnimation(kSnakeGold)),
              ),
            ),
            const SizedBox(width: 8),
            Text('${_e.score}/${_e.goal}', style: const TextStyle(color: kSnakeGold, fontSize: 12)),
          ]),
          const SizedBox(height: 8),
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: _e.cols / _e.rows,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: kSnakeGoldDeep, width: 1.6),
                    boxShadow: [BoxShadow(color: kSnakeCrimson.withValues(alpha: 0.35), blurRadius: 24)],
                    color: const Color(0xFF1A0508),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: LayoutBuilder(builder: (context, box) {
                    final cw = box.maxWidth / _e.cols;
                    final ch = box.maxHeight / _e.rows;
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapUp: (d) {
                        final c = (d.localPosition.dx / cw).floor().clamp(0, _e.cols - 1);
                        final r = (d.localPosition.dy / ch).floor().clamp(0, _e.rows - 1);
                        _tap(r, c);
                      },
                      child: Stack(children: [
                        Positioned.fill(child: CustomPaint(painter: _BoardPainter(_e, _sel, _flash))),
                        if (_over) _rewardCard(ppc),
                      ]),
                    );
                  }),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('${zt('最高分', 'Best')} $_best', style: const TextStyle(color: Colors.white60, fontSize: 12)),
            Text('${zt('今日', 'Today')} $_earnedToday / $cap', style: const TextStyle(color: Colors.white60, fontSize: 12)),
          ]),
          Text('Tap a tile, then a neighbour to swap · 1 coin per ${HeroConfig.gamePointsPerCoin} points', style: const TextStyle(color: Colors.white38, fontSize: 11)),
        ]),
      ),
    );
  }

  Widget _rewardCard(int ppc) {
    final r = _reward;
    final score = _e.score;
    String maths, note = '';
    if (_submitting || r == null) {
      maths = 'Counting your reward…';
    } else if (!r.credited) {
      maths = '$score points ÷ $ppc = ${score ~/ ppc} coins (not credited)';
      note = r.message ?? 'Crediting is unavailable right now. Your score is kept on this device.';
    } else if (r.capped && r.coins == 0) {
      maths = '$score points ÷ ${r.pointsPerCoin} = ${score ~/ r.pointsPerCoin} coins, but today\'s limit is used up (${r.earnedToday}/${r.dailyCap}).';
      note = 'You can keep playing for fun. The limit resets tomorrow.';
    } else {
      final raw = score ~/ r.pointsPerCoin;
      maths = '$score points ÷ ${r.pointsPerCoin} = $raw coins${r.coins < raw ? ' (limit reached, ${r.coins} credited)' : ''}';
      note = 'Earned: +${r.coins} coins. Left today: ${r.remainingToday} of ${r.dailyCap}.';
    }
    return Positioned.fill(
      child: Container(
        color: Colors.black.withValues(alpha: 0.72),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(22),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(zt('步数用完', 'Out of moves'), style: TextStyle(color: kSnakeGold, fontSize: 22, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          Text('Score $score', style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900)),
          const SizedBox(height: 10),
          Text(maths, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.4)),
          if (note.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(note, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.4)),
          ],
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('match3_play_again'),
            style: FilledButton.styleFrom(backgroundColor: kSnakeGold, foregroundColor: Colors.black),
            onPressed: _submitting ? null : _restart,
            child: Text(zt('再来一局', 'Play again')),
          ),
        ]),
      ),
    );
  }

  Widget _chip(String l, String v, Color vc, {bool coin = false}) => Container(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
        decoration: BoxDecoration(color: const Color(0xFF21090D), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0x33FFFFFF))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l, style: TextStyle(color: coin ? kSnakeGold : Colors.white60, fontSize: 10.5, fontWeight: FontWeight.w700)),
          Row(children: [
            if (coin) ...[const Icon(Icons.monetization_on_rounded, color: kSnakeGold, size: 18), const SizedBox(width: 4)],
            Text(v, style: TextStyle(color: vc, fontSize: 22, fontWeight: FontWeight.w900)),
          ]),
        ]),
      );
}

class _BoardPainter extends CustomPainter {
  _BoardPainter(this.e, this.sel, this.flash);
  final Match3Engine e;
  final (int, int)? sel;
  final Set<(int, int)> flash;

  @override
  void paint(Canvas canvas, Size size) {
    final cw = size.width / e.cols, ch = size.height / e.rows;
    for (var r = 0; r < e.rows; r++) {
      for (var c = 0; c < e.cols; c++) {
        final rect = Rect.fromLTWH(c * cw, r * ch, cw, ch).deflate(2);
        final selected = sel == (r, c);
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(10)),
          Paint()..color = selected ? const Color(0xFF5A1A22) : const Color(0xFF2A0C10),
        );
        if (selected) {
          canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(10)), Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = kSnakeGold);
        }
        final k = e.grid[r][c];
        if (k < 0) continue;
        canvas.save();
        if (flash.contains((r, c))) canvas.saveLayer(rect, Paint()..color = Colors.white.withValues(alpha: 0.35));
        drawTile(canvas, rect.deflate(rect.width * 0.12), k);
        if (flash.contains((r, c))) canvas.restore();
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BoardPainter old) => true;
}

/// Six tile shapes: 0 red lantern, 1 gold ingot, 2 jade, 3 cloud, 4 plum blossom, 5 purple coin.
void drawTile(Canvas canvas, Rect r, int kind) {
  final cx = r.center.dx, cy = r.center.dy, s = math.min(r.width, r.height);
  final fill = Paint()..style = PaintingStyle.fill;
  final line = Paint()..style = PaintingStyle.stroke..strokeWidth = s * 0.05;
  switch (kind) {
    case 0:
      final body = Rect.fromCenter(center: Offset(cx, cy), width: s * 0.8, height: s * 0.66);
      canvas.drawOval(body, fill..color = const Color(0xFFD7263D));
      canvas.drawOval(body, line..color = const Color(0xFFFFC857));
      canvas.drawRect(Rect.fromCenter(center: Offset(cx, cy - s * 0.38), width: s * 0.3, height: s * 0.1), fill..color = const Color(0xFFFFC857));
      canvas.drawLine(Offset(cx, cy + s * 0.33), Offset(cx, cy + s * 0.5), line..color = const Color(0xFFFFC857));
      break;
    case 1:
      final p = Path()
        ..moveTo(cx - s * 0.5, cy - s * 0.1)
        ..quadraticBezierTo(cx, cy - s * 0.5, cx + s * 0.5, cy - s * 0.1)
        ..lineTo(cx + s * 0.32, cy + s * 0.32)
        ..lineTo(cx - s * 0.32, cy + s * 0.32)
        ..close();
      canvas.drawPath(p, fill..color = const Color(0xFFFFC857));
      canvas.drawPath(p, line..color = const Color(0xFFB8860B));
      canvas.drawOval(Rect.fromCenter(center: Offset(cx, cy - s * 0.02), width: s * 0.3, height: s * 0.14), line);
      break;
    case 2:
      canvas.drawCircle(Offset(cx, cy), s * 0.42, fill..color = const Color(0xFF2FBF8F));
      canvas.drawCircle(Offset(cx, cy), s * 0.42, line..color = const Color(0xFFB9F6DE));
      canvas.drawCircle(Offset(cx, cy), s * 0.13, Paint()..color = const Color(0xFF1A0508));
      break;
    case 3:
      fill.color = const Color(0xFF7FD6F0);
      canvas.drawCircle(Offset(cx - s * 0.2, cy + s * 0.05), s * 0.22, fill);
      canvas.drawCircle(Offset(cx + s * 0.2, cy + s * 0.05), s * 0.22, fill);
      canvas.drawCircle(Offset(cx, cy - s * 0.1), s * 0.26, fill);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, cy + s * 0.18), width: s * 0.8, height: s * 0.25), Radius.circular(s * 0.12)), fill);
      break;
    case 4:
      fill.color = const Color(0xFFFF8FB1);
      for (var i = 0; i < 5; i++) {
        final a = -math.pi / 2 + i * 2 * math.pi / 5;
        canvas.drawCircle(Offset(cx + math.cos(a) * s * 0.24, cy + math.sin(a) * s * 0.24), s * 0.2, fill);
      }
      canvas.drawCircle(Offset(cx, cy), s * 0.1, Paint()..color = const Color(0xFFFFC857));
      break;
    default:
      canvas.drawCircle(Offset(cx, cy), s * 0.42, fill..color = const Color(0xFF8E44AD));
      canvas.drawCircle(Offset(cx, cy), s * 0.42, line..color = const Color(0xFFFFC857));
      canvas.drawRect(Rect.fromCenter(center: Offset(cx, cy), width: s * 0.2, height: s * 0.2), Paint()..color = const Color(0xFF1A0508));
  }
}
