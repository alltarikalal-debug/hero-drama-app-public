import '../games/game_result.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../../core/zt.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/hero_config.dart';
import '../../services/media/audio_service.dart';
import '../../l10n/app_localizations.dart';
import '../../services/snake/snake_repository.dart';
import '../../theme/typography.dart';
import '../../theme/world_theme.dart';
import '../../widgets/confetti_burst.dart';
import '../snake/snake_painter.dart' show kSnakeGold, kSnakeGoldDeep, kSnakeCrimson;
import 'match3_engine.dart';
import 'match3_fx.dart';
import '../../theme/app_theme.dart';
import '../drama/widgets/coin_balance_header.dart';

/// Match-3 消消乐 v2: animated cascades, special tiles (rocket / bomb /
/// rainbow firecracker), levels, floating scores, sound and haptics on every
/// action. Same economy and daily cap as Snake (`hero.snake.*` settings,
/// endpoint /games/match3/score). Playable offline.
/// 155: the level-complete bonus lands in the score before the advance, so
/// the goal row printed "128/60" above its own denominator while the banner
/// was up. The numerator is clamped to the goal it is measuring, and never
/// goes negative.
String match3GoalLabel(int levelScore, int goal) {
  final shown = levelScore.clamp(0, goal);
  return '$shown/$goal';
}

class Match3Screen extends StatefulWidget {
  const Match3Screen(
      {super.key, this.startMoves = 20, this.isTabActive = true, this.seed});

  /// Board seed. Null in the app, where the board should differ every game; a
  /// render passes one so two runs of the same code produce the same picture.
  final int? seed;

  /// The engine's move budget. Tests pass a small number so the game-over card
  /// can be rendered without playing 20 real matches.
  final int startMoves;

  /// False while the Games tab is not the visible one. The shell keeps this
  /// screen mounted in an IndexedStack on every tab, so without this the board
  /// kept animating and the match clock kept counting behind Discover.
  final bool isTabActive;
  @override
  State<Match3Screen> createState() => _Match3ScreenState();
}

class _Match3ScreenState extends State<Match3Screen> with SingleTickerProviderStateMixin {
  late final Match3Engine _e =
      Match3Engine(startMoves: widget.startMoves, seed: widget.seed);
  final Match3Fx _fx = Match3Fx();
  final GlobalKey<ConfettiBurstState> _confetti = GlobalKey<ConfettiBurstState>();
  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;

  /// What the board shows right now; trails the engine during animation.
  late List<List<int>> _view = [for (final row in _e.grid) List.of(row)];
  (int, int)? _sel;
  bool _busy = false;
  bool _over = false;
  bool _submitting = false;
  bool _warnedLow = false;
  SnakeReward? _reward;
  int _best = 0;
  int _earnedToday = 0;
  final Stopwatch _clock = Stopwatch();

  int _level = 1;
  int _levelStartScore = 0;
  bool _levelBanner = false;

  // animation state
  List<M3Fall>? _falls;
  double _fallT = 1;
  double _fallDur = 0.22;
  final Set<(int, int)> _flash = {};
  final Map<(int, int), double> _spawned = {}; // cell -> fx.time when created
  ((int, int), (int, int))? _hint;
  double _lastInput = 0;

  // Four kinds, not six: the gold ingot and the purple coin are gone because
  // both read as money on a board whose reward is a coin, and the moon/star
  // pair this replaced would have had the same problem. These four differ in
  // both hue and silhouette at 60px.
  static const _tileColors = [
    Color(0xFFD7263D), // lantern
    Color(0xFF2FBF8F), // jade
    AppTheme.sky, // cloud
    Color(0xFFFF8FB1), // blossom
  ];

  Color get _accent => WorldTheme.accent ?? kSnakeCrimson;

