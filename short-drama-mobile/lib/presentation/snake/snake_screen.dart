import 'dart:async';

import 'package:flutter/material.dart';
import '../../core/zt.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../core/hero_config.dart';
import '../../services/hero/snake_repository.dart';
import 'snake_engine.dart';
import 'snake_painter.dart';

/// Snake 贪吃蛇, a native Flutter screen (no webview, no external SDK).
/// Playable with the API down: the score always shows locally and the reward
/// card says plainly whether coins were credited.
class SnakeScreen extends StatefulWidget {
  const SnakeScreen({super.key, this.isTabActive = true, this.onClose});
  final bool isTabActive;
  final VoidCallback? onClose;

  @override
  State<SnakeScreen> createState() => _SnakeScreenState();
}

enum _Phase { ready, playing, paused, over }

class _SnakeScreenState extends State<SnakeScreen> with SingleTickerProviderStateMixin {
  final SnakeEngine _e = SnakeEngine();
  late final Ticker _ticker;
  _Phase _phase = _Phase.ready;
  Duration _last = Duration.zero;
  double _accMs = 0;
  double _t = 0;
  double _pulse = 0;
  int _best = 0;
  int _playMs = 0;
  SnakeReward? _reward;
  bool _submitting = false;
  int _earnedToday = 0;
  Offset? _panStart;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick)..start();
    SnakeRepository.instance.best().then((b) {
      if (mounted) setState(() => _best = b);
    });
    SnakeRepository.instance.status().then((s) {
      if (mounted && s != null) setState(() => _earnedToday = s.earnedToday);
    });
  }

  @override
  void didUpdateWidget(covariant SnakeScreen old) {
    super.didUpdateWidget(old);
    if (!widget.isTabActive && _phase == _Phase.playing) setState(() => _phase = _Phase.paused);
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _onTick(Duration now) {
    final dt = (now - _last).inMicroseconds / 1000.0;
    _last = now;
    _pulse = (_pulse + dt / 1600) % 1;
    if (_phase == _Phase.playing) {
      _accMs += dt.clamp(0, 60);
      _playMs += dt.clamp(0, 60).toInt();
      final step = _e.stepMs;
      while (_accMs >= step && _phase == _Phase.playing) {
        _accMs -= step;
        if (!_e.step()) {
          _gameOver();
          break;
        }
        HapticFeedback.selectionClick();
      }
      _t = (_accMs / step).clamp(0.0, 1.0);
    }
    if (mounted) setState(() {});
  }

  void _start() {
    _e.reset();
    _accMs = 0;
    _t = 0;
    _playMs = 0;
    _reward = null;
    setState(() => _phase = _Phase.playing);
  }

  Future<void> _gameOver() async {
    HapticFeedback.heavyImpact();
    _phase = _Phase.over;
    _submitting = true;
    final score = _e.score;
    final r = await SnakeRepository.instance.submit(score, _playMs);
    if (!mounted) return;
    setState(() {
      _reward = r;
      _submitting = false;
      _best = score > _best ? score : _best;
      if (r.credited) _earnedToday = r.earnedToday;
    });
  }

  void _dir(SnakeDir d) {
    if (_phase == _Phase.ready) _start();
    _e.turn(d);
  }

  void _pan(Offset delta) {
    if (delta.distance < 14) return;
    if (delta.dx.abs() > delta.dy.abs()) {
      _dir(delta.dx > 0 ? SnakeDir.right : SnakeDir.left);
    } else {
      _dir(delta.dy > 0 ? SnakeDir.down : SnakeDir.up);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ppc = HeroConfig.gamePointsPerCoin;
    final cap = HeroConfig.gameDailyCapCoins;
    final coinsNow = HeroConfig.snakeCoinsFor(_e.score);
    return Container(
      key: const Key('snake_screen'),
      decoration: const BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2A060B), Color(0xFF0B0205)]),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
          child: Column(children: [
            Row(children: [
              _roundBtn(Icons.close_rounded, widget.onClose ?? () {}),
              Expanded(
                child: Column(children: [
                  Text(zt('贪吃蛇', 'Snake'), style: TextStyle(color: kSnakeGold, fontSize: 20, fontWeight: FontWeight.w800)),
                  Text(zt('龙年 · 福', 'FESTIVE'), style: TextStyle(color: Colors.white54, fontSize: 11, letterSpacing: 1.2)),
                ]),
              ),
              _roundBtn(_phase == _Phase.paused ? Icons.play_arrow_rounded : Icons.pause_rounded, () {
                if (_phase == _Phase.playing) setState(() => _phase = _Phase.paused);
                else if (_phase == _Phase.paused) setState(() => _phase = _Phase.playing);
              }),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: _stat(zt('得分', 'SCORE'), '${_e.score}', Colors.white)),
              const SizedBox(width: 8),
              Expanded(child: _stat(zt('最高分', 'BEST'), '$_best', kSnakeGold)),
              const SizedBox(width: 8),
              Expanded(child: _stat(zt('金币', 'COINS'), '$coinsNow', Colors.white, coin: true)),
            ]),
            const SizedBox(height: 10),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: kSnakeGoldDeep, width: 1.6),
                  boxShadow: [BoxShadow(color: kSnakeCrimson.withValues(alpha: 0.35), blurRadius: 24)],
                  color: const Color(0xFF1A0508),
                ),
                clipBehavior: Clip.antiAlias,
                child: LayoutBuilder(builder: (context, box) {
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onPanStart: (d) => _panStart = d.localPosition,
                    onPanUpdate: (d) {
                      if (_panStart == null) return;
                      final delta = d.localPosition - _panStart!;
                      if (delta.distance >= 14) {
                        _pan(delta);
                        _panStart = d.localPosition;
                      }
                    },
                    onTap: () {
                      if (_phase == _Phase.ready || _phase == _Phase.over) _start();
                      else if (_phase == _Phase.paused) setState(() => _phase = _Phase.playing);
                    },
                    child: Stack(children: [
                      Positioned.fill(child: CustomPaint(painter: SnakePainter(engine: _e, t: _t, pulse: _pulse))),
                      if (_phase == _Phase.ready) _overlay(zt('点击或滑动开始', 'Tap or swipe to start'), ''),
                      if (_phase == _Phase.paused) _overlay(zt('已暂停', 'Paused'), zt('点击继续', 'Tap to resume')),
                      if (_phase == _Phase.over) _rewardCard(ppc, cap),
                    ]),
                  );
                }),
              ),
            ),
            const SizedBox(height: 8),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text(zt('滑动控制方向', 'Swipe to steer'), style: TextStyle(color: Colors.white60, fontSize: 12)),
              Text('${zt('今日', 'Today')} $_earnedToday / $cap', style: const TextStyle(color: Colors.white60, fontSize: 12)),
            ]),
            const SizedBox(height: 4),
          ]),
        ),
      ),
    );
  }

  Widget _overlay(String en, String zh) => Positioned.fill(
        child: Container(
          // Dim the board only lightly and keep the text in the lower third:
          // the snake starts in the middle and must stay visible.
          color: Colors.black.withValues(alpha: 0.25),
          alignment: const Alignment(0, 0.72),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(en, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
            if (zh.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(zh, style: const TextStyle(color: kSnakeGold, fontSize: 14)),
            ],
            const SizedBox(height: 10),
            Text('1 coin per ${HeroConfig.gamePointsPerCoin} points · daily limit ${HeroConfig.gameDailyCapCoins} coins',
                style: const TextStyle(color: Colors.white60, fontSize: 12)),
          ]),
        ),
      );

  Widget _rewardCard(int ppc, int cap) {
    final r = _reward;
    final score = _e.score;
    String maths;
    String note;
    if (_submitting || r == null) {
      maths = 'Counting your reward…';
      note = '';
    } else if (!r.credited) {
      maths = '$score points ÷ $ppc = ${HeroConfig.snakeCoinsFor(score)} coins (not credited)';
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
        color: Colors.black.withValues(alpha: 0.7),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(22),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(zt('游戏结束', 'Game over'), style: TextStyle(color: kSnakeGold, fontSize: 22, fontWeight: FontWeight.w800)),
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
            key: const Key('snake_play_again'),
            style: FilledButton.styleFrom(backgroundColor: kSnakeGold, foregroundColor: Colors.black),
            onPressed: _submitting ? null : _start,
            child: Text(zt('再来一局', 'Play again')),
          ),
        ]),
      ),
    );
  }

  Widget _roundBtn(IconData i, VoidCallback f) => Material(
        color: const Color(0xFF2A0C10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Color(0x33FFFFFF))),
        child: InkWell(onTap: f, borderRadius: BorderRadius.circular(14), child: SizedBox(width: 46, height: 46, child: Icon(i, color: Colors.white))),
      );

  Widget _stat(String l, String v, Color vc, {bool coin = false}) => Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        decoration: BoxDecoration(
          color: const Color(0xFF21090D),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0x33FFFFFF)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l, style: TextStyle(color: coin ? kSnakeGold : Colors.white60, fontSize: 10.5, fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Row(children: [
            if (coin) ...[const Icon(Icons.monetization_on_rounded, color: kSnakeGold, size: 20), const SizedBox(width: 4)],
            Text(v, style: TextStyle(color: vc, fontSize: 26, fontWeight: FontWeight.w900)),
          ]),
        ]),
      );
}
