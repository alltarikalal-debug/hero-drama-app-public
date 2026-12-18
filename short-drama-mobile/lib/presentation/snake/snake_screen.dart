import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../core/zt.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../core/hero_config.dart';
import '../../l10n/app_localizations.dart';
import '../../services/snake/snake_repository.dart';
import '../../theme/typography.dart';
import '../../theme/world_theme.dart';
import 'snake_engine.dart';
import '../games/game_result.dart';
import 'snake_fx.dart';
import 'snake_painter.dart';
import 'snake_sfx.dart';
import '../drama/widgets/coin_balance_header.dart';
import '../../widgets/bubble_keepout.dart';

/// Snake 贪吃蛇, a native Flutter screen (no webview, no external SDK).
/// Playable with the API down: the score always shows locally and the reward
/// card says plainly whether coins were credited.
///
/// v2: analog joystick, floating score text, levels with stone pillars,
/// reward lanterns (power / slow / trap), synthesised sound and particle effects.

/// Above this text scale the game chrome goes compact: one-line title, three
/// stats in one row, one-line ready card. The chrome text honours the user's
/// scale in full - compact mode is what absorbs it, never a cap on the text.
/// A cap at 1.4 meant a user who asked for 200% was quietly given 140%.
const double kSnakeCompactScale = 1.3;
/// Preferred floor on the row count: a lap shorter than this is not a game.
/// It gives way to [kSnakeCellFloor] - a cell under 14 dp is not readable, and
/// a board with fewer, readable cells beats a taller one you cannot see.
const int kSnakeMinRows = 12;
const int kSnakeMaxRows = 23;

/// A cell smaller than this cannot be read, so the row count is cut instead.
const double kSnakeCellFloor = 14;

/// Rows for the 17-column grid in the box the board is actually given.
///
/// The box, not the screen: inside the Games tab the shell's tab bar and the
/// toggle band take height the screen height knows nothing about, so a count
/// read off the screen overflowed the slot and the cells fell under
/// [kSnakeCellFloor] (measured: 8.4 dp on a 320 wide phone, against a 14 dp
/// floor that was asserted where it was tested and nowhere else).
int snakeRowsForSlot(double slotW, double slotH) {
  if (slotW <= 0 || slotH <= 0) return kSnakeMinRows;
  final ideal = (slotH / (slotW / 17)).floor();
  final readable = (slotH / kSnakeCellFloor).floor();
  final low = math.min(kSnakeMinRows, math.max(1, readable));
  return ideal.clamp(low, kSnakeMaxRows);
}

/// The one mapping from a screen-space vector (swipe or joystick lean) to a
/// direction. Pixels, never grid units, so a non-square grid cannot move the
/// 45 degree boundary; a tie goes vertical.
SnakeDir snakeDirFor(Offset v) {
  if (v.dx.abs() > v.dy.abs()) return v.dx > 0 ? SnakeDir.right : SnakeDir.left;
  return v.dy > 0 ? SnakeDir.down : SnakeDir.up;
}

/// Tap target of the close and pause buttons (the drawn face stays 46 dp).
const double kSnakeBtnHit = 56;

class SnakeScreen extends StatefulWidget {
  /// False in tests: the per-frame ticker is off and frames are pumped by hand.
  static bool animate = true;

  const SnakeScreen(
      {super.key, this.isTabActive = true, this.onClose, this.seed});

  /// The grid the board is laid out at, written by the layout itself. Tests read
  /// it because nothing else can predict the slot: the board's height is what
  /// the chrome above and below leaves, not the screen height.
  static (int, int) lastGrid = (kSnakeMaxRows, 17);

  /// Board seed. Null in the app, where every game should differ; a render
  /// passes one so two runs of the same code produce the same picture.
  final int? seed;
  final bool isTabActive;
  final VoidCallback? onClose;

  @override
  State<SnakeScreen> createState() => _SnakeScreenState();
}

enum _Phase { ready, playing, paused, over }

/// Panel colour: the old fixed one in Classic, the character's colour darkened
/// in Worlds.
Color _panel(Color classic, double dark) {
  final a = WorldTheme.accent;
  return a == null ? classic : Color.lerp(a, Colors.black, dark)!;
}

class _SnakeScreenState extends State<SnakeScreen> with SingleTickerProviderStateMixin {
  late SnakeEngine _e;
  final SnakeFx _fx = SnakeFx();
  late final Ticker _ticker;
  _Phase _phase = _Phase.ready;
  Duration _last = Duration.zero;
  double _accMs = 0;
  double _t = 0;
  double _pulse = 0;
  int _best = 0;
  int _playMs = 0;
  double _sinceOverMs = 0;
  SnakeReward? _reward;
  bool _submitting = false;
  int _earnedToday = 0;
  Offset? _panStart;
  SnakeDir? _lastDir;
  // A run does not move until the player has steered once.
  bool _steerGiven = false;
  final math.Random _rnd = math.Random();

