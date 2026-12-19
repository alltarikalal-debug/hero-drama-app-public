import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../services/arena/arena_sound.dart';
import '../../theme/app_theme.dart';

/// The five elements of the Arena fighters. Each pack character owns one.
enum ArenaElement { fire, ice, lightning, poison, moon }

ArenaElement arenaElementOf(String? characterId) {
  switch (characterId) {
    // Pack ids and their legacy pinyin ids must agree with ArenaSynth, or the
    // visuals and the sound of the same fighter disagree.
    case 'blaze':
    case 'huoling':
      return ArenaElement.fire;
    case 'frost':
    case 'xuelian':
      return ArenaElement.ice;
    case 'thunder':
    case 'jinlei':
      return ArenaElement.lightning;
    case 'viper':
    case 'fengyu':
      return ArenaElement.poison;
    default:
      return ArenaElement.moon;
  }
}

/// Colours of one element. Effects keep their element colour in every mode:
/// fire is orange, ice is blue, whatever the app accent is.
class ArenaPalette {
  const ArenaPalette(this.core, this.glow, this.dark);
  final Color core;
  final Color glow;
  final Color dark;
}

ArenaPalette arenaPaletteOf(ArenaElement e) {
  switch (e) {
    case ArenaElement.fire:
      return const ArenaPalette(
          Color(0xFFFFE0A0), Color(0xFFFF6A1F), Color(0xFFB02508));
    case ArenaElement.ice:
      return const ArenaPalette(
          Color(0xFFF0FCFF), Color(0xFF6FD3FF), Color(0xFF2B6FC4));
    case ArenaElement.lightning:
      return const ArenaPalette(
          Color(0xFFFFFFFF), Color(0xFFFFE14D), Color(0xFF7FA6FF));
    case ArenaElement.poison:
      return const ArenaPalette(
          Color(0xFFE3FF8F), Color(0xFF7ED321), Color(0xFF2F6B12));
    case ArenaElement.moon:
      return const ArenaPalette(
          Color(0xFFFFFFFF), Color(0xFFC9A7FF), Color(0xFF6A46B0));
  }
}

class _P {
  _P(this.x, this.y, this.vx, this.vy, this.life, this.size, this.c, this.kind,
      this.grav, this.drag, this.rot, this.vr, this.add)
      : max = life;
  double x, y, vx, vy, life, size, grav, drag, rot, vr;
  final double max;
  final Color c;
  final int kind; // 0 glow dot, 1 spark, 2 shard, 3 ember, 4 bubble, 5 star, 6 smoke
  final bool add;
}

class _Proj {
  _Proj(this.from, this.to, this.dur, this.el, this.big, this.fromMe);
  final Offset from;
  final Offset to;
  final double dur;
  final ArenaElement el;
  final bool big;
  final bool fromMe;
  double t = 0;
  double spin = 0;

  Offset get pos {
    final e = el == ArenaElement.lightning ? t : t * t * (3 - 2 * t);
    var o = Offset.lerp(from, to, e)!;
    if (el == ArenaElement.poison) {
      o = o.translate(0, -math.sin(math.pi * t) * 70);
    } else if (el == ArenaElement.moon) {
      o = o.translate(0, math.sin(math.pi * t * 2) * 18);
    }
    return o;
  }
}

class _Bolt {
  _Bolt(this.a, this.b, this.w, this.life) : maxLife = life;
  final Offset a;
  final Offset b;
  final double w;
  double life;
  final double maxLife;
  double flick = 0;
  List<Offset> pts = const [];
}

class _Ring {
  _Ring(this.at, this.c, this.maxR, this.dur, this.width,
      {this.spokes = 0, this.crescent = false});
  final Offset at;
  final Color c;
  final double maxR;
  final double dur;
  final double width;
  final int spokes;
  final bool crescent;
  double t = 0;
}

class _Pop {
  _Pop(this.at, this.text, this.c, this.dur);
  final Offset at;
  final String text;
  final Color c;
  final double dur;
  double t = 0;
}

class _Later {
  _Later(this.t, this.fn);
  double t;
  final VoidCallback fn;
}

/// The particle and effect engine of the duel stage. Pure code: no assets.
/// One Ticker on the screen calls [tick]; [ArenaFxPainter] draws it.
class ArenaFx extends ChangeNotifier {
  ArenaFx({this.reduced = false});

  /// Fewer particles when the system asks for reduced motion.
  bool reduced;

  /// Which round the intro banner announces.
  int round = 1;
  Size size = Size.zero;
  ArenaElement meEl = ArenaElement.lightning;
  ArenaElement oppEl = ArenaElement.fire;

  /// 0..1 share of the round's own maximum yield. Stronger fighters burn
  /// brighter.
  ///
  /// The stage assigns this on every rebuild. A rise that arrives while
  /// [ArenaPowerMoment] is armed is the viewer coming back from an episode, so
  /// it fires the power-up moment instead of only brightening the glow.
  double get powerMe => _powerMe;
  set powerMe(double v) {
    final next = v.clamp(0.0, 1.0);
    final prev = _powerMe;
    _powerMe = next;
    if (!_powerSeen) {
      _powerSeen = true;
      return;
    }
    if (next <= prev) return;
    // The stage draws this fraction as power / powerScale, so recovering the
    // integer means multiplying by the same scale. It used to multiply by
    // arenaPowerCeiling (205) while the stage divided by it: the pair agreed
    // with itself and put both fighters at 8% of the glow range.
    final gain = ((next - prev) * powerScale).round();
    if (gain <= 0) return;
    if (!ArenaPowerMoment.fire()) return;
    powerUp(gain: gain);
    // Deferred: the stage assigns this from didUpdateWidget, and the callback
    // sets the fighter's moment, which is a setState. Running it here would
    // setState during build. The queue drains on the next tick.
    final cb = onPowerUp;
    if (cb != null) _later0(0, () => cb(gain));
  }

