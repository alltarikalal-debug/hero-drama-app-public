import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../l10n/app_localizations.dart';
import '../../services/arena/arena_sound.dart';
import '../../services/haptics_service.dart';
import '../../services/character/pack_characters.dart';
import '../character/widgets/pack_character.dart';
import 'arena_fx.dart';

/// Lets the match screen tell the stage what happened (a cheer, the end of
/// the round) without owning any of the effects.
class ArenaDuelController {
  _ArenaDuelStageState? _s;

  /// A cheer for my fighter: confetti, a chime and a strike on the opponent.
  void cheer({int gain = 3}) => _s?._cheer(gain);

  /// The round is over. [won] is true when my fighter won, [draw] on a tie.
  /// [sound] false keeps the round-end, win and lose cues and the haptic quiet,
  /// for a round that ends while the episode player is open.
  void finish({required bool won, required bool draw, bool sound = true}) =>
      _s?._finish(won, draw, sound: sound);
}

/// The duel stage of the match screen: the two fighters with per-element
/// effects (fire, ice, lightning, poison, moon), attacks, hits, cheers,
/// win and lose, particles, shake and sound. Everything is drawn in code.
///
/// The fighters trade blows on their own while the round runs: the one with
/// more power attacks more often, and the glow under each fighter follows its
/// power bar.
class ArenaDuelStage extends StatefulWidget {
  const ArenaDuelStage({
    super.key,
    required this.controller,
    required this.me,
    required this.opp,
    required this.myPower,
    required this.opponentPower,
    required this.powerScale,
    this.height = 270,
    this.round = 1,
  });

  /// Tests that pump the match screen with `pumpAndSettle` can switch the
  /// ticker off (a running Ticker never settles).
  static bool animate = true;

  final ArenaDuelController controller;
  final PackCharacter me;
  final PackCharacter opp;
  final int myPower;
  final int opponentPower;
  /// What one round can yield at the multiplier in force. Each fighter's
  /// glow is its power as a share of this, and the fx recovers the integer
  /// gain with the same number, so the two cannot drift apart.
  final int powerScale;

  /// Round number shown in the intro banner.
  final int round;
  final double height;

  @override
  State<ArenaDuelStage> createState() => _ArenaDuelStageState();
}