  int get _goal => 60 + (_level - 1) * 40;
  int get _levelScore => _e.score - _levelStartScore;



  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick)..start();
    // Hidden at first mount (the Games tab is not always the opening tab).
    _ticker.muted = !widget.isTabActive;
    SnakeRepository.instance.best('match3').then((b) => mounted ? setState(() => _best = b) : null);
    SnakeRepository.instance.status(game: 'match3').then((s) {
      if (mounted && s != null) setState(() => _earnedToday = s.earnedToday);
    });
    SharedPreferences.getInstance().then((p) {
      final lv = p.getInt('hero.m3.level') ?? 1;
      if (mounted && lv > 1) setState(() => _level = lv);
    });
  }

  /// True while the match clock is stopped only because the tab is hidden.
  /// Without this the play duration submitted with the score counted time
  /// spent on other tabs, which is both wrong and easy to read as a fake score.
  bool _clockHeld = false;

  @override
  void didUpdateWidget(covariant Match3Screen old) {
    super.didUpdateWidget(old);
    if (widget.isTabActive == old.isTabActive) return;
    // A hidden tab must not keep repainting.
    _ticker.muted = !widget.isTabActive;
    if (!widget.isTabActive) {
      _clockHeld = _clock.isRunning;
      _clock.stop();
    } else if (_clockHeld && !_over) {
      _clockHeld = false;
      _clock.start();
    }
  }

  @override
  void dispose() {
    GameResult.match3Over.value = false;
    _ticker.dispose();
    _fx.dispose();
    super.dispose();
  }

  void _onTick(Duration elapsed) {
    final dt = (elapsed - _lastTick).inMicroseconds / 1e6;
    _lastTick = elapsed;
    if (dt <= 0 || dt > 0.5) return;
    _fx.tick(dt);
    if (_falls != null && _fallT < 1) {
      _fallT = (_fallT + dt / _fallDur).clamp(0.0, 1.0);
    }
    // idle hint after 4.5 s
    if (!_busy && !_over && _fx.time - _lastInput > 4.5 && _hint == null) {
      // Without setState the hint ring was set and never painted.
      setState(() => _hint = _e.hint());
    }
  }

  void _sfx(String name) => AudioService.instance?.sfx(name);

  void _restart() {
    _e.reset();
    _view = [for (final row in _e.grid) List.of(row)];
    _sel = null;
    _over = false;
    _reward = null;
    _level = 1;
    _levelStartScore = 0;
    _warnedLow = false;
    _hint = null;
    _flash.clear();
    _spawned.clear();
    _clock.reset();
    SharedPreferences.getInstance().then((p) => p.setInt('hero.m3.level', 1));
    setState(() {});
  }

  Future<void> _tap(int r, int c) async {
    if (_busy || _over) return;
    _lastInput = _fx.time;
    _hint = null;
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
    setState(() => _busy = true);
    _view = [for (final row in _e.grid) List.of(row)]; // pre-swap snapshot
    final steps = _e.trySwap(a, cell);
    // The swap sound belongs to a swap that happened, not to a selection.
    if (steps != null) _sfx('m3_swap');
    if (steps == null) {
      HapticFeedback.lightImpact();
      _sfx('m3_reject');
      _fx.shake(2.5);
      setState(() {
        _sel = null;
        _busy = false;
      });
      return;
    }
    HapticFeedback.selectionClick();
    setState(() => _sel = null);
    await _animate(steps);
    if (!mounted) return;
    if (!_e.over && _e.moves <= 5 && !_warnedLow) {
      _warnedLow = true;
      _sfx('m3_warn');
    }
    if (_e.over) {
      await _finish();
    } else if (_levelScore >= _goal) {
      await _levelComplete();
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _animate(List<M3Step> steps) async {
    for (var i = 0; i < steps.length; i++) {
      final step = steps[i];
      // sounds + haptics by what happened
      final firedVals = step.fired.values;
      final hasBomb = firedVals.any((v) => Match3Engine.specialOf(v) == Match3Engine.specBomb);
      final hasLine = firedVals.any((v) {
        final s = Match3Engine.specialOf(v);
        return s == Match3Engine.specLineH || s == Match3Engine.specLineV;
      });
      final hasRainbow = firedVals.any((v) => Match3Engine.specialOf(v) == Match3Engine.specRainbow) ||
          step.clearedValues.values.any((v) => Match3Engine.specialOf(v) == Match3Engine.specRainbow);
      _sfx(i >= 3 ? 'm3_pop3' : 'm3_pop${i + 1}');
      if (i > 0) _sfx('m3_cascade');
      if (hasLine) _sfx('m3_line');
      if (hasRainbow) _sfx('m3_rainbow');
      if (hasBomb) {
        _sfx('m3_bomb');
        HapticFeedback.mediumImpact();
        _fx.shake(7);
      }
      if (step.created.isNotEmpty) _sfx('m3_special');

      // particles + popup at the clear centroid
      double sx = 0, sy = 0;
      final box = _boardBox;
      final cw = box.width / _e.cols, ch = box.height / _e.rows;
      for (final cell in step.cleared) {
        final v = step.clearedValues[cell] ?? 0;
        final k = Match3Engine.kindOf(v);
        final center = Offset((cell.$2 + 0.5) * cw, (cell.$1 + 0.5) * ch);
        sx += center.dx;
        sy += center.dy;
        _fx.burst(center, k < _tileColors.length ? _tileColors[k] : kSnakeGold);
        if (Match3Engine.specialOf(v) == Match3Engine.specBomb) _fx.ring(center, const Color(0xFFFF9E4A), maxRadius: cw * 2.2);
        if (Match3Engine.specialOf(v) == Match3Engine.specRainbow) _fx.ring(center, kSnakeGold, maxRadius: cw * 3);
      }
      if (step.cleared.isNotEmpty) {
        final n = step.cleared.length;
        _fx.popup(Offset(sx / n, sy / n), '+${step.gained}', i > 0 ? AppTheme.sky : kSnakeGold, fontSize: i > 0 ? 20 : 15);
      }
      if (i > 0) {
        _fx.popup(Offset(box.width / 2, box.height * 0.3), '${zt('连锁', 'CHAIN')} x${i + 1}!', AppTheme.goldSoft, fontSize: 26, life: 1.1);
      }
      for (final entry in step.created.entries) {
        _spawned[entry.key] = _fx.time;
        final center = Offset((entry.key.$2 + 0.5) * cw, (entry.key.$1 + 0.5) * ch);
        _fx.ring(center, kSnakeGold, maxRadius: cw * 1.2);
      }

      // flash the cleared cells, then remove them
      setState(() {
        _flash
          ..clear()
          ..addAll(step.cleared);
      });
      await Future<void>.delayed(const Duration(milliseconds: 170));
      if (!mounted) return;
      setState(() {
        _flash.clear();
        for (final cell in step.cleared) {
          _view[cell.$1][cell.$2] = -1;
        }
        step.created.forEach((cell, v) {
          _view[cell.$1][cell.$2] = v;
        });
        _falls = step.falls;
        _fallT = 0;
        var maxDist = 1;
        for (final f in step.falls) {
          maxDist = math.max(maxDist, (f.to - f.startRow).ceil());
        }
        _fallDur = math.min(0.10 + maxDist * 0.035, 0.34);
      });
      // The fall progress is advanced by the ticker, which is muted while the
      // tab is hidden. The snap below puts every tile in its final cell either
      // way, so leaving the tab mid-cascade must not spin this loop forever.
      while (_fallT < 1) {
        await Future<void>.delayed(const Duration(milliseconds: 16));
        if (!mounted) return;
        if (!widget.isTabActive) break;
      }
      setState(() {
        for (final f in _falls!) {
          _view[f.to][f.col] = f.value;
        }
        _falls = null;
      });
      await Future<void>.delayed(const Duration(milliseconds: 40));
      if (!mounted) return;
    }
    if (_e.shuffledLastMove) {
      _sfx('m3_shuffle');
      _fx.popup(Offset(_boardBox.width / 2, _boardBox.height / 2), zt('重新洗牌!', 'RESHUFFLE!'), kSnakeGold, fontSize: 24, life: 1.2);
    }
    setState(() {
      _view = [for (final row in _e.grid) List.of(row)];
      _spawned.removeWhere((cell, t) => _fx.time - t > 0.6);
    });
  }

  Size _boardBox = Size.zero;
  (int, int)? _panCell;

  Future<void> _levelComplete() async {
    final bonus = _e.moves * 5;
    _e.score += bonus;
    _sfx('m3_win');
    _confetti.currentState?.play();
    HapticFeedback.heavyImpact();
    setState(() => _levelBanner = true);
    _fx.popup(Offset(_boardBox.width / 2, _boardBox.height * 0.42), '${zt('目标达成', 'GOAL')} +$bonus', kSnakeGold, fontSize: 26, life: 1.4);
    await Future<void>.delayed(const Duration(milliseconds: 1600));
    if (!mounted) return;
    _level++;
    // 154: resetBoard() keeps the score now, so the level starts from zero
    // progress toward its own goal instead of -128, and level 1's coins are
    // paid from the score the run actually earned.
    _levelStartScore = _e.score;
    SharedPreferences.getInstance().then((p) => p.setInt('hero.m3.level', _level));
    _e.resetBoard();
    _warnedLow = false;
    setState(() {
      _levelBanner = false;
      _view = [for (final row in _e.grid) List.of(row)];
    });
    _fx.popup(Offset(_boardBox.width / 2, _boardBox.height * 0.42), '${zt('第', 'LEVEL')} $_level ${zt('关', '')}', AppTheme.sky, fontSize: 30, life: 1.3);
  }

  Future<void> _finish() async {
    _clock.stop();
    _sfx('m3_over');
    _over = true;
    _submitting = true;
    setState(() {});
    final score = _e.score;
    final r = await SnakeRepository.instance.submit(score, _clock.elapsedMilliseconds, game: 'match3');
    if (!mounted) return;
    if (r.credited && r.coins > 0) _sfx('m3_coin');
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
    final progress = (_levelScore / _goal).clamp(0.0, 1.0);
    GameResult.set(GameResult.match3Over, _over);
    return Container(
      key: const Key('match3_screen'),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [WorldTheme.accent?.withValues(alpha: 0.35) ?? AppTheme.wineDeep, AppTheme.wineBlack],
        ),
      ),
      // The board backdrop is a 9:16 screen frame (red and gold clouds around a
      // near-black centre), so it belongs behind the whole screen, not cropped
      // into the 8:9 board where only the empty middle would show.
      child: Stack(children: [
        Positioned.fill(
          child: Image.asset(
            'assets/games/match3/board_bg.webp',
            fit: BoxFit.cover,
            errorBuilder: (context, error, stack) => const SizedBox.shrink(),
          ),
        ),
        Positioned.fill(child: ColoredBox(color: const Color(0x1F000000))),
        Padding(
        // The floating music button sits at left 120, top safe+4 and is ~40 px
        // with its pulse ring: start below it so it never covers the MOVES card.
        padding: EdgeInsets.fromLTRB(14, 6 + 40 + MediaQuery.paddingOf(context).top, 14, 8),
        child: Column(children: [
          Row(children: [
            Expanded(child: _chip(zt('得分', 'SCORE'), '${_e.score}', Colors.white, compact: _compactChips)),
            const SizedBox(width: 8),
            Expanded(child: _chip(zt('步数', 'MOVES'), '${_e.moves}', _e.moves <= 5 ? AppTheme.redBright : kSnakeGold, compact: _compactChips)),
            const SizedBox(width: 8),
            Expanded(child: _chip(zt('关卡', 'LEVEL'), '$_level', AppTheme.sky, compact: _compactChips)),
            const SizedBox(width: 8),
            Expanded(child: _chip(zt('金币', 'COINS'), '${_e.score ~/ ppc}', Colors.white, coin: true, compact: _compactChips)),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Text(zt('目标', 'Goal'), style: const TextStyle(fontFamily: AppType.bodyFamily, fontFamilyFallback: AppType.fallback, color: Colors.white70, fontSize: 12)),
            const SizedBox(width: 8),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 10,
                  backgroundColor: const Color(0xFF3A1015),
                  valueColor: AlwaysStoppedAnimation(progress >= 0.85 ? kSnakeGold : _accent),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(match3GoalLabel(_levelScore, _goal), style: const TextStyle(fontFamily: AppType.bodyFamily, fontFamilyFallback: AppType.fallback, color: kSnakeGold, fontSize: 12)),
          ]),
          const SizedBox(height: 8),
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: _e.cols / _e.rows,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: WorldTheme.accent ?? kSnakeGoldDeep, width: 1.6),
                    boxShadow: [BoxShadow(color: _accent.withValues(alpha: 0.35), blurRadius: 24)],
                    color: const Color(0xFF1A0508),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: LayoutBuilder(builder: (context, box) {
                    _boardBox = Size(box.maxWidth, box.maxHeight);
                    final cw = box.maxWidth / _e.cols;
                    final ch = box.maxHeight / _e.rows;
                    // D52: the board is the only control on this screen and
                    // it had no name at either scale.
                    return Semantics(
                      label: 'Game board, tap two tiles to swap',
                      child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapUp: (d) {
                        final c = (d.localPosition.dx / cw).floor().clamp(0, _e.cols - 1);
                        final r = (d.localPosition.dy / ch).floor().clamp(0, _e.rows - 1);
                        _tap(r, c);
                      },
                      onPanDown: (d) {
                        final c = (d.localPosition.dx / cw).floor().clamp(0, _e.cols - 1);
                        final r = (d.localPosition.dy / ch).floor().clamp(0, _e.rows - 1);
                        _panCell = (r, c);
                      },
                      onPanUpdate: (d) {
                        final a = _panCell;
                        if (a == null || _busy || _over) return;
                        final dx = d.localPosition.dx - (a.$2 + 0.5) * cw;
                        final dy = d.localPosition.dy - (a.$1 + 0.5) * ch;
                        if (dx.abs() < cw * 0.4 && dy.abs() < ch * 0.4) return;
                        final dir = dx.abs() > dy.abs() ? (0, dx > 0 ? 1 : -1) : (dy > 0 ? 1 : -1, 0);
                        final b = (a.$1 + dir.$1, a.$2 + dir.$2);
                        _panCell = null;
                        if (b.$1 >= 0 && b.$1 < _e.rows && b.$2 >= 0 && b.$2 < _e.cols) {
                          _sel = a;
                          _tap(b.$1, b.$2);
                        }
                      },
                      onPanEnd: (_) => _panCell = null,
                      child: AnimatedBuilder(
                        animation: _fx,
                        builder: (context, _) {
                          final shake = _fx.shakeOffset;
                          return Transform.translate(
                            offset: shake,
                            child: Stack(children: [
                              // The screen already paints board_bg.webp behind
                              // everything; this second blit sat under the
                              // opaque cells and was never visible.
                              Positioned.fill(child: CustomPaint(painter: _BoardPainter(this))),
                              Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: Match3FxPainter(_fx)))),
                              Positioned.fill(child: IgnorePointer(child: ConfettiBurst(key: _confetti))),
                              if (_levelBanner)
                                Positioned.fill(
                                  child: IgnorePointer(
                                    child: Container(
                                      color: Colors.black.withValues(alpha: 0.45),
                                      alignment: Alignment.center,
                                      child: Text(zt('目标达成!', 'GOAL REACHED!'),
                                          style: const TextStyle(fontFamily: AppType.bodyFamily, fontFamilyFallback: AppType.fallback, color: kSnakeGold, fontSize: 30, fontWeight: FontWeight.w900, shadows: [Shadow(color: Colors.black87, blurRadius: 10)])),
                                    ),
                                  ),
                                ),
                            ]),
                          );
                        },
                      ),
                    ));
                  }),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          // At 200% the two lines are wider than one row, so the second one
          // takes its own run. They used to be ellipsised, which cost the cap
          // on "Today 0 / 120" and digits on "Best 1234" - the two numbers
          // this row exists to show.
          // Full width, so the pair still sits at the two edges at 100%:
          // a bare Wrap shrink-wraps and would centre the two labels.
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 8,
              runSpacing: 2,
              children: [
                Text('${zt('最高分', 'Best')} $_best', style: const TextStyle(fontFamily: AppType.bodyFamily, fontFamilyFallback: AppType.fallback, color: Colors.white60, fontSize: 12)),
                Text('${zt('今日', 'Today')} $_earnedToday / $cap', style: const TextStyle(fontFamily: AppType.bodyFamily, fontFamilyFallback: AppType.fallback, color: Colors.white60, fontSize: 12)),
              ],
            ),
          ),
          const SizedBox(height: 2),
          // The hint is one instruction now; the rules moved behind the help
          // button, where they can be read at any scale without costing the
          // board a single row.
          Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            Expanded(
              child: Text(
            (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).match3HowToPlay,
            textAlign: TextAlign.center,
            // Three lines at 100%, no ellipsis: the rules are the only
            // explanation of the game and the last one was cut to "swap a
            // special to fi...". Each rule is glued with non-breaking spaces
            // in the ARB, so a line can only break at a " · " separator and
            // never inside a rule (the bomb rule used to break as
            // "corner =" / "bomb"). At a larger text scale they take more
            // lines: the board above is the flexible part of the column and
            // gives up the height, because cut rules explain nothing.
            maxLines: _rulesLines(context),
            style: const TextStyle(fontFamily: AppType.bodyFamily, fontFamilyFallback: AppType.fallback, color: Colors.white38, fontSize: 11, height: 1.25),
              ),
            ),
            _helpButton(),
          ]),
        ]),
      ),
      // The title lives in the 46 dp band the music button already reserves,
      // to its left, so the board gets the 32 dp the title row used to take
      // (audit 28). FittedBox keeps it inside the 98 dp left of the button.
      Positioned(
        left: 14,
        top: MediaQuery.paddingOf(context).top + 6,
        width: 98,
        height: 40,
        child: Align(
          alignment: Alignment.centerLeft,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(zt('消消乐', 'Match-3'), style: const TextStyle(fontFamily: AppType.bodyFamily, fontFamilyFallback: AppType.fallback, color: kSnakeGold, fontSize: 20, fontWeight: FontWeight.w800)),
          ),
        ),
      ),
      // Last, so it covers the title band and the chrome: the snake card does
      // the same, and a full-screen card with a screen title painted over its
      // top-left corner is two treatments again.
      if (_over) _rewardCard(ppc),
      ]),
    );
  }

  /// The rules, behind a button. Same pattern as the snake screen's: a 48 dp
  /// hit box, a label a screen reader can say, and the rules in a dialog.
  Widget _helpButton() {
    final l10n = AppLocalizations.of(context) ??
        lookupAppLocalizations(const Locale('en'));
    return Semantics(
      label: 'How to play',
      button: true,
      child: SizedBox(
        width: 48,
        height: 48,
        child: IconButton(
          padding: EdgeInsets.zero,
          iconSize: 20,
          tooltip: zt('玩法', 'How to play'),
          icon: const Icon(Icons.help_outline, color: Colors.white70),
          onPressed: () => showDialog<void>(
            context: context,
            builder: (context) => AlertDialog(
              backgroundColor: const Color(0xF20B0205),
              title: Text(zt('玩法', 'How to play'),
                  style: const TextStyle(fontFamily: AppType.bodyFamily, fontFamilyFallback: AppType.fallback, color: Colors.white, fontSize: 16)),
              content: Text(l10n.match3Rules,
                  style: const TextStyle(fontFamily: AppType.bodyFamily, fontFamilyFallback: AppType.fallback, color: Colors.white70, fontSize: 13, height: 1.3)),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(zt('知道了', 'Got it')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _rewardCard(int ppc) => _rewardBody(ppc);

  Widget _rewardBody(int ppc) {
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    final r = _reward;
    final score = _e.score;
    String maths, note = '';
    if (_submitting || r == null) {
      maths = l10n.gameCountingReward;
    } else if (!r.credited) {
      maths = l10n.gameRewardNotCredited(score, ppc, score ~/ ppc);
      note = r.message ?? l10n.gameRewardCreditingUnavailable;
    } else if (r.capped && r.coins == 0) {
      maths = l10n.gameRewardLimitUsedUp(score, r.pointsPerCoin, score ~/ r.pointsPerCoin, r.earnedToday, r.dailyCap);
      note = l10n.gameRewardKeepPlaying;
    } else {
      final raw = score ~/ r.pointsPerCoin;
      maths = r.coins < raw
          ? l10n.gameRewardMathsLimited(score, r.pointsPerCoin, raw, r.coins)
          : l10n.gameRewardMaths(score, r.pointsPerCoin, raw);
      note = l10n.gameRewardEarned(r.coins, r.remainingToday, r.dailyCap);
    }
    // A full-screen card, the same shape as the snake one. It used to live inside
    // the board's Stack, so it was board-sized: at 200% its text clipped and Play
    // again measured 74.4,634.6..245.6,682.6 on a 568 screen - 114 dp below the
    // bottom edge, which is the only action on the card gone. The board behind is
    // decoration once the game is over and the score is on the card, and two games
    // in one app should not have two different game-over treatments.
    // 153's rule holds here too: the text may scroll, the action may not be cut.
    return Positioned.fill(
      // G3: the card is opaque and the screen behind it is inert, so the
      // covered tree must leave the semantics tree as well. BlockSemantics
      // drops the semantics of every earlier sibling in this Stack, which is
      // the board, the stat cards and the title band. Marking the card as a
      // dialog would not: a screen reader would still reach a board it cannot
      // see, which is worse than a button below the fold.
      child: BlockSemantics(
        child: Container(
        key: const Key('match3_over_card'),
        color: const Color(0xFF0B0205),
        child: SafeArea(
          child: Column(children: [
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Image.asset(
                      'assets/games/match3/reward_chest.webp',
                      width: 72,
                      height: 72,
                      errorBuilder: (context, error, stack) =>
                          const Icon(Icons.emoji_events_rounded, color: kSnakeGold, size: 56),
                    ),
                    const SizedBox(height: 8),
                    Text(zt('步数用完', 'Out of moves'), style: const TextStyle(fontFamily: AppType.bodyFamily, fontFamilyFallback: AppType.fallback, color: kSnakeGold, fontSize: 22, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    // Two lines, not one joined with a separator. At 200% the
                    // joined line wrapped and left the interpunct hanging at the
                    // end of "Level 1" with nothing after it, in en and in zh.
                    // A separator that only survives when the text fits will
                    // fail again the next time a translation is a character
                    // longer, so neither line carries one at any scale.
                    Text('${zt('到达关卡', 'Level')} $_level',
                        key: const Key('match3_over_level'),
                        style: const TextStyle(fontFamily: AppType.bodyFamily, fontFamilyFallback: AppType.fallback, color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 2),
                    Text('${zt('得分', 'Score')} $score',
                        key: const Key('match3_over_score'),
                        style: const TextStyle(fontFamily: AppType.bodyFamily, fontFamilyFallback: AppType.fallback, color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 10),
                    Text(maths, textAlign: TextAlign.center, style: const TextStyle(fontFamily: AppType.bodyFamily, fontFamilyFallback: AppType.fallback, color: Colors.white, fontSize: 14, height: 1.4)),
                    if (note.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(note, textAlign: TextAlign.center, style: const TextStyle(fontFamily: AppType.bodyFamily, fontFamilyFallback: AppType.fallback, color: Colors.white70, fontSize: 13, height: 1.4)),
                    ],
                  ]),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const Key('match3_play_again'),
                  style: FilledButton.styleFrom(
                    backgroundColor: kSnakeGold,
                    foregroundColor: Colors.black,
                    // Keep the button visible while the score is being saved: the
                    // default disabled colour is a dark ghost on the dark card.
                    disabledBackgroundColor: kSnakeGold.withValues(alpha: 0.45),
                    disabledForegroundColor: Colors.black87,
                  ),
                  onPressed: _submitting ? null : _restart,
                  child: Text(zt('再来一局', 'Play again')),
                ),
              ),
            ),
          ]),
        ),
        ),
      ),
    );
  }

  /// A 320 dp phone is where four stat cards stop fitting comfortably.
  bool get _compactChips => MediaQuery.sizeOf(context).width < 360;

  /// Four stat cards on one row at 320 leaves each about 70 dp. Compact keeps
  /// the row and the height, drops the coin glyph (the gold label carries it),
  /// and spends the space on a bigger label and number instead of a smaller
  /// font - all four numbers stay.
  /// The four stat cards hold their text at 1.3x: at 200% the labels clipped to
  /// "SC / MO / LEV" in a card about 70 dp wide, and a card cannot say SC.
  /// Lines the rules caption may take. Three at 100%, more as the text
  /// grows, so a reader at 200% gets the whole rules text.
  int _rulesLines(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(11) / 11;
    return (3 * scale).ceil().clamp(3, 9);
  }

  Widget _chip(String l, String v, Color vc, {bool coin = false, bool compact = false}) {
    final mq = MediaQuery.of(context);
    return MediaQuery(
      data: mq.copyWith(textScaler: mq.textScaler.clamp(maxScaleFactor: 1.3)),
      child: _chipBody(l, v, vc, coin: coin, compact: compact),
    );
  }

  Widget _chipBody(String l, String v, Color vc, {bool coin = false, bool compact = false}) => Container(
        padding: EdgeInsets.fromLTRB(compact ? 7 : 10, 6, compact ? 7 : 10, 6),
        decoration: BoxDecoration(color: const Color(0xFF21090D), borderRadius: BorderRadius.circular(14), border: Border.all(color: AppTheme.white20)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // The label clamps at 1.3 with the rest of the control type, but
          // four chips across a 320 screen leave 53 dp for it, and "SCORE"
          // at 1.3 is wider than that: scaled down to fit rather than clipped
          // mid-word.
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(l,
                maxLines: 1,
                overflow: TextOverflow.clip,
                style: TextStyle(fontFamily: AppType.bodyFamily, fontFamilyFallback: AppType.fallback, color: coin ? kSnakeGold : Colors.white60, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: compact ? 0.2 : 0.6)),
          ),
          Row(children: [
            if (coin && !compact) ...[const CoinGlyph(size: 16), const SizedBox(width: 3)],
            Flexible(child: Text(v, maxLines: 1, overflow: TextOverflow.clip, style: TextStyle(fontFamily: AppType.bodyFamily, fontFamilyFallback: AppType.fallback, color: vc, fontSize: compact ? 18 : 17, fontWeight: FontWeight.w900))),
          ]),
        ]),
      );
}

class _BoardPainter extends CustomPainter {
  _BoardPainter(this.s) : super(repaint: s._fx);
  final _Match3ScreenState s;

  @override
  void paint(Canvas canvas, Size size) {
    final e = s._e;
    final cw = size.width / e.cols, ch = size.height / e.rows;
    final falls = s._falls;
    // cells hidden while tiles fall past them
    final hidden = <(int, int)>{};
    if (falls != null) {
      for (final f in falls) {
        hidden.add((f.to, f.col));
        if (!f.fresh) hidden.add((f.from, f.col));
      }
    }
    final pulse = 0.5 + 0.5 * math.sin(s._fx.time * 5);
    for (var r = 0; r < e.rows; r++) {
      for (var c = 0; c < e.cols; c++) {
        final rect = Rect.fromLTWH(c * cw, r * ch, cw, ch).deflate(2);
        final selected = s._sel == (r, c);
        // The pressed cell reads at 320: a brighter well, a thicker gold ring
        // and a glow, and the tile itself grows a little under the finger.
        if (selected) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(rect.inflate(1), const Radius.circular(11)),
            Paint()
              ..color = kSnakeGold.withValues(alpha: 0.45)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
          );
        }
        final hinted = s._hint != null && (s._hint!.$1 == (r, c) || s._hint!.$2 == (r, c));
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(10)),
          Paint()..color = selected ? const Color(0xFF7A2530) : const Color(0xFF2A0C10),
        );
        if (selected) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(rect, const Radius.circular(10)),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.6
              ..color = kSnakeGold,
          );
        } else if (hinted) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(rect, const Radius.circular(10)),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.6 + pulse * 1.4
              ..color = AppTheme.sky.withValues(alpha: 0.35 + 0.55 * pulse),
          );
        }
        if (hidden.contains((r, c))) continue;
        final k = s._view[r][c];
        if (k < 0) continue;
        var tileRect = rect.deflate(rect.width * (selected ? 0.09 : 0.12));
        final born = s._spawned[(r, c)];
        if (born != null) {
          final t = ((s._fx.time - born) / 0.35).clamp(0.0, 1.0);
          final sc = 0.3 + 0.7 * Curves.easeOutBack.transform(t);
          tileRect = Rect.fromCenter(center: tileRect.center, width: tileRect.width * sc, height: tileRect.height * sc);
        }
        canvas.save();
        if (s._flash.contains((r, c))) canvas.saveLayer(rect, Paint()..color = Colors.white.withValues(alpha: 0.4));
        drawTile(canvas, tileRect, k);
        if (s._flash.contains((r, c))) canvas.restore();
        canvas.restore();
      }
    }
    // falling tiles on top, at interpolated rows
    if (falls != null) {
      final t = Curves.easeIn.transform(s._fallT);
      for (final f in falls) {
        final row = f.startRow + (f.to - f.startRow) * t;
        final rect = Rect.fromLTWH(f.col * cw, row * ch, cw, ch).deflate(2).deflate(cw * 0.10);
        drawTile(canvas, rect, f.value);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BoardPainter old) => true;
}