  /// What the fraction [powerMe] is a fraction of: the power one whole round
  /// can yield. The stage assigns it before it assigns [powerMe] on every
  /// rebuild, so the gain this engine reports is the power that was earned.
  int powerScale = 1;

  double _powerMe = 0.3;
  bool _powerSeen = false;
  double powerOpp = 0.3;

  /// Called when an attack leaves ([fromMe]) and when it lands.
  void Function(bool fromMe, ArenaElement el)? onLaunch;
  void Function(bool towardMe, ArenaElement el, bool big)? onImpact;

  /// Called after a power-up moment is drawn, so the stage can put the
  /// character into its celebrate moment and land the haptic.
  void Function(int gain)? onPowerUp;

  /// The words this layer paints. ArenaFx is a ChangeNotifier with no
  /// BuildContext, so the widget that owns it says them: ArenaDuelStage
  /// assigns these in build, closing over its own AppLocalizations, and this
  /// layer never asks which language it is drawing in. Null means the stage
  /// has not said them yet, and a banner with no words is not drawn at all
  /// rather than drawn blank or in the wrong language.
  String? roundLabel;
  String? fightLabel;
  String Function(int gain)? powerLabel;

  final math.Random _r = math.Random(7);
  final List<_P> _ps = [];
  final List<_Proj> _projs = [];
  final List<_Bolt> _bolts = [];
  final List<_Ring> _rings = [];
  final List<_Pop> _pops = [];
  final List<_Later> _later = [];
  double time = 0;
  double _shake = 0;
  double _flash = 0;
  Color _flashColor = Colors.white;
  /// Where the last hit landed, so the flash blooms there instead of washing
  /// the whole stage white.
  Offset _impactAt = Offset.zero;
  /// True only for the lightning ultimate, which keeps the full-screen flash.
  bool _flashFull = false;
  double _dim = 0;
  double _ambMe = 0;
  double _ambOpp = 0;

  /// Round intro. The stage holds its blows while this runs, so the countdown
  /// is not interrupted by a stray hit.
  bool get introBusy => _introStarted && _introLeft > 0;

  double _introLeft = 0;
  bool _introStarted = false;
  int _introStep = 0;
  String? _bannerText;
  double _bannerT = 0;
  double _bannerDur = 0;

  /// 0..1 animation values the screen turns into character movement.
  double lungeMe = 0;
  double lungeOpp = 0;
  double recoilMe = 0;
  double recoilOpp = 0;

  Offset get shakeOffset => _shake < 0.2
      ? Offset.zero
      : Offset((_r.nextDouble() - 0.5) * 2 * _shake,
          (_r.nextDouble() - 0.5) * 2 * _shake);

  int get _cap => reduced ? 220 : 560;

  Offset chest(bool me) =>
      Offset(size.width * (me ? 0.25 : 0.75), size.height * 0.52);
  Offset feet(bool me) =>
      Offset(size.width * (me ? 0.25 : 0.75), size.height * 0.9);

  double _rnd(double a, double b) => a + _r.nextDouble() * (b - a);

  void _spawn(double x, double y, double vx, double vy, double life,
      double size0, Color c,
      {int kind = 0,
      double grav = 0,
      double drag = 0.5,
      double rot = 0,
      double vr = 0,
      bool add = true}) {
    if (_ps.length >= _cap) return;
    _ps.add(_P(x, y, vx, vy, life, size0, c, kind, grav, drag, rot, vr, add));
  }

  void _burst(Offset at, int n, double v0, double v1, double l0, double l1,
      double s0, double s1, List<Color> cols,
      {int kind = 0, double grav = 0, double drag = 1, bool add = true}) {
    final count = reduced ? (n * 0.5).ceil() : n;
    for (var i = 0; i < count; i++) {
      final a = _r.nextDouble() * math.pi * 2;
      final v = _rnd(v0, v1);
      _spawn(at.dx, at.dy, math.cos(a) * v, math.sin(a) * v, _rnd(l0, l1),
          _rnd(s0, s1), cols[_r.nextInt(cols.length)],
          kind: kind,
          grav: grav,
          drag: drag,
          rot: _r.nextDouble() * 6,
          vr: _rnd(-6, 6),
          add: add);
    }
  }

  void _later0(double delay, VoidCallback fn) => _later.add(_Later(delay, fn));

  // ---------------------------------------------------------------- actions

  /// One attack from a fighter to the other.
  void attack({required bool fromMe, bool big = false}) {
    if (size.isEmpty) return;
    final el = fromMe ? meEl : oppEl;
    final from = chest(fromMe).translate(fromMe ? 30 : -30, -10);
    final to = chest(!fromMe).translate(fromMe ? -10 : 10, 0);
    double dur;
    switch (el) {
      case ArenaElement.fire:
        dur = 0.62;
        break;
      case ArenaElement.ice:
        dur = 0.5;
        break;
      case ArenaElement.lightning:
        dur = 0.3;
        break;
      case ArenaElement.poison:
        dur = 0.75;
        break;
      case ArenaElement.moon:
        dur = 0.6;
        break;
    }
    if (fromMe) {
      lungeMe = 1;
    } else {
      lungeOpp = 1;
    }
    _projs.add(_Proj(from, to, dur, el, big, fromMe));
    final p = arenaPaletteOf(el);
    _burst(from, 12, 40, 160, 0.25, 0.5, 2, 4, [p.core, p.glow],
        kind: el == ArenaElement.lightning ? 1 : 0, drag: 3);
    _rings.add(_Ring(from, p.glow, 46, 0.35, 2.5));
    onLaunch?.call(fromMe, el);
  }