  @override
  void initState() {
    super.initState();
    // The grid is variable BY DESIGN: 17 columns, and as many rows as the
    // screen can show with cells as wide as the screen allows (see
    // [snakeRowsFor]). A short phone therefore plays a shorter lap than a tall
    // one. If Snake ever gets a leaderboard or an arena match, the grid must
    // become fixed and the board letterbox instead, or scores are not
    // comparable across devices.
    // A first guess only: the board measures the box it is given on the first
    // build and replaces this engine if the grid differs (see the board's
    // LayoutBuilder). Nothing can know that slot before it is laid out.
    _e = SnakeEngine(seed: widget.seed, rows: kSnakeMaxRows);
    // A ticker that setStates every frame makes pumpAndSettle time out; tests
    // switch it off and drive the clock with pump(Duration).
    _ticker = createTicker(_onTick);
    if (SnakeScreen.animate) _ticker.start();
    SnakeSfx.instance.init();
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
    // A hidden tab must not keep repainting.
    _ticker.muted = !widget.isTabActive;
    if (!widget.isTabActive && _phase == _Phase.playing) setState(() => _phase = _Phase.paused);
  }

  @override
  void dispose() {
    GameResult.snakeOver.value = false;
    _ticker.dispose();
    SnakeSfx.instance.dispose();
    super.dispose();
  }

  Offset _centre(SnakeCell c) => Offset(c.x + 0.5, c.y + 0.5);

  void _onTick(Duration now) {
    final dt = (now - _last).inMicroseconds / 1000.0;
    _last = now;
    final dtc = dt.clamp(0.0, 60.0).toDouble();
    _pulse = (_pulse + dt / 1600) % 1;
    _fx.update(dtc);
    if (_phase == _Phase.over) _sinceOverMs += dtc;
    if (_phase == _Phase.playing && _steerGiven) {
      _accMs += dtc;
      _playMs += dtc.toInt();
      _e.tick(dtc);
      _handleEvents();
      if (_e.isBig && _rnd.nextInt(3) == 0) {
        final h = _centre(_e.body.first);
        _fx.ember(h.dx, h.dy, kSnakePowerColor);
      }
      final step = _e.stepMs;
      while (_accMs >= step && _phase == _Phase.playing) {
        _accMs -= step;
        final ok = _e.step();
        _handleEvents();
        if (!ok) {
          _gameOver();
          break;
        }
      }
      _t = (_accMs / _e.stepMs).clamp(0.0, 1.0);
    }
    if (mounted) setState(() {});
  }

  String _bonusLabel(SnakeBonusKind k) => switch (k) {
        SnakeBonusKind.power => zt('超级龙', 'POWER x2'),
        SnakeBonusKind.slow => zt('慢动作', 'SLOW'),
        SnakeBonusKind.trap => zt('陷阱', 'TRAP!'),
      };

  void _handleEvents() {
    final sfx = SnakeSfx.instance;
    for (final ev in _e.drainEvents()) {
      final p = ev.cell == null ? null : _centre(ev.cell!);
      switch (ev.kind) {
        case SnakeEventKind.eat:
          _fx.burst(p!.dx, p.dy, kSnakeGold, count: 14, speed: 5);
          _fx.popup(p.dx, p.dy, '+${ev.points}', kSnakeGold, size: _e.isBig ? 20 : 16);
          sfx.play(SnakeSound.eat);
          HapticFeedback.selectionClick();
        case SnakeEventKind.bonusSpawn:
          final col = snakeBonusColor(ev.bonus!);
          _fx.ring(p!.dx, p.dy, col);
          _fx.burst(p.dx, p.dy, col, count: 10, speed: 3);
          sfx.play(SnakeSound.bonusSpawn);
        case SnakeEventKind.bonusEat:
          final k = ev.bonus!;
          final col = snakeBonusColor(k);
          _fx.burst(p!.dx, p.dy, col, count: 30, speed: 8);
          _fx.ring(p.dx, p.dy, col);
          _fx.popup(p.dx, p.dy, '+${ev.points}  ${_bonusLabel(k)}', col, size: 18);
          _fx.doFlash(col, k == SnakeBonusKind.trap ? 0.9 : 0.6);
          if (k == SnakeBonusKind.trap) {
            _fx.banner(zt('操作反转!', 'CONTROLS REVERSED!'), col);
            _fx.doShake(0.4);
            sfx.play(SnakeSound.trap);
          } else if (k == SnakeBonusKind.power) {
            _fx.banner(zt('超级龙 10秒', 'POWER 10s'), col);
            sfx.play(SnakeSound.power);
          } else {
            _fx.banner(zt('慢动作', 'SLOW DOWN'), col);
            sfx.play(SnakeSound.slow);
          }
          HapticFeedback.mediumImpact();
        case SnakeEventKind.bonusExpire:
          _fx.popup(p!.dx, p.dy, zt('错过', 'missed'), Colors.white54, size: 12);
        case SnakeEventKind.effectEnd:
          final h = _centre(_e.body.first);
          _fx.popup(h.dx, h.dy, zt('效果结束', 'effect over'), Colors.white70, size: 12);
        case SnakeEventKind.levelUp:
          _fx.banner(_levelLabel(ev.level), kSnakeGold);
          _fx.doFlash(kSnakeGold, 0.5);
          sfx.play(SnakeSound.levelUp);
          HapticFeedback.heavyImpact();
        case SnakeEventKind.crush:
          _fx.burst(p!.dx, p.dy, const Color(0xFF9A8A80), count: 18, speed: 6);
          _fx.popup(p.dx, p.dy, '+${ev.points}', kSnakePowerColor, size: 15);
          _fx.doShake(0.5);
          sfx.play(SnakeSound.crush);
          HapticFeedback.mediumImpact();
        case SnakeEventKind.die:
          final h = _centre(_e.body.first);
          _fx.burst(h.dx, h.dy, snakeMainColor(), count: 32, speed: 9);
          _fx.doShake(1.0);
          _fx.doFlash(const Color(0xFFFF3B30), 0.8);
          sfx.play(SnakeSound.die);
      }
    }
  }