class _ArenaDuelStageState extends State<ArenaDuelStage>
    with SingleTickerProviderStateMixin {
  late final ArenaFx _fx = ArenaFx();
  Ticker? _ticker;
  Duration _last = Duration.zero;
  final math.Random _r = math.Random();
  double _nextAttack = 1.2;
  int _count = 0;
  bool _over = false;

  PackMoment _meMoment = PackMoment.guide;
  PackMoment _oppMoment = PackMoment.idle;
  Timer? _meTimer;
  Timer? _oppTimer;
  Timer? _endTimer;
  Timer? _roundTimer;
  Timer? _cheerTimer;

  /// Last buzz, for the impact throttle in [_buzz].
  int _lastHapticMs = 0;

  @override
  void initState() {
    super.initState();
    widget.controller._s = this;
    _syncFx();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ArenaSound.instance.versus();
      // 1500, not 900: the gong has to land on FIGHT, not between the 2 and
      // the 1.
      _roundTimer = Timer(const Duration(milliseconds: 1500), () {
        if (mounted) ArenaSound.instance.roundStart();
      });
    });
    _fx.onLaunch = (fromMe, el) {
      ArenaSound.instance.attack(fromMe ? widget.me.id : widget.opp.id);
      _mood(fromMe, PackMoment.angry, 700);
    };
    _fx.onImpact = (towardMe, el, big) {
      ArenaSound.instance.hit(towardMe ? widget.me.id : widget.opp.id);
      if (big) {
        ArenaSound.instance.ultimate(towardMe ? widget.opp.id : widget.me.id);
      }
      _mood(towardMe, PackMoment.surprised, 650);
      // The element that landed sets the weight: lightning and fire thump,
      // the rest punch, and an ordinary blow only ticks.
      if (big) {
        _buzz(el == ArenaElement.lightning || el == ArenaElement.fire
            ? HapticsService.instance.heavy
            : HapticsService.instance.medium);
      } else {
        _buzz(HapticsService.instance.light);
      }
    };
    // The reward for watching is a moment: the fighter celebrates it.
    _fx.onPowerUp = (_) {
      _mood(true, PackMoment.celebrate, 1200);
      HapticsService.instance.success();
    };
    if (ArenaDuelStage.animate) {
      _ticker = createTicker(_onTick)..start();
    }
  }

  @override
  void didUpdateWidget(covariant ArenaDuelStage old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) widget.controller._s = this;
    _syncFx();
  }

  void _syncFx() {
    _fx.round = widget.round;
    _fx.meEl = arenaElementOf(widget.me.id);
    _fx.oppEl = arenaElementOf(widget.opp.id);
    final c = widget.powerScale <= 0 ? 1 : widget.powerScale;
    // The scale lands before the fraction: the power-up moment multiplies the
    // rise by it to report the power earned.
    _fx.powerScale = c;
    _fx.powerMe = (widget.myPower / c).clamp(0.0, 1.0);
    _fx.powerOpp = (widget.opponentPower / c).clamp(0.0, 1.0);
  }

  /// Haptics go through [HapticsService], so the remote-config kill switch and
  /// the user's own haptics setting both apply. Throttled: the fighters trade
  /// blows every 1.7 to 2.7 s, and an unthrottled buzz on every one of them is
  /// felt as a single long vibration on a low-end phone.
  void _buzz(void Function() feedback) {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastHapticMs < 150) return;
    _lastHapticMs = now;
    feedback();
  }

  void _mood(bool me, PackMoment m, int ms) {
    if (_over || !mounted) return;
    if (me) {
      _meTimer?.cancel();
      setState(() => _meMoment = m);
      _meTimer = Timer(Duration(milliseconds: ms), () {
        if (mounted && !_over) setState(() => _meMoment = PackMoment.guide);
      });
    } else {
      _oppTimer?.cancel();
      setState(() => _oppMoment = m);
      _oppTimer = Timer(Duration(milliseconds: ms), () {
        if (mounted && !_over) setState(() => _oppMoment = PackMoment.idle);
      });
    }
  }

  /// Seconds of frozen animation left at the current impact.
  double _hitstop = 0;

  void _onTick(Duration d) {
    var dt = (d - _last).inMicroseconds / 1e6;
    _last = d;
    if (dt < 0) dt = 0;
    if (dt > 0.05) dt = 0.05;
    // Hitstop: a few frames of nothing at the moment of impact is what makes a
    // hit read as a hit rather than as a continuous animation.
    if (_hitstop > 0) {
      _hitstop -= dt;
      dt = 0;
    }
    _fx.tick(dt);
    if (_over) return;
    // The round intro owns the first 1.5 s: no blow lands during the countdown.
    if (_fx.introBusy) return;
    _nextAttack -= dt;
    if (_nextAttack <= 0) {
      _count++;
      // The stronger fighter attacks more often, never less than a quarter.
      final edge = _fx.powerMe - _fx.powerOpp;
      final pMe = (0.5 + edge * 0.4).clamp(0.25, 0.75);
      final fromMe = _r.nextDouble() < pMe;
      _fx.attack(fromMe: fromMe, big: _count % 4 == 0);
      _hitstop = 0.07;
      _nextAttack = 1.7 + _r.nextDouble() * 1.0;
    }
  }

  void _cheer(int gain) {
    if (_over) return;
    ArenaSound.instance.cheer();
    ArenaSound.instance.power();
    ArenaSound.instance.cast(widget.me.id);
    _fx.cheer(gain: gain);
    _mood(true, PackMoment.joyful, 900);
    _cheerTimer?.cancel();
    _cheerTimer = Timer(const Duration(milliseconds: 250), () {
      if (mounted && !_over) _fx.attack(fromMe: true, big: true);
    });
  }

  void _finish(bool won, bool draw, {bool sound = true}) {
    if (_over) return;
    _over = true;
    _meTimer?.cancel();
    _oppTimer?.cancel();
    _fx.finale(won: won, draw: draw);
    if (sound) {
      ArenaSound.instance.roundEnd();
      _endTimer = Timer(const Duration(milliseconds: 500), () {
        if (draw) {
          ArenaSound.instance.draw();
        } else if (won) {
          ArenaSound.instance.win();
        } else {
          ArenaSound.instance.lose();
        }
      });
      // The round's one deliberate thump, so it is not throttled: a hit that
      // landed 100 ms earlier must not swallow it.
      if (won && !draw) HapticsService.instance.heavy();
    }
    setState(() {
      if (draw) {
        _meMoment = PackMoment.guide;
        _oppMoment = PackMoment.idle;
      } else {
        _meMoment = won ? PackMoment.celebrate : PackMoment.sad;
        _oppMoment = won ? PackMoment.sad : PackMoment.celebrate;
      }
    });
  }

  @override
  void dispose() {
    if (widget.controller._s == this) widget.controller._s = null;
    _ticker?.dispose();
    _meTimer?.cancel();
    _oppTimer?.cancel();
    _endTimer?.cancel();
    _roundTimer?.cancel();
    _cheerTimer?.cancel();
    _fx.dispose();
    super.dispose();
  }

  Widget _fighter(PackCharacter c, PackMoment m, bool me) {
    return Expanded(
      child: Stack(alignment: Alignment.bottomCenter, children: [
        // A contact shadow under the feet, so the fighter stands on the ring
        // instead of floating over it.
        Positioned(
          bottom: 4,
          child: Container(
            width: 86,
            height: 20,
            decoration: const BoxDecoration(
              borderRadius: BorderRadius.all(Radius.elliptical(43, 10)),
              gradient: RadialGradient(colors: [
                Color(0x8C000000),
                Color(0x00000000),
              ]),
            ),
          ),
        ),
        AnimatedBuilder(
        animation: _fx,
        builder: (_, child) {
          final lunge = me ? _fx.lungeMe : _fx.lungeOpp;
          final recoil = me ? _fx.recoilMe : _fx.recoilOpp;
          final dir = me ? 1.0 : -1.0;
          final dx = dir * (math.sin(lunge * math.pi) * 30) - dir * recoil * 12;
          final dy = -math.sin(lunge * math.pi) * 8;
          return Transform.translate(offset: Offset(dx, dy), child: child);
        },
        child: Transform(
          alignment: Alignment.center,
          // Both fighters play the same forward-facing clip. Mirroring the one
          // on the right is what makes the duel square up instead of showing
          // two characters staring past each other.
          transform: Matrix4.identity()..scale(me ? 1.0 : -1.0, 1.0),
          child: PackCharacterView(
            key: ValueKey('match-${me ? 'me' : 'opp'}-${c.id}'),
            characterId: c.id,
            moment: m,
            // Both fighters play their idle art. Without this the second view
            // fell back to the still portrait, a wide head-and-shoulders crop
            // drawn in a tall box: a cropped face with a hard fringe.
            parallelAnimation: true,
            height: widget.height - 30),
        ),
      ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    _fx.reduced = MediaQuery.of(context).disableAnimations;
    // The fx layer has no tree to ask, so the words it paints are said here,
    // where the tree is. Assigned every build: a language change rebuilds this
    // widget and the banners follow it without the fx layer knowing.
    final l10n =
        AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'));
    _fx.roundLabel = l10n.arenaFxRoundBanner(widget.round);
    _fx.fightLabel = l10n.arenaFxFight;
    _fx.powerLabel = (gain) => l10n.arenaFxPowerGain(gain);
    return SizedBox(
      height: widget.height,
      child: LayoutBuilder(builder: (context, cs) {
        _fx.size = Size(cs.maxWidth, cs.maxHeight);
        return AnimatedBuilder(
          animation: _fx,
          builder: (_, child) =>
              Transform.translate(offset: _fx.shakeOffset, child: child),
          child: Stack(children: [
            Positioned.fill(
                child: IgnorePointer(
                    child: CustomPaint(
                        painter: ArenaFxPainter(_fx, under: true)))),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              _fighter(widget.me, _meMoment, true),
              _fighter(widget.opp, _oppMoment, false),
            ]),
            Positioned.fill(
                child: IgnorePointer(
                    child: CustomPaint(
                        painter: ArenaFxPainter(_fx, under: false)))),
          ]),
        );
      }),
    );
  }
}