  /// A cheer for my fighter: gold confetti and a "+gain", the same number the
  /// bar gains, so the popup cannot promise 3 while the bar moves by 10.
  void cheer({int gain = 3}) {
    if (size.isEmpty) return;
    final at = chest(true);
    const gold = [AppTheme.goldBright, AppTheme.goldHighlight, Color(0xFFFF9F43)];
    for (var i = 0; i < (reduced ? 14 : 34); i++) {
      _spawn(at.dx + _rnd(-30, 30), at.dy + _rnd(-10, 40), _rnd(-110, 110),
          _rnd(-330, -120), _rnd(0.9, 1.6), _rnd(3, 6),
          gold[_r.nextInt(gold.length)],
          kind: i.isEven ? 5 : 0,
          grav: 300,
          drag: 0.4,
          rot: _rnd(0, 6),
          vr: _rnd(-5, 5));
    }
    _rings.add(_Ring(at, gold.first, 90, 0.7, 3));
    // Above the head, not over the hat and staff glow (pixel pass, 1.1.9g).
    _pops.add(_Pop(at.translate(0, -104), '+$gain', gold.first, 1.1));
  }

  /// The viewer came back from an episode: a gold column, a burst and the
  /// number they earned, at the fighter it belongs to.
  void powerUp({required int gain}) {
    if (size.isEmpty) return;
    final at = chest(true);
    final p = arenaPaletteOf(meEl);
    const gold = [AppTheme.goldBright, AppTheme.goldHighlight, Color(0xFFFFF6DE)];
    _rings.add(_Ring(at.translate(0, 30), gold.first, 110, 0.8, 5));
    _rings.add(_Ring(at.translate(0, 30), p.glow, 70, 0.55, 3));
    _burst(at.translate(0, 20), reduced ? 8 : 30, 90, 300, 0.6, 1.2, 3, 6,
        [gold[0], gold[1], gold[2], p.core],
        kind: 5, grav: 260, drag: 1.1);
    for (var i = 0; i < (reduced ? 5 : 14); i++) {
      _spawn(at.dx + _rnd(-24, 24), at.dy + _rnd(0, 60), _rnd(-18, 18),
          _rnd(-300, -140), _rnd(0.5, 1.0), _rnd(2, 4), gold[1],
          grav: -40, drag: 0.6);
    }
    final label = powerLabel?.call(gain);
    if (label != null) {
      _pops.add(_Pop(at.translate(0, -104), label, gold.first, 1.1));
    }
    _flash = math.max(_flash, 0.18);
    _flashColor = p.core;
  }

  /// End of the round: fireworks over the winner, smoke over the loser.
  void finale({required bool won, required bool draw}) {
    if (size.isEmpty) return;
    if (draw) {
      for (final me in [true, false]) {
        final p = arenaPaletteOf(me ? meEl : oppEl);
        _rings.add(_Ring(chest(me), p.glow, 120, 0.9, 4));
        _burst(chest(me), 24, 60, 200, 0.7, 1.3, 3, 6, [p.core, p.glow],
            kind: 5, drag: 1.2);
      }
      return;
    }
    final winnerMe = won;
    _later0(0.1, () => attack(fromMe: winnerMe, big: true));
    final wp = arenaPaletteOf(winnerMe ? meEl : oppEl);
    final cols = [
      wp.core,
      wp.glow,
      AppTheme.goldBright,
      const Color(0xFFFFFFFF)
    ];
    for (var i = 0; i < (reduced ? 3 : 7); i++) {
      _later0(0.7 + i * 0.32, () {
        final c = chest(winnerMe);
        final at = Offset(c.dx + _rnd(-70, 70), c.dy - _rnd(60, 140));
        _burst(at, 30, 60, 240, 0.7, 1.4, 2.5, 5, cols,
            kind: _r.nextBool() ? 5 : 0, grav: 110, drag: 1.4);
        _rings.add(_Ring(at, cols[_r.nextInt(cols.length)], 70, 0.5, 2));
        _flash = math.max(_flash, 0.12);
        _flashColor = wp.glow;
      });
    }
    _later0(0.5, () {
      final lo = chest(!winnerMe);
      for (var i = 0; i < (reduced ? 8 : 22); i++) {
        _spawn(lo.dx + _rnd(-30, 30), lo.dy + _rnd(0, 60), _rnd(-12, 12),
            _rnd(-50, -15), _rnd(1.4, 2.6), _rnd(14, 30),
            Color(0xFF9A9AA6).withValues(alpha: 0.5),
            kind: 6, drag: 0.3, add: false);
      }
      _dim = 0.28;
    });
  }

  // ---------------------------------------------------------------- impacts