  void _start() {
    _e.reset();
    _fx.clear();
    _lastDir = null;
    _steerGiven = false;
    _accMs = 0;
    _t = 0;
    _playMs = 0;
    _sinceOverMs = 0;
    _reward = null;
    setState(() => _phase = _Phase.playing);
  }

  /// Ends the round: the ledger pays, and the report rides behind it.
  ///
  /// The local ledger is the source of truth for the reward, so the card
  /// resolves from it and Play again is live from the moment the card appears.
  /// The score route is told afterwards, under a bound, and its failure is
  /// silent because the ledger already answered. Before this, a request that
  /// never answered left the player on "Counting your reward..." with a dead
  /// button - on a bad connection, which this app ships into.
  Future<void> _gameOver() async {
    HapticFeedback.heavyImpact();
    _phase = _Phase.over;
    _sinceOverMs = 0;
    _submitting = true;
    final score = _e.score;
    final local =
        await SnakeRepository.instance.payLocally('snake', score, _playMs);
    if (!mounted) return;
    setState(() {
      _reward = SnakeReward(
        credited: local.coins > 0,
        coins: local.coins,
        score: score,
        pointsPerCoin: HeroConfig.gamePointsPerCoin,
        dailyCap: HeroConfig.gameDailyCapCoins,
        earnedToday: local.earned,
        balance: local.balance,
        message: local.message,
      );
      _submitting = false;
      _best = score > _best ? score : _best;
      if (local.coins > 0) _earnedToday = local.earned;
    });
    // Behind the card. No await, no setState on the answer, no rethrow: the
    // ledger is what the player is owed, and a late server number must not
    // rewrite a reward the player has already been shown.
    unawaited(SnakeRepository.instance
        .submit(score, _playMs, payLocallyOnFailure: false)
        .timeout(kGameSubmitBound)
        .then<void>((_) {}, onError: (Object _) {}));
  }

  void _dir(SnakeDir d) {
    // The spawn row has the body behind the head, so left is not a legal first
    // move: wait for a direction the engine can actually take.
    if (!_steerGiven && d == SnakeDir.left && _phase != _Phase.over) return;
    if (_phase == _Phase.ready) _start();
    if (_phase == _Phase.playing && !_steerGiven) _steerGiven = true;
    if (_phase == _Phase.playing && d != _lastDir) {
      SnakeSfx.instance.play(SnakeSound.turn);
    }
    _lastDir = d;
    _e.turn(d);
  }

  void _pan(Offset delta) {
    if (delta.distance < 14) return;
    _dir(snakeDirFor(delta));
  }

  /// "Level 3" / 第3关 as one localised string, never a prefix glued to a
  /// number: English has no counter after the digit and Chinese does, so
  /// concatenation only ever worked in one language.
  String _levelLabel(int n) {
    final l10n = AppLocalizations.of(context) ??
        lookupAppLocalizations(const Locale('en'));
    return l10n.levelNumber(n);
  }