/// Four tile shapes: 0 red lantern, 1 jade, 2 cloud, 3 plum blossom. The gold
/// ingot and the purple coin were dropped: both read as money on a board whose
/// reward is a coin. Special overlays: rocket stripes (lineH/lineV), bomb fuse
/// glow, rainbow swirl.
void drawTile(Canvas canvas, Rect r, int value) {
  final kind = Match3Engine.kindOf(value);
  final spec = Match3Engine.specialOf(value);
  final cx = r.center.dx, cy = r.center.dy, s = math.min(r.width, r.height);
  final fill = Paint()..style = PaintingStyle.fill;
  final line = Paint()..style = PaintingStyle.stroke..strokeWidth = s * 0.05;

  if (spec == Match3Engine.specRainbow) {
    // rainbow firecracker: swirl of all tile colours
    for (var i = 0; i < _Match3ScreenState._tileColors.length; i++) {
      final a0 = i * math.pi / 3;
      canvas.drawArc(
        Rect.fromCircle(center: Offset(cx, cy), radius: s * 0.40),
        a0,
        math.pi / 3 - 0.12,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.16
          ..strokeCap = StrokeCap.round
          ..color = _Match3ScreenState._tileColors[i],
      );
    }
    canvas.drawCircle(Offset(cx, cy), s * 0.13, fill..color = Colors.white);
    canvas.drawCircle(Offset(cx, cy), s * 0.42, line..color = kSnakeGold);
    return;
  }

  switch (kind) {
    case 0:
      final body = Rect.fromCenter(center: Offset(cx, cy), width: s * 0.8, height: s * 0.66);
      canvas.drawOval(body, fill..color = const Color(0xFFD7263D));
      canvas.drawOval(body, line..color = AppTheme.goldSoft);
      canvas.drawRect(Rect.fromCenter(center: Offset(cx, cy - s * 0.38), width: s * 0.3, height: s * 0.1), fill..color = AppTheme.goldSoft);
      canvas.drawLine(Offset(cx, cy + s * 0.33), Offset(cx, cy + s * 0.5), line..color = AppTheme.goldSoft);
      break;
    case 1:
      canvas.drawCircle(Offset(cx, cy), s * 0.42, fill..color = const Color(0xFF2FBF8F));
      canvas.drawCircle(Offset(cx, cy), s * 0.42, line..color = const Color(0xFFB9F6DE));
      canvas.drawCircle(Offset(cx, cy), s * 0.13, Paint()..color = const Color(0xFF1A0508));
      break;
    case 2:
      fill.color = AppTheme.sky;
      canvas.drawCircle(Offset(cx - s * 0.2, cy + s * 0.05), s * 0.22, fill);
      canvas.drawCircle(Offset(cx + s * 0.2, cy + s * 0.05), s * 0.22, fill);
      canvas.drawCircle(Offset(cx, cy - s * 0.1), s * 0.26, fill);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, cy + s * 0.18), width: s * 0.8, height: s * 0.25), Radius.circular(s * 0.12)), fill);
      break;
    case 3:
      fill.color = const Color(0xFFFF8FB1);
      for (var i = 0; i < 5; i++) {
        final a = -math.pi / 2 + i * 2 * math.pi / 5;
        canvas.drawCircle(Offset(cx + math.cos(a) * s * 0.24, cy + math.sin(a) * s * 0.24), s * 0.2, fill);
      }
      canvas.drawCircle(Offset(cx, cy), s * 0.1, Paint()..color = AppTheme.goldSoft);
      break;
    default:
      // Unreachable while kinds is 4; drawn as the lantern rather than as a
      // shape of its own so no fifth tile can appear by accident.
      final body = Rect.fromCenter(center: Offset(cx, cy), width: s * 0.8, height: s * 0.66);
      canvas.drawOval(body, fill..color = const Color(0xFFD7263D));
      canvas.drawOval(body, line..color = AppTheme.goldSoft);
  }

  // special overlays
  if (spec == Match3Engine.specLineH || spec == Match3Engine.specLineV) {
    final stripe = Paint()
      ..color = Colors.white.withValues(alpha: 0.9)
      ..strokeWidth = s * 0.07
      ..strokeCap = StrokeCap.round;
    if (spec == Match3Engine.specLineH) {
      canvas.drawLine(Offset(cx - s * 0.34, cy), Offset(cx + s * 0.34, cy), stripe);
      canvas.drawLine(Offset(cx - s * 0.34, cy - s * 0.14), Offset(cx + s * 0.34, cy - s * 0.14), stripe..color = Colors.white.withValues(alpha: 0.5));
      canvas.drawLine(Offset(cx - s * 0.34, cy + s * 0.14), Offset(cx + s * 0.34, cy + s * 0.14), stripe);
    } else {
      canvas.drawLine(Offset(cx, cy - s * 0.34), Offset(cx, cy + s * 0.34), stripe);
      canvas.drawLine(Offset(cx - s * 0.14, cy - s * 0.34), Offset(cx - s * 0.14, cy + s * 0.34), stripe..color = Colors.white.withValues(alpha: 0.5));
      canvas.drawLine(Offset(cx + s * 0.14, cy - s * 0.34), Offset(cx + s * 0.14, cy + s * 0.34), stripe);
    }
  } else if (spec == Match3Engine.specBomb) {
    canvas.drawCircle(
      Offset(cx, cy),
      s * 0.46,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.05
        ..color = const Color(0xFFFF9E4A).withValues(alpha: 0.85),
    );
    // spark
    canvas.drawCircle(Offset(cx + s * 0.28, cy - s * 0.3), s * 0.07, Paint()..color = const Color(0xFFFFE08A));
  }
}