  void _impact(_Proj p) {
    final towardMe = !p.fromMe;
    final at = chest(towardMe);
    final m = p.big ? 1.6 : 1.0;
    final c = arenaPaletteOf(p.el);
    switch (p.el) {
      case ArenaElement.fire:
        _burst(at, (26 * m).round(), 70, 290, 0.5, 1.1, 2, 5,
            [c.core, c.glow, c.dark],
            kind: 3, grav: -70, drag: 1.2);
        for (var i = 0; i < (reduced ? 5 : 12); i++) {
          _spawn(at.dx + _rnd(-22, 22), at.dy + _rnd(-6, 40), _rnd(-40, 40),
              _rnd(-260, -110), _rnd(0.45, 0.95), _rnd(7, 14), c.glow,
              drag: 1.6);
        }
        _rings.add(_Ring(at, c.glow, 90 * m, 0.45, 5));
        _rings.add(_Ring(at, c.core, 55 * m, 0.3, 3));
        _shake = math.max(_shake, 7 * m);
        break;
      case ArenaElement.ice:
        _burst(at, (24 * m).round(), 80, 300, 0.7, 1.4, 2.5, 5, [c.core, c.glow],
            kind: 2, grav: 240, drag: 0.7);
        _burst(at, 8, 40, 180, 0.8, 1.5, 3, 6, [c.core], kind: 5, drag: 1.2);
        _rings.add(_Ring(at, c.glow, 100 * m, 0.55, 4, spokes: 6));
        _shake = math.max(_shake, 5 * m);
        break;
      case ArenaElement.lightning:
        for (var i = 0; i < (p.big ? 3 : 2); i++) {
          _bolts.add(_Bolt(
              Offset(at.dx + _rnd(-60, 60), -10), at.translate(0, 20), 3.2, 0.34));
        }
        _burst(at, (24 * m).round(), 120, 400, 0.15, 0.4, 1.5, 3, [c.core, c.glow],
            kind: 1, drag: 3);
        _rings.add(_Ring(at, c.core, 85 * m, 0.3, 4));
        _flash = math.max(_flash, 0.5);
        _flashColor = c.core;
        _shake = math.max(_shake, 10 * m);
        break;
      case ArenaElement.poison:
        _burst(at, (16 * m).round(), 30, 130, 0.9, 1.6, 3, 7, [c.glow, c.core],
            kind: 4, grav: -30, drag: 0.8);
        _burst(at, (16 * m).round(), 80, 260, 0.5, 1.0, 2.5, 5, [c.glow, c.dark],
            grav: 320, drag: 0.8, add: false);
        _rings.add(_Ring(at, c.glow, 80 * m, 0.5, 4));
        _flash = math.max(_flash, 0.14);
        _flashColor = c.glow;
        _shake = math.max(_shake, 4 * m);
        break;
      case ArenaElement.moon:
        _burst(at, (16 * m).round(), 60, 220, 0.8, 1.5, 3, 7, [c.core, c.glow],
            kind: 5, drag: 1.5);
        _burst(at, 14, 20, 90, 1.0, 1.9, 2, 4, [c.glow]);
        _rings.add(_Ring(at, c.glow, 95 * m, 0.7, 3, crescent: true));
        _flash = math.max(_flash, 0.22);
        _flashColor = c.glow;
        _shake = math.max(_shake, 5 * m);
        break;
    }
    _impactAt = at;
    _flashFull = p.el == ArenaElement.lightning && p.big;
    if (towardMe) {
      recoilMe = 1;
    } else {
      recoilOpp = 1;
    }
    onImpact?.call(towardMe, p.el, p.big);
  }

  // ---------------------------------------------------------------- intro

  void _showBanner(String text, double dur) {
    _bannerText = text;
    _bannerT = 0;
    _bannerDur = dur;
  }

  /// ROUND 1, then 3, 2, 1, then FIGHT. Driven by the stage's own ticker, so
  /// there is no timer for a widget test to wait on. Reduced motion skips it.
  void _intro(double dt) {
    if (!_introStarted) {
      _introStarted = true;
      if (reduced) return;
      _introLeft = 1.5;
      if (roundLabel != null) _showBanner(roundLabel!, 0.85);
      _rings.add(_Ring(chest(true), AppTheme.goldBright, 90, 0.6, 3));
      _rings.add(_Ring(chest(false), AppTheme.goldBright, 90, 0.6, 3));
      return;
    }
    if (_introLeft <= 0) return;
    _introLeft -= dt;
    const steps = [1.1, 0.8, 0.5];
    if (_introStep < steps.length && _introLeft <= steps[_introStep]) {
      _introStep++;
      ArenaSound.instance.countTick();
      _showBanner('${steps.length + 1 - _introStep}', 0.34);
    }
    if (_introLeft <= 0) {
      if (fightLabel != null) _showBanner(fightLabel!, 0.6);
      _flash = math.max(_flash, 0.3);
      _flashColor = arenaPaletteOf(meEl).glow;
      ArenaSound.instance.fight();
    }
  }

  // ---------------------------------------------------------------- update