  @override
  Widget build(BuildContext context) {
    final compact =
        MediaQuery.textScalerOf(context).scale(14) / 14 > kSnakeCompactScale;
    // A3: at 1.5x and above on a narrow phone the title row keeps the two buttons and
    // loses the word, because the toggle at the bottom of the same screen already says
    // Snake. Below 1.5x there is room for both and nothing changes.
    final bigText = MediaQuery.textScalerOf(context).scale(14) / 14 >= 1.5;
    final ppc = HeroConfig.gamePointsPerCoin;
    final cap = HeroConfig.gameDailyCapCoins;
    final coinsNow = HeroConfig.snakeCoinsFor(_e.score);
    final accent = snakeMainColor();
    GameResult.set(GameResult.snakeOver, _phase == _Phase.over);
    return Stack(children: [
      Container(
      key: const Key('snake_screen'),
      decoration: BoxDecoration(
        gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_panel(const Color(0xFF2A060B), 0.78), _panel(const Color(0xFF0B0205), 0.94)]),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(13, 2, 13, 4),
          child: LayoutBuilder(builder: (context, box) {
            // G2/A3: no scroll view anywhere on this screen - a pan control inside one
            // silently loses its vertical drags. The board takes what the layout leaves
            // and its grid is counted from that box, never from the screen.
            return Column(children: [
            Row(children: [
              // With no host callback (pushed as a route rather than hosted
              // in the Games tab) the X was a tap that did nothing.
              _roundBtn(Icons.close_rounded,
                  widget.onClose ?? () => Navigator.of(context).maybePop(), -5,
                  label: zt('关闭游戏', 'Close game')),
              Expanded(
                child: _chromeScale(Column(children: [
                  // A3: at 1.5x and above the word leaves and the level stays. The
                  // row is 48 either way because the two buttons set its height, so
                  // the level label costs nothing and is the only thing on this
                  // screen that says which level is running.
                  if (!bigText)
                  Text(zt('贪吃蛇', 'Snake'), style: TextStyle(fontFamily: AppType.bodyFamily, fontFamilyFallback: AppType.fallback, color: kSnakeGold, fontSize: 20, fontWeight: FontWeight.w800)),
                  // When the row runs out of width, the ambient fact goes and
                  // the live one stays (Main, 15:25): the event name is true for
                  // every screen in the app and a player learns it once, while
                  // the level is what changes per run and is the thing you glance
                  // at. So at 1.5x and above this is the level alone, one node,
                  // one line, with no separator left to dangle when it wraps.
                  if (bigText)
                    // The word used to leave here and left the header with a
                    // level number and nothing naming the screen: at 2.0 the
                    // row read X, "Lv 1", help, pause (2.0 golden, 02:47). The
                    // name now moves down to the small label line beside the
                    // level instead of disappearing, so both facts survive at
                    // every scale. A Wrap, not a Row: if the pair runs out of
                    // width the level goes to a second line rather than
                    // painting outside the row.
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 6,
                      children: [
                        Text(zt('贪吃蛇', 'Snake'),
                            maxLines: 1,
                            style: TextStyle(fontFamily: AppType.bodyFamily, fontFamilyFallback: AppType.fallback, color: kSnakeGold, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.2)),
                        Text(zt('第${_e.level}关', 'Lv ${_e.level}'),
                            maxLines: 1,
                            style: TextStyle(fontFamily: AppType.bodyFamily, fontFamilyFallback: AppType.fallback, color: Colors.white54, fontSize: 11, letterSpacing: 1.2)),
                      ],
                    )
                  else
                    // At 1x both facts stay, as two nodes instead of one string
                    // joined with a dot. A separator that only survives while the
                    // text fits will fail the next time a translation is a
                    // character longer, and zh is always the one that finds it.
                    // A Wrap, not a Row: a Row sized to its children overflows
                    // the 134 dp the column gets when the render font is wider
                    // than the app's (measured: 6.2 dp over at 320x1x in the
                    // test harness, which does not load the app font). A Wrap
                    // puts the level on a second line instead of painting
                    // stripes, and it never needs a separator.
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 6,
                      children: [
                        Text(zt('节日', 'FESTIVE'), style: TextStyle(fontFamily: AppType.bodyFamily, fontFamilyFallback: AppType.fallback, color: Colors.white54, fontSize: 11, letterSpacing: 1.2)),
                        Text(zt('第${_e.level}关', 'Lv ${_e.level}'), style: TextStyle(fontFamily: AppType.bodyFamily, fontFamilyFallback: AppType.fallback, color: Colors.white54, fontSize: 11, letterSpacing: 1.2)),
                      ],
                    ),
                ])),
              ),
              // A3b: the rules button lives in this pinned row at every size. It used
              // to sit inside the ready pill, which unmounts on the first steering
              // input, so the rules became unreachable exactly when a player who
              // needed them started playing.
              _helpButton(AppLocalizations.of(context) ??
                  lookupAppLocalizations(const Locale('en'))),
              _roundBtn(_phase == _Phase.paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                  label: _phase == _Phase.paused ? zt('继续', 'Resume') : zt('暂停', 'Pause'), () {
                if (_phase == _Phase.playing) {
                  setState(() => _phase = _Phase.paused);
                } else if (_phase == _Phase.paused) {
                  setState(() => _phase = _Phase.playing);
                }
              }, 5),
            ]),
            // The 56 dp tap targets make the row 8 dp taller; the smaller top
            // padding (-4) and this gap (-4) give it back, so the faces and
            // everything below stay where they were. A3 took two more dp here:
            // at 320x1.0 the 13 x 14 dp floor needs 182 and the gaps were the
            // only slack left (175 available, 7 short). Four more came off it
            // when the grid started counting the box it is drawn in: the height
            // a gap gives back is most of a row of cells.
            const SizedBox(height: 2),
            // Wrap, not Row+Expanded: at 200% the labels broke mid-word
            // ("SCOR / E", "COIN / S"). A word that a user turned the text up
            // to read is not something to shrink or ellipsise, so the labels
            // never wrap and the row does instead - three chips on one line
            // when they fit, stacked when they do not. Uneven widths are the
            // price and they are cheaper than a broken word.
            if (compact)
              _chromeScale(Row(children: [
                Expanded(child: _stat(zt('得分', 'SCORE'), '${_e.score}', Colors.white, compact: true)),
                const SizedBox(width: 6),
                Expanded(child: _stat(zt('最高分', 'BEST'), '$_best', kSnakeGold, compact: true)),
                const SizedBox(width: 6),
                Expanded(child: _stat(zt('金币', 'COINS'), '$coinsNow', Colors.white, coin: true, compact: true)),
              ]))
            else
            Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _stat(zt('得分', 'SCORE'), '${_e.score}', Colors.white),
                  _stat(zt('最高分', 'BEST'), '$_best', kSnakeGold),
                  _stat(zt('金币', 'COINS'), '$coinsNow', Colors.white, coin: true),
                ],
              ),
            ),
            const SizedBox(height: 3),
            Expanded(
              child: LayoutBuilder(builder: (context, slot) {
                // The grid follows the room the board actually has. A count
                // read off the screen ignored the tab bar and the toggle band
                // the hub takes out of this slot, so the board was height-bound
                // at a row count too big for it and the cells fell to 8.4 dp on
                // a 320 wide phone.
                final rows = snakeRowsForSlot(slot.maxWidth, slot.maxHeight);
                if (rows != _e.rows && _phase == _Phase.ready) {
                  // Mid-run the grid holds: a resize would move the body under
                  // the player's thumb. The frame still hugs the grid, so a
                  // rotation leaves a letterbox, not a broken board.
                  _e = SnakeEngine(seed: widget.seed, rows: rows);
                }
                SnakeScreen.lastGrid = (_e.rows, _e.cols);
                return Align(
                // Centred in the room between the hint bar and the joystick.
                alignment: Alignment.center,
                // The board takes the room it has instead of a fixed
                // 520 x 680 cap. On a phone the screen width binds, so the
                // board is the size it always was; on a wide screen the room
                // binds and the cells grow with it. Every sprite in
                // SnakePainter is a fraction of the cell (register 27), so
                // the dragon scales by construction instead of being drawn at
                // phone size on a 1000 px board - and the old cap is what
                // left 360 px of dead screen under the field at 800x1366.
                // The frame hugs the grid: the grid is a fixed 17 x N and
                // draws square cells, so a frame of any other shape is dead
                // border on two sides.
                child: AspectRatio(
                  aspectRatio: _e.cols / _e.rows,
                  child: Stack(fit: StackFit.expand, children: [
                  Positioned.fill(child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: kSnakeGoldDeep, width: 1.6),
                  boxShadow: [BoxShadow(color: accent.withValues(alpha: 0.35), blurRadius: 24)],
                  color: _panel(const Color(0xFF1A0508), 0.9),
                ),
                clipBehavior: Clip.antiAlias,
                child: LayoutBuilder(builder: (context, box) {
                  // D52: the board is a control a screen reader has to be
                  // able to name. It has no text of its own, so the label is
                  // the only thing that says what a swipe does here.
                  return Semantics(
                    label: zt('游戏棋盘，滑动操控', 'Game board, swipe to steer'),
                    child: GestureDetector(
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
                      if (_phase == _Phase.paused) setState(() => _phase = _Phase.playing);
                    },
                    // The board is content: a reward bubble used to sit on its
                    // top edge and on the "Swipe to start" line.
                    child: BubbleKeepOutZone(
                        child: Stack(children: [
                      Positioned.fill(child: CustomPaint(painter: SnakePainter(engine: _e, t: _t, pulse: _pulse, fx: _fx))),
                      if (_e.effect != null) Positioned(right: 8, top: 8, child: _effectChip()),
                      if (_phase == _Phase.paused) _overlay(zt('已暂停', 'Paused'), zt('点击继续', 'Tap to resume')),
                    ])),
                  ));
                }),
                  )),
                  // A3: the hint is an overlay on the board, not a layout element. It costs
                  // zero height and it is transient anyway: it leaves after the first input.
                  if (_phase == _Phase.ready)
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 6,
                      child: _readyBar(),
                    ),
                  ]),
                ),
                );
              }),
            ),
            const SizedBox(height: 2),
            // While the result card is up the controls are inert and dimmed, so
            // nothing behind it looks tappable.
            IgnorePointer(
              ignoring: _phase == _Phase.over,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 200),
                opacity: _phase == _Phase.over ? 0.3 : 1,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
              SizedBox(
                // The pad is 112 square, so 118 was 6 dp of empty box the
                // board can use.
                height: 112,
                child: Row(children: [
                  Expanded(
                    child: Text('${zt('今日', 'Today')} $_earnedToday / $cap', style: const TextStyle(fontFamily: AppType.bodyFamily, fontFamilyFallback: AppType.fallback, color: Colors.white60, fontSize: 12)),
                  ),
                  _Joystick(key: const Key('snake_joystick'), accent: accent, reversed: _e.reversed, onDir: _dir),
                  const Expanded(child: SizedBox()),
                ]),
              ),
            ]),
              ),
            ),
          ]);}),
        ),
      ),
      ),
      // 153: the result card covers the whole screen, not the board. Inside
      // the board's Positioned.fill it was clipped to the grid, and at
      // 320x568 the grid left the column 221.6 dp where it needs 250, so the
      // play-again button was cut through.
      if (_phase == _Phase.over) _rewardCard(ppc, cap),
    ]);
  }

  Widget _effectChip() {
    final k = _e.effect!;
    final col = snakeBonusColor(k);
    final icon = switch (k) {
      SnakeBonusKind.power => Icons.bolt_rounded,
      SnakeBonusKind.slow => Icons.ac_unit_rounded,
      SnakeBonusKind.trap => Icons.swap_horiz_rounded,
    };
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 4, 10, 4),
      decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.55), borderRadius: BorderRadius.circular(12), border: Border.all(color: col)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: col, size: 16),
        const SizedBox(width: 4),
        Text(_bonusLabel(k), style: TextStyle(fontFamily: AppType.bodyFamily, fontFamilyFallback: AppType.fallback, color: col, fontSize: 12, fontWeight: FontWeight.w900)),
        const SizedBox(width: 8),
        SizedBox(
          width: 44,
          height: 5,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(value: _e.effectLeft, backgroundColor: Colors.white24, valueColor: AlwaysStoppedAnimation(col)),
          ),
        ),
      ]),
    );
  }

  Widget _legendRow(Color c, String text) => Padding(
        padding: const EdgeInsets.only(top: 3),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 9, height: 9, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          // Flexible, not a bare Text: the longest line ("Gold lantern: 10s
          // power-up, double points, smash pillars") overflowed a 540 px
          // screen before it was a Flexible.
          Flexible(
              child: Text(text,
                  style: const TextStyle(fontFamily: AppType.bodyFamily, fontFamilyFallback: AppType.fallback, color: Colors.white70, fontSize: 11.5))),
        ]),
      );

  /// The ready state. The start panel used to be a tall opaque block in the
  /// lower third of the board, so the field the player is about to play on was
  /// hidden behind it. This is a compact strip pinned to the bottom edge over a
  /// light scrim: the top of the board, the outer ring and the snake itself stay
  /// visible, and the legend still reads.
  /// The ready state: one line above the board and a help button beside it.
  ///
  /// The start panel used to sit over the playfield, first as a tall opaque
  /// block and then as a card across the middle of the grid. Both hid the thing
  /// the player is meant to look at, and at 200% the card clipped its own
  /// contents off the bottom of the screen (register items 26 and 29). The
  /// board is now unobstructed from the first frame; the instruction is one
  /// line, and the legend lives behind the help button where a player who wants
  /// it can find it and everyone else is not reading it over the board.
  /// The one place the chrome's scale is decided: the user's, unclamped. The
  /// cap that used to live here is gone because a user who asks for 200% must
  /// get 200%.
  Widget _chromeScale(Widget child) => child;

  Widget _readyBar() {
    return Container(
        key: const Key('snake_ready_pill'),
        // A3c: one string at both scales ("Swipe or use the joystick to start"
        // is gone: the pad is the only control, so naming it is a second
        // instruction for the same act). The pill now spans the board's full
        // width - it used to shrink-wrap inside a Center and then wrap the text
        // - and its horizontal padding is 4 instead of 10, because the string
        // needs about 180 of the board's 184 dp at 200%.
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0x990B0205),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(children: [
          Expanded(
            child: _chromeScale(Text(
              zt('滑动开始', 'Swipe to start'),
              // A3 moved this pill onto the board, where it has the board's width
              // and not the screen's. Two lines rather than an ellipsis: the
              // instruction is the whole point of the pill, and the pill is an
              // overlay now, so growing downwards costs no layout.
              maxLines: 2,
              softWrap: true,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(fontFamily: AppType.bodyFamily, fontFamilyFallback: AppType.fallback, 
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w700),
            )),
          ),
        ]),
    );
  }

  /// The rules, behind a button. Nothing here is needed to make the first move,
  /// which is why it is not on the board.
  void _openRules(AppLocalizations l10n) => showDialog<void>(
            context: context,
            builder: (context) => AlertDialog(
              backgroundColor: const Color(0xF20B0205),
              title: Text(zt('玩法', 'How to play'),
                  style: const TextStyle(fontFamily: AppType.bodyFamily, fontFamilyFallback: AppType.fallback, color: Colors.white, fontSize: 16)),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _legendRow(kSnakePowerColor,
                      zt('金灯笼：超级龙 10 秒，双倍分数，撞碎石柱', 'Gold lantern: 10s power-up, double points, smash pillars')),
                  _legendRow(kSnakeSlowColor, zt('冰灯笼: 减速', 'Ice: slows the dragon')),
                  _legendRow(kSnakeTrapColor,
                      zt('紫灯笼: 陷阱, 更快且方向反转', 'Purple: trap, faster and reversed')),
                  const SizedBox(height: 6),
                  Text(
                      l10n.snakeCoinRateLine(HeroConfig.gamePointsPerCoin,
                          HeroConfig.gameDailyCapCoins),
                      style:
                          const TextStyle(fontFamily: AppType.bodyFamily, fontFamilyFallback: AppType.fallback, color: Colors.white60, fontSize: 11.5)),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(zt('知道了', 'Got it')),
                ),
              ],
            ),
          );

  Widget _helpButton(AppLocalizations l10n) => Semantics(
container: true,
        // The IconButton is its own semantics boundary, so a label above it landed on a
        // node with no tap action while the tappable node had none: a split node, not a
        // missing label. The boundary is explicit, the subtree is excluded, and the words
        // are the label rather than the tooltip.
        excludeSemantics: true,
        label: zt('玩法', 'How to play'),
        onTap: () => _openRules(l10n),
        button: true,
        child: SizedBox(
        // D52: 44 was under the 48 dp minimum; the icon stays 20.
        width: 48,
        height: 48,
        child: IconButton(
          padding: EdgeInsets.zero,
          iconSize: 20,
          icon: const Icon(Icons.help_outline, color: Colors.white70),
          onPressed: () => _openRules(l10n),
        ),
        ),
      );

  Widget _overlay(String en, String zh, {bool legend = false}) => Positioned.fill(
        child: Container(
          // Dim the board only lightly and keep the text in the lower third:
          // the snake starts in the middle and must stay visible.
          color: Colors.black.withValues(alpha: 0.25),
          // The board can be short (a phone under 720 px once the mode toggle
          // band is reserved), so the ready/paused text scrolls instead of
          // overflowing its band.
          // Scrolls when the band is too short, and still sits in the lower
          // third when it fits: a bare SingleChildScrollView fills the band and
          // would pin the text to the top of the board.
          child: LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight),
                child: Align(
                  alignment: const Alignment(0, 0.72),
                  child: Container(
                    // A dimmed backing: the text used to sit straight on the
                    // dragon and lantern art (screen pass, 20:10).
                    decoration: BoxDecoration(
                      // Opaque: the dragon art must not read through the text.
                      color: const Color(0xF20B0205),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(en, textAlign: TextAlign.center, style: const TextStyle(fontFamily: AppType.bodyFamily, fontFamilyFallback: AppType.fallback, color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
            if (zh.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(zh, style: const TextStyle(fontFamily: AppType.bodyFamily, fontFamilyFallback: AppType.fallback, color: kSnakeGold, fontSize: 14)),
            ],
            if (legend) ...[
              const SizedBox(height: 8),
              _legendRow(kSnakePowerColor, zt('金灯笼：超级龙 10 秒，双倍分数，撞碎石柱', 'Gold lantern: 10s power-up, double points, smash pillars')),
              _legendRow(kSnakeSlowColor, zt('冰灯笼: 减速', 'Ice: slows the dragon')),
              _legendRow(kSnakeTrapColor, zt('紫灯笼: 陷阱, 更快且方向反转', 'Purple: trap, faster and reversed')),
            ],
            const SizedBox(height: 10),
            Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).snakeCoinRateLine(HeroConfig.gamePointsPerCoin, HeroConfig.gameDailyCapCoins),
                style: const TextStyle(fontFamily: AppType.bodyFamily, fontFamilyFallback: AppType.fallback, color: Colors.white60, fontSize: 12)),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

  Widget _rewardCard(int ppc, int cap) => _rewardBody(ppc, cap);

  Widget _rewardBody(int ppc, int cap) {
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    final r = _reward;
    final score = _e.score;
    String maths;
    String note;
    if (_submitting || r == null) {
      maths = l10n.gameCountingReward;
      note = '';
    } else if (!r.credited) {
      maths = l10n.gameRewardNotCredited(score, ppc, HeroConfig.snakeCoinsFor(score));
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
    // Let the crash effects play for a moment, then fade the card in.
    final op = ((_sinceOverMs - 450) / 300).clamp(0.0, 1.0);
    return Positioned.fill(
      // G3: same as the match-3 card. The card is opaque and the controls
      // behind it are inert, so they leave the semantics tree too.
      child: BlockSemantics(
        child: Container(
        key: const Key('snake_over_card'),
        // Solid from the first frame; only the text and button fade in, so the
        // dead dragon cannot read through the card.
        color: const Color(0xFF0B0205),
        child: Opacity(
          opacity: op,
          child: SafeArea(
            // 153: the button is pinned below the scrollable text instead of
            // living inside it. On a 320x568 board the column needed 250 dp in
            // a 221.6 dp band, so the scroll view cut the only action on the
            // card in half. The text may scroll; the action may not be cut.
            child: Column(children: [
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(zt('游戏结束', 'Game over'), style: TextStyle(fontFamily: AppType.bodyFamily, fontFamilyFallback: AppType.fallback, color: kSnakeGold, fontSize: 22, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 10),
                      Text(l10n.snakeScoreLine(score), style: const TextStyle(fontFamily: AppType.bodyFamily, fontFamilyFallback: AppType.fallback, color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900)),
                      const SizedBox(height: 4),
                      Text(_levelLabel(_e.level), style: const TextStyle(fontFamily: AppType.bodyFamily, fontFamilyFallback: AppType.fallback, color: Colors.white70, fontSize: 13)),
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
                    key: const Key('snake_play_again'),
                    style: FilledButton.styleFrom(
                      backgroundColor: kSnakeGold,
                      foregroundColor: Colors.black,
                      // Keep the button visible while the score is being saved:
                      // the default disabled colour is a dark ghost on the dark
                      // card.
                      disabledBackgroundColor: kSnakeGold.withValues(alpha: 0.45),
                      disabledForegroundColor: Colors.black87,
                    ),
                    onPressed: _submitting ? null : _start,
                    child: Text(zt('再来一局', 'Play again')),
                  ),
                ),
              ),
            ]),
          ),
        ),
        ),
      ),
    );
  }

  /// D52: the close and pause faces carry no text, so each one takes a label
  /// the screen reader can say. The drawn face stays 46 dp inside the 56 dp
  /// hit box; only the semantics changed.
  Widget _roundBtn(IconData i, VoidCallback f, double dx, {String? label}) =>
      Transform.translate(
        offset: Offset(dx, 0),
        child: Semantics(
        button: true,
        label: label,
        child: SizedBox(
        key: ValueKey('snake_btn_${i.codePoint}'),
        width: kSnakeBtnHit,
        height: kSnakeBtnHit,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: f,
            borderRadius: BorderRadius.circular(15),
            child: Center(
              child: Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: _panel(const Color(0xFF2A0C10), 0.85),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0x33FFFFFF)),
                ),
                child: Icon(i, color: Colors.white),
              ),
            ),
          ),
        ),
        ),
        ),
      );

  Widget _stat(String l, String v, Color vc,
          {bool coin = false, bool compact = false}) =>
      Container(
        padding: compact
            ? const EdgeInsets.fromLTRB(8, 4, 8, 4)
            : const EdgeInsets.fromLTRB(12, 8, 12, 8),
        decoration: BoxDecoration(
          color: _panel(const Color(0xFF21090D), 0.88),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0x33FFFFFF)),
        ),
        // Both lines scale down instead of wrapping: at 200% the label broke
        // mid-word ("SCOR / E", "COIN / S") and a stat chip cannot say SCOR.
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l,
              maxLines: 1,
              softWrap: false,
              style: TextStyle(fontFamily: AppType.bodyFamily, fontFamilyFallback: AppType.fallback, 
                  color: coin ? kSnakeGold : Colors.white60,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700)),
          SizedBox(height: compact ? 0 : 2),
          Row(mainAxisSize: MainAxisSize.min, children: [
            if (coin) ...[const CoinGlyph(size: 20), const SizedBox(width: 4)],
            Text(v, maxLines: 1, softWrap: false, style: TextStyle(fontFamily: AppType.bodyFamily, fontFamilyFallback: AppType.fallback, color: vc, fontSize: compact ? 20 : 26, fontWeight: FontWeight.w900)),
          ]),
        ]),
      );
}
/// Analog "ball" joystick. The knob follows the thumb and snaps back on
/// release; the snake turns to whichever axis the knob leans on most once it is
/// pushed past a small dead zone. When controls are reversed (trap lantern)
/// the base turns purple and its arrows swap, so the player sees it.
class _Joystick extends StatefulWidget {
  const _Joystick({super.key, required this.accent, required this.reversed, required this.onDir});
  final Color accent;
  final bool reversed;
  final void Function(SnakeDir) onDir;