  void tick(double dt) {
    time += dt;
    if (size.isEmpty) {
      notifyListeners();
      return;
    }
    _intro(dt);
    _ambient(true, dt);
    _ambient(false, dt);
    if (_bannerDur > 0) {
      _bannerT += dt / _bannerDur;
      if (_bannerT >= 1) {
        _bannerDur = 0;
        _bannerText = null;
      }
    }

    for (var i = _later.length - 1; i >= 0; i--) {
      if (i >= _later.length) continue;
      _later[i].t -= dt;
      if (_later[i].t <= 0) {
        final fn = _later.removeAt(i).fn;
        fn();
      }
    }
    for (var i = _projs.length - 1; i >= 0; i--) {
      final p = _projs[i];
      p.t += dt / p.dur;
      p.spin += dt * 14;
      _trail(p);
      if (p.t >= 1) {
        _projs.removeAt(i);
        _impact(p);
      }
    }
    for (var i = _bolts.length - 1; i >= 0; i--) {
      final b = _bolts[i];
      b.life -= dt;
      b.flick -= dt;
      if (b.flick <= 0) {
        b.pts = _jag(b.a, b.b);
        b.flick = 0.045;
      }
      if (b.life <= 0) _bolts.removeAt(i);
    }
    for (var i = _rings.length - 1; i >= 0; i--) {
      _rings[i].t += dt / _rings[i].dur;
      if (_rings[i].t >= 1) _rings.removeAt(i);
    }
    for (var i = _pops.length - 1; i >= 0; i--) {
      _pops[i].t += dt / _pops[i].dur;
      if (_pops[i].t >= 1) _pops.removeAt(i);
    }
    for (var i = _ps.length - 1; i >= 0; i--) {
      final p = _ps[i];
      p.life -= dt;
      if (p.life <= 0) {
        _ps.removeAt(i);
        continue;
      }
      p.vy += p.grav * dt;
      final d = math.exp(-p.drag * dt);
      p.vx *= d;
      p.vy *= d;
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.rot += p.vr * dt;
    }
    _shake *= math.exp(-dt * 9);
    _flash = math.max(0, _flash - dt * 3);
    lungeMe = math.max(0, lungeMe - dt * 3.2);
    lungeOpp = math.max(0, lungeOpp - dt * 3.2);
    recoilMe = math.max(0, recoilMe - dt * 4);
    recoilOpp = math.max(0, recoilOpp - dt * 4);
    notifyListeners();
  }

  List<Offset> _jag(Offset a, Offset b) {
    const n = 9;
    final d = b - a;
    final len = d.distance;
    if (len < 1) return [a, b];
    final nx = -d.dy / len;
    final ny = d.dx / len;
    final pts = <Offset>[a];
    for (var i = 1; i < n; i++) {
      final f = i / n;
      final amp = math.sin(math.pi * f) * len * 0.09 + 3;
      final o = (_r.nextDouble() - 0.5) * 2 * amp;
      pts.add(Offset(a.dx + d.dx * f + nx * o, a.dy + d.dy * f + ny * o));
    }
    pts.add(b);
    return pts;
  }

  void _trail(_Proj p) {
    final at = p.pos;
    final c = arenaPaletteOf(p.el);
    final m = p.big ? 1.5 : 1.0;
    switch (p.el) {
      case ArenaElement.fire:
        _spawn(at.dx + _rnd(-4, 4), at.dy + _rnd(-4, 4), _rnd(-30, 30),
            _rnd(-60, 20), _rnd(0.25, 0.6), _rnd(3, 6) * m,
            [c.core, c.glow, c.dark][_r.nextInt(3)],
            kind: 3, grav: -40, drag: 1);
        break;
      case ArenaElement.ice:
        _spawn(at.dx, at.dy, _rnd(-25, 25), _rnd(-10, 40), _rnd(0.4, 0.9),
            _rnd(2, 4) * m, c.core,
            kind: 2, grav: 90, drag: 0.8, rot: p.spin, vr: 5);
        break;
      case ArenaElement.lightning:
        _spawn(at.dx, at.dy, _rnd(-120, 120), _rnd(-120, 120), _rnd(0.1, 0.22),
            1.6, _r.nextBool() ? c.core : c.glow,
            kind: 1, drag: 3);
        break;
      case ArenaElement.poison:
        _spawn(at.dx, at.dy, _rnd(-20, 20), _rnd(10, 50), _rnd(0.4, 0.9),
            _rnd(2.5, 5) * m, c.glow,
            kind: _r.nextInt(3) == 0 ? 4 : 0, grav: 80, drag: 0.8);
        break;
      case ArenaElement.moon:
        _spawn(at.dx, at.dy, _rnd(-20, 20), _rnd(-20, 20), _rnd(0.5, 1.0),
            _rnd(2, 4) * m, _r.nextBool() ? c.core : c.glow,
            kind: _r.nextInt(3) == 0 ? 5 : 0, drag: 1.2);
        break;
    }
  }

  void _ambient(bool me, double dt) {
    final el = me ? meEl : oppEl;
    final pw = me ? powerMe : powerOpp;
    final k = (0.6 + 0.9 * pw.clamp(0.0, 1.0)) * (reduced ? 0.4 : 1.0);
    double rate;
    switch (el) {
      case ArenaElement.fire:
        rate = 16;
        break;
      case ArenaElement.ice:
        rate = 11;
        break;
      case ArenaElement.lightning:
        rate = 9;
        break;
      case ArenaElement.poison:
        rate = 10;
        break;
      case ArenaElement.moon:
        rate = 9;
        break;
    }
    var acc = (me ? _ambMe : _ambOpp) + rate * k * dt;
    final c = arenaPaletteOf(el);
    final centre = chest(me);
    final foot = feet(me);
    while (acc >= 1) {
      acc -= 1;
      final bx = centre.dx + _rnd(-0.5, 0.5) * size.width * 0.2;
      final by = foot.dy - _r.nextDouble() * size.height * 0.62;
      switch (el) {
        case ArenaElement.fire:
          _spawn(bx, by + 30, _rnd(-18, 18), _rnd(-110, -45), _rnd(0.8, 1.5),
              _rnd(2, 4.5), [c.core, c.glow, c.glow][_r.nextInt(3)],
              kind: 3, grav: -20, drag: 0.3);
          break;
        case ArenaElement.ice:
          _spawn(bx, centre.dy - size.height * 0.35, _rnd(-12, 12),
              _rnd(20, 55), _rnd(1.6, 2.6), _rnd(2, 4), c.core,
              kind: _r.nextInt(4) == 0 ? 5 : 2,
              drag: 0.2,
              rot: _rnd(0, 6),
              vr: _rnd(-2, 2));
          break;
        case ArenaElement.lightning:
          final dir = _r.nextDouble() * math.pi * 2;
          final v = _rnd(80, 220);
          _spawn(bx, by, math.cos(dir) * v, math.sin(dir) * v, _rnd(0.1, 0.25),
              1.6, _r.nextBool() ? c.core : c.glow,
              kind: 1, drag: 3);
          if (_r.nextDouble() < 0.1 && _bolts.length < 8) {
            final a = Offset(bx, by);
            _bolts.add(_Bolt(
                a,
                a.translate(_rnd(-60, 60), _rnd(-60, 40)),
                1.6,
                0.14));
          }
          break;
        case ArenaElement.poison:
          _spawn(bx, by + 30, _rnd(-10, 10), _rnd(-70, -28), _rnd(1.2, 2.0),
              _rnd(3, 7), c.glow,
              kind: 4, drag: 0.2);
          break;
        case ArenaElement.moon:
          _spawn(bx, by, _rnd(-10, 10), _rnd(-25, -6), _rnd(1.5, 2.6),
              _rnd(2, 4), c.glow,
              kind: _r.nextInt(5) == 0 ? 5 : 0, drag: 0.2);
          break;
      }
    }
    if (me) {
      _ambMe = acc;
    } else {
      _ambOpp = acc;
    }
  }

  // ---------------------------------------------------------------- paint

  /// Ground glow under the fighters, drawn behind them.
  void paintUnder(Canvas canvas, Size s) {
    if (size.isEmpty) return;
    for (final me in [true, false]) {
      final c = arenaPaletteOf(me ? meEl : oppEl);
      final f = feet(me);
      final pw = (me ? powerMe : powerOpp).clamp(0.0, 1.0);
      final pulse = 0.75 + 0.25 * math.sin(time * 3 + (me ? 0 : 2));
      final w = s.width * (0.2 + 0.08 * pw);
      final rect = Rect.fromCenter(
          center: f.translate(0, -6), width: w * 2, height: w * 0.5);
      final paint = Paint()
        ..shader = RadialGradient(colors: [
          c.glow.withValues(alpha: 0.38 * pulse),
          c.glow.withValues(alpha: 0.0)
        ]).createShader(rect)
        ..blendMode = BlendMode.plus;
      canvas.drawOval(rect, paint);
      final tall = Rect.fromCenter(
          center: chest(me), width: w * 1.5, height: s.height * 0.9);
      final back = Paint()
        ..shader = RadialGradient(colors: [
          c.dark.withValues(alpha: 0.28 * pulse),
          c.dark.withValues(alpha: 0.0)
        ]).createShader(tall);
      canvas.drawOval(tall, back);
    }
  }

  /// Projectiles, bolts, particles, rings and pop-ups, drawn in front.
  void paintOver(Canvas canvas, Size s) {
    if (size.isEmpty) return;
    for (final r in _rings) {
      _paintRing(canvas, r);
    }
    for (final p in _projs) {
      _paintProj(canvas, p);
    }
    for (final b in _bolts) {
      _paintBolt(canvas, b);
    }
    for (final p in _ps) {
      _paintP(canvas, p);
    }
    for (final p in _pops) {
      final e = Curves.easeOut.transform(p.t);
      final a = p.t < 0.7 ? 1.0 : (1 - p.t) / 0.3;
      final tp = TextPainter(
        text: TextSpan(
            text: p.text,
            style: TextStyle(
                color: p.c.withValues(alpha: a.clamp(0.0, 1.0)),
                fontSize: 24,
                fontWeight: FontWeight.w900,
                shadows: [
                  Shadow(
                      blurRadius: 10,
                      color: Colors.black.withValues(alpha: 0.95)),
                  const Shadow(offset: Offset(0, 1), color: Colors.black),
                ])),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas,
          Offset(p.at.dx - tp.width / 2, p.at.dy - 50 * e - tp.height / 2));
      tp.dispose();
    }
    if (_bannerText != null && _bannerDur > 0) {
      _paintBanner(canvas, s);
    }
    if (_dim > 0.01) {
      canvas.drawRect(Offset.zero & s,
          Paint()..color = const Color(0xFF05020A).withValues(alpha: _dim));
    }
    if (_flash > 0.01) {
      final a = (_flash * 0.5).clamp(0.0, 0.5);
      if (_flashFull) {
        // The lightning ultimate is the one hit allowed to wash the screen.
        canvas.drawRect(
            Offset.zero & s,
            Paint()
              ..color = _flashColor.withValues(alpha: a)
              ..blendMode = BlendMode.plus);
      } else {
        // Every other hit blooms where it landed, in its element colour.
        final r = s.shortestSide * (0.28 + 0.5 * _flash);
        canvas.drawCircle(
            _impactAt,
            r,
            Paint()
              ..shader = ui.Gradient.radial(_impactAt, r, [
                _flashColor.withValues(alpha: a),
                _flashColor.withValues(alpha: 0),
              ])
              ..blendMode = BlendMode.plus);
      }
    }
  }