  @override
  State<_Joystick> createState() => _JoystickState();
}

class _JoystickState extends State<_Joystick> {
  static const double _size = 112;
  static const double _travel = 36;
  Offset _k = Offset.zero; // knob offset in px, clamped to _travel

  void _update(Offset local) {
    final v = local - const Offset(_size / 2, _size / 2);
    final len = v.distance;
    final c = len > _travel ? v / len * _travel : v;
    setState(() => _k = c);
    if (len > _travel * 0.4) {
      widget.onDir(snakeDirFor(v));
    }
  }

  void _release() => setState(() => _k = Offset.zero);

  @override
  Widget build(BuildContext context) {
    // D52: same reason as the board - a drag surface with nothing to read.
    return Semantics(
      label: zt('方向键，拖动操控', 'Direction pad, drag to steer'),
      child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onPanDown: (d) => _update(d.localPosition),
      onPanUpdate: (d) => _update(d.localPosition),
      onPanEnd: (_) => _release(),
      onPanCancel: _release,
      child: SizedBox(
        width: _size,
        height: _size,
        child: CustomPaint(painter: _JoystickPainter(_k, widget.reversed ? kSnakeTrapColor : widget.accent, widget.reversed)),
      ),
    ));
  }
}

class _JoystickPainter extends CustomPainter {
  _JoystickPainter(this.k, this.color, this.reversed);
  final Offset k;
  final Color color;
  final bool reversed;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 2;
    canvas.drawCircle(c, r, Paint()..color = Colors.black.withValues(alpha: 0.45));
    canvas.drawCircle(
        c,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = color.withValues(alpha: 0.7));
    canvas.drawCircle(c, r * 0.62, Paint()..style = PaintingStyle.stroke..strokeWidth = 1..color = Colors.white12);
    // arrows (swapped while reversed)
    final ap = Paint()
      ..color = Colors.white.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (var i = 0; i < 4; i++) {
      final a = i * math.pi / 2 + (reversed ? math.pi : 0);
      final dir = Offset(math.cos(a), math.sin(a));
      final tip = c + dir * (r * 0.86);
      final perp = Offset(-dir.dy, dir.dx);
      final p = Path()
        ..moveTo((tip - dir * 8 + perp * 6).dx, (tip - dir * 8 + perp * 6).dy)
        ..lineTo(tip.dx, tip.dy)
        ..lineTo((tip - dir * 8 - perp * 6).dx, (tip - dir * 8 - perp * 6).dy);
      canvas.drawPath(p, ap);
    }
    // knob
    final ko = c + k;
    canvas.drawCircle(ko.translate(0, 3), 22, Paint()..color = Colors.black.withValues(alpha: 0.5));
    canvas.drawCircle(
        ko,
        22,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.35, -0.4),
            colors: [Color.lerp(color, Colors.white, 0.55)!, color, Color.lerp(color, Colors.black, 0.45)!],
            stops: const [0, 0.55, 1],
          ).createShader(Rect.fromCircle(center: ko, radius: 22)));
    canvas.drawCircle(ko, 22, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.5..color = kSnakeGold);
  }

  @override
  bool shouldRepaint(covariant _JoystickPainter old) => old.k != k || old.color != color || old.reversed != reversed;
}