  void _paintBanner(Canvas canvas, Size s) {
    final t = _bannerT.clamp(0.0, 1.0);
    final enter = Curves.easeOutBack.transform((t / 0.35).clamp(0.0, 1.0));
    final fade = t < 0.7 ? 1.0 : (1 - (t - 0.7) / 0.3);
    final a = fade.clamp(0.0, 1.0);
    final y = s.height * (0.5 - 0.32 * (1 - enter));
    final tp = TextPainter(
      text: TextSpan(
          text: _bannerText,
          style: TextStyle(
              color: AppTheme.goldBright.withValues(alpha: a),
              fontFamily: 'Cinzel',
              fontSize: 42,
              fontWeight: FontWeight.w900,
              letterSpacing: 3,
              shadows: [
                Shadow(
                    blurRadius: 18,
                    color: Colors.black.withValues(alpha: 0.9)),
                const Shadow(offset: Offset(0, 2), color: Colors.black),
              ])),
      textDirection: TextDirection.ltr,
    )..layout();
    canvas.save();
    canvas.translate(s.width / 2, y);
    canvas.scale(0.86 + 0.14 * enter);
    canvas.drawRect(
        Rect.fromCenter(
            center: Offset.zero, width: s.width * 0.9, height: tp.height + 20),
        Paint()..color = AppTheme.wineBlack.withValues(alpha: 0.5 * a));
    tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
    canvas.restore();
    tp.dispose();
  }

  Path _star(double r) {
    final p = Path();
    for (var i = 0; i < 8; i++) {
      final rr = i.isEven ? r : r * 0.35;
      final a = math.pi * i / 4 - math.pi / 2;
      final x = rr * math.cos(a);
      final y = rr * math.sin(a);
      if (i == 0) {
        p.moveTo(x, y);
      } else {
        p.lineTo(x, y);
      }
    }
    p.close();
    return p;
  }

  Path _diamond(double r) => Path()
    ..moveTo(0, -r * 1.7)
    ..lineTo(r * 0.7, 0)
    ..lineTo(0, r * 1.7)
    ..lineTo(-r * 0.7, 0)
    ..close();

  Path _crescent(double r) {
    final a = Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: r));
    final b = Path()
      ..addOval(Rect.fromCircle(
          center: Offset(r * 0.45, -r * 0.1), radius: r * 0.85));
    return Path.combine(PathOperation.difference, a, b);
  }

  void _paintP(Canvas canvas, _P p) {
    final f = (p.life / p.max).clamp(0.0, 1.0);
    final a = p.kind == 6 ? f * 0.5 : (f < 0.3 ? f / 0.3 : 1.0);
    final paint = Paint();
    if (p.add) paint.blendMode = BlendMode.plus;
    final pos = Offset(p.x, p.y);
    switch (p.kind) {
      case 1:
        paint
          ..color = p.c.withValues(alpha: a)
          ..strokeWidth = p.size
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(pos, pos - Offset(p.vx, p.vy) * 0.035, paint);
        break;
      case 2:
        canvas.save();
        canvas.translate(p.x, p.y);
        canvas.rotate(p.rot);
        paint.color = p.c.withValues(alpha: a);
        canvas.drawPath(_diamond(p.size), paint);
        canvas.restore();
        break;
      case 3:
        final r = p.size * (0.4 + 0.6 * f);
        canvas.drawCircle(pos, r * 2.2, paint..color = p.c.withValues(alpha: a * 0.25));
        canvas.drawCircle(pos, r, paint..color = p.c.withValues(alpha: a));
        break;
      case 4:
        final pr = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = p.c.withValues(alpha: a * 0.9);
        if (p.add) pr.blendMode = BlendMode.plus;
        canvas.drawCircle(pos, p.size, pr);
        canvas.drawCircle(pos.translate(-p.size * 0.35, -p.size * 0.35),
            p.size * 0.22, Paint()..color = Colors.white.withValues(alpha: a * 0.8));
        break;
      case 5:
        canvas.save();
        canvas.translate(p.x, p.y);
        canvas.rotate(p.rot);
        final tw = 0.6 + 0.4 * math.sin(time * 14 + p.x);
        paint.color = p.c.withValues(alpha: (a * tw).clamp(0.0, 1.0));
        canvas.drawPath(_star(p.size * 1.6), paint);
        canvas.restore();
        break;
      case 6:
        final r = p.size * (1.6 - 0.6 * f);
        canvas.drawCircle(pos, r, paint..color = p.c.withValues(alpha: a));
        break;
      default:
        canvas.drawCircle(pos, p.size * 2.4, paint..color = p.c.withValues(alpha: a * 0.22));
        canvas.drawCircle(pos, p.size, paint..color = p.c.withValues(alpha: a));
    }
  }

  void _paintRing(Canvas canvas, _Ring r) {
    final e = Curves.easeOutCubic.transform(r.t);
    final rad = r.maxR * e;
    final a = (1 - r.t).clamp(0.0, 1.0);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r.width * (1 - 0.6 * r.t)
      ..color = r.c.withValues(alpha: a)
      ..blendMode = BlendMode.plus;
    if (r.crescent) {
      canvas.save();
      canvas.translate(r.at.dx, r.at.dy);
      canvas.rotate(r.t * 3);
      canvas.drawPath(
          _crescent(rad), Paint()..color = r.c.withValues(alpha: a * 0.7)..blendMode = BlendMode.plus);
      canvas.restore();
      return;
    }
    canvas.drawCircle(r.at, rad, p);
    if (r.spokes > 0) {
      for (var i = 0; i < r.spokes; i++) {
        final ang = math.pi * 2 * i / r.spokes + 0.3;
        final d = Offset(math.cos(ang), math.sin(ang));
        canvas.drawLine(r.at + d * (rad * 0.3), r.at + d * (rad * 1.15), p);
      }
    }
  }

  void _paintBolt(Canvas canvas, _Bolt b) {
    if (b.pts.length < 2) return;
    final path = Path()..moveTo(b.pts.first.dx, b.pts.first.dy);
    for (final o in b.pts.skip(1)) {
      path.lineTo(o.dx, o.dy);
    }
    final a = (b.life / b.maxLife).clamp(0.0, 1.0);
    final g = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..blendMode = BlendMode.plus;
    canvas.drawPath(path,
        g..strokeWidth = b.w * 5..color = const Color(0xFF7FA6FF).withValues(alpha: 0.28 * a));
    canvas.drawPath(path,
        g..strokeWidth = b.w * 2.4..color = const Color(0xFFFFE14D).withValues(alpha: 0.7 * a));
    canvas.drawPath(path,
        g..strokeWidth = b.w..color = Colors.white.withValues(alpha: a));
  }

  void _paintProj(Canvas canvas, _Proj p) {
    final at = p.pos;
    final c = arenaPaletteOf(p.el);
    final m = p.big ? 1.5 : 1.0;
    final add = Paint()..blendMode = BlendMode.plus;
    switch (p.el) {
      case ArenaElement.fire:
        final rect = Rect.fromCircle(center: at, radius: 34 * m);
        canvas.drawCircle(
            at,
            34 * m,
            Paint()
              ..blendMode = BlendMode.plus
              ..shader = RadialGradient(colors: [
                c.glow.withValues(alpha: 0.7),
                c.glow.withValues(alpha: 0)
              ]).createShader(rect));
        canvas.drawCircle(at, 13 * m, add..color = c.glow);
        canvas.drawCircle(at, 7 * m, add..color = c.core);
        break;
      case ArenaElement.ice:
        canvas.drawCircle(
            at,
            26 * m,
            Paint()
              ..blendMode = BlendMode.plus
              ..shader = RadialGradient(colors: [
                c.glow.withValues(alpha: 0.55),
                c.glow.withValues(alpha: 0)
              ]).createShader(Rect.fromCircle(center: at, radius: 26 * m)));
        canvas.save();
        canvas.translate(at.dx, at.dy);
        canvas.rotate(p.spin);
        canvas.drawPath(_diamond(9 * m), Paint()..color = c.core);
        canvas.drawPath(
            _diamond(9 * m),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2
              ..color = c.glow);
        canvas.restore();
        break;
      case ArenaElement.lightning:
        final dir = (p.to - p.from);
        final head = at;
        final tail = Offset.lerp(p.from, head, 0.0)!;
        final pts = _jag(tail, head + dir * 0.0);
        final path = Path()..moveTo(pts.first.dx, pts.first.dy);
        for (final o in pts.skip(1)) {
          path.lineTo(o.dx, o.dy);
        }
        final g = Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..blendMode = BlendMode.plus;
        canvas.drawPath(path, g..strokeWidth = 9 * m..color = c.dark.withValues(alpha: 0.35));
        canvas.drawPath(path, g..strokeWidth = 4 * m..color = c.glow.withValues(alpha: 0.8));
        canvas.drawPath(path, g..strokeWidth = 1.8 * m..color = Colors.white);
        canvas.drawCircle(head, 9 * m, add..color = c.core.withValues(alpha: 0.9));
        break;
      case ArenaElement.poison:
        canvas.drawCircle(
            at,
            28 * m,
            Paint()
              ..blendMode = BlendMode.plus
              ..shader = RadialGradient(colors: [
                c.glow.withValues(alpha: 0.5),
                c.glow.withValues(alpha: 0)
              ]).createShader(Rect.fromCircle(center: at, radius: 28 * m)));
        final wob = 1 + 0.12 * math.sin(p.spin * 1.5);
        canvas.drawOval(
            Rect.fromCenter(center: at, width: 22 * m * wob, height: 22 * m / wob),
            Paint()..color = c.dark);
        canvas.drawOval(
            Rect.fromCenter(center: at, width: 16 * m * wob, height: 16 * m / wob),
            Paint()..color = c.glow);
        canvas.drawCircle(at.translate(-3 * m, -3 * m), 3 * m,
            Paint()..color = Colors.white.withValues(alpha: 0.85));
        break;
      case ArenaElement.moon:
        canvas.drawCircle(
            at,
            36 * m,
            Paint()
              ..blendMode = BlendMode.plus
              ..shader = RadialGradient(colors: [
                c.glow.withValues(alpha: 0.5),
                c.glow.withValues(alpha: 0)
              ]).createShader(Rect.fromCircle(center: at, radius: 36 * m)));
        canvas.save();
        canvas.translate(at.dx, at.dy);
        canvas.rotate(p.spin * 0.6);
        canvas.drawPath(_crescent(18 * m), Paint()..color = c.core);
        canvas.restore();
        break;
    }
  }
}

/// Paints the fx under ([under] true) or over the characters.
class ArenaFxPainter extends CustomPainter {
  ArenaFxPainter(this.fx, {required this.under}) : super(repaint: fx);
  final ArenaFx fx;
  final bool under;

  @override
  void paint(Canvas canvas, Size size) {
    if (under) {
      fx.paintUnder(canvas, size);
    } else {
      fx.paintOver(canvas, size);
    }
  }

  @override
  bool shouldRepaint(covariant ArenaFxPainter old) =>
      old.fx != fx || old.under != under;
}
