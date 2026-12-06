import 'dart:math' as math;
import 'dart:typed_data';

/// Procedural sound for the Arena. Pure Dart (no Flutter, no assets, no
/// network): every sound is computed from oscillators, filtered noise and
/// envelopes and returned as the bytes of a mono 16-bit WAV file.
///
/// Rendering is deterministic: the same id always gives the same bytes, so the
/// sounds are testable and cacheable. Heavy work is meant to run in an
/// isolate (see ArenaSound), the functions here are plain and synchronous.
const int kArenaRate = 22050;

/// Ids of every sound this file can render. The first part of a character id
/// ("fire", "ice", ...) is the element, the second the action.
class ArenaSynth {
  ArenaSynth._();

  static const List<String> elements = ['fire', 'ice', 'thunder', 'poison', 'moon'];
  static const List<String> actions = ['cast', 'attack', 'hit', 'ult'];

  static const List<String> uiIds = [
    'ui_tap', 'ui_select', 'ui_confirm', 'ui_back', 'ui_tab', 'ui_error',
    'ui_tick', 'ui_cheer', 'ui_emote', 'ui_open', 'ui_vs', 'ui_power',
    'ui_powerup', 'ui_count', 'ui_fight',
  ];
  static const List<String> matchIds = [
    'round_start', 'round_win', 'round_lose', 'round_draw', 'round_end',
  ];
  static const List<String> ambientIds = [
    'amb_fire', 'amb_ice', 'amb_thunder', 'amb_poison', 'amb_moon',
  ];

  static List<String> get allIds => [
        for (final e in elements)
          for (final a in actions) '${e}_$a',
        ...uiIds,
        ...matchIds,
        ...ambientIds,
      ];

  /// Element for a character id. Accepts the English world ids and the
  /// Chinese-pinyin ids the app also uses. Unknown ids get the moon element,
  /// the gentlest one.
  static String elementOf(String? charId) {
    switch ((charId ?? '').toLowerCase()) {
      case 'blaze':
      case 'huoling':
        return 'fire';
      case 'frost':
      case 'xuelian':
        return 'ice';
      case 'thunder':
      case 'jinlei':
        return 'thunder';
      case 'viper':
      case 'fengyu':
        return 'poison';
      case 'luna':
      case 'shenyue':
      default:
        return 'moon';
    }
  }

  /// Renders [id] to WAV bytes. Unknown ids give 50 ms of silence, never a throw.
  static Uint8List render(String id) {
    try {
      final o = _build(id);
      final loop = id.startsWith('amb_');
      return _wav(_finish(o, gain: loop ? 0.8 : 0.92, fade: !loop));
    } catch (_) {
      return _wav(Float64List(kArenaRate ~/ 20));
    }
  }

  /// Rendered samples before WAV packing (floats in -1..1). For tests.
  static Float64List samples(String id) {
    final loop = id.startsWith('amb_');
    return _finish(_build(id), gain: loop ? 0.8 : 0.92, fade: !loop);
  }

  static Float64List _build(String id) {
    final seed = id.codeUnits.fold<int>(7, (a, c) => (a * 31 + c) & 0x7fffffff);
    final r = math.Random(seed);
    switch (id) {
      case 'fire_cast': return _fireCast(r);
      case 'fire_attack': return _fireAttack(r);
      case 'fire_hit': return _fireHit(r);
      case 'fire_ult': return _fireUlt(r);
      case 'ice_cast': return _iceCast(r);
      case 'ice_attack': return _iceAttack(r);
      case 'ice_hit': return _iceHit(r);
      case 'ice_ult': return _iceUlt(r);
      case 'thunder_cast': return _thunderCast(r);
      case 'thunder_attack': return _thunderAttack(r);
      case 'thunder_hit': return _thunderHit(r);
      case 'thunder_ult': return _thunderUlt(r);
      case 'poison_cast': return _poisonCast(r);
      case 'poison_attack': return _poisonAttack(r);
      case 'poison_hit': return _poisonHit(r);
      case 'poison_ult': return _poisonUlt(r);
      case 'moon_cast': return _moonCast(r);
      case 'moon_attack': return _moonAttack(r);
      case 'moon_hit': return _moonHit(r);
      case 'moon_ult': return _moonUlt(r);
      case 'ui_tap': return _uiTap();
      case 'ui_select': return _uiSelect();
      case 'ui_confirm': return _uiConfirm();
      case 'ui_back': return _uiBack();
      case 'ui_tab': return _uiTab(r);
      case 'ui_error': return _uiError();
      case 'ui_tick': return _uiTick();
      case 'ui_cheer': return _uiCheer();
      case 'ui_emote': return _uiEmote();
      case 'ui_open': return _uiOpen(r);
      case 'ui_vs': return _uiVs(r);
      case 'ui_power': return _uiPower();
      case 'ui_powerup': return _uiPowerUp(r);
      case 'ui_count': return _uiCount(r);
      case 'ui_fight': return _uiFight(r);
      case 'round_start': return _roundStart(r);
      case 'round_win': return _roundWin();
      case 'round_lose': return _roundLose();
      case 'round_draw': return _roundDraw();
      case 'round_end': return _roundEnd(r);
      case 'amb_fire': return _ambient(r, 'fire');
      case 'amb_ice': return _ambient(r, 'ice');
      case 'amb_thunder': return _ambient(r, 'thunder');
      case 'amb_poison': return _ambient(r, 'poison');
      case 'amb_moon': return _ambient(r, 'moon');
    }
    return Float64List(kArenaRate ~/ 20);
  }

  // ---------------------------------------------------------------- basics

  static const double _tau = 2 * math.pi;

  static int _len(double s) => (s * kArenaRate).round();

  /// One-pole low-pass coefficient for cutoff [fc] Hz.
  static double _k(double fc) =>
      1 - math.exp(-_tau * fc.clamp(10.0, 10000.0) / kArenaRate);

  /// Rise to a peak at [peak] seconds then fall to about -40 dB at [dur].
  static double _swell(double t, double peak, double dur) {
    if (t < 0) return 0;
    if (t < peak) {
      final x = t / peak;
      return x * x;
    }
    final k = math.log(100) / math.max(0.01, dur - peak);
    return math.exp(-(t - peak) * k);
  }

  static double _clampD(double v, double lo, double hi) =>
      v < lo ? lo : (v > hi ? hi : v);

  /// Adds a note: a sweep from [f0] to [f1] Hz. [shape] 0 sine, 1 triangle,
  /// 2 soft square, 3 saw (soft). Fast attack, exponential release over [dur].
  static void _tone(Float64List o, double start, double dur, double f0,
      double f1, double amp,
      {int shape = 0, double attack = 0.004, double vib = 0, double vibHz = 6}) {
    final s0 = _len(start);
    final n = _len(dur);
    var ph = 0.0;
    for (var i = 0; i < n; i++) {
      final idx = s0 + i;
      if (idx < 0 || idx >= o.length) continue;
      final t = i / kArenaRate;
      final u = n <= 1 ? 1.0 : i / (n - 1);
      var f = f0 + (f1 - f0) * u;
      if (vib != 0) f *= 1 + vib * math.sin(_tau * vibHz * t);
      ph += _tau * f / kArenaRate;
      if (ph > _tau) ph -= _tau * (ph / _tau).floor();
      double w;
      switch (shape) {
        case 1:
          w = (2 / math.pi) * math.asin(math.sin(ph));
          break;
        case 2:
          w = math.sin(ph) + math.sin(3 * ph) / 3 + math.sin(5 * ph) / 5;
          w *= 0.8;
          break;
        case 3:
          w = math.sin(ph) + math.sin(2 * ph) / 2 + math.sin(3 * ph) / 3 +
              math.sin(4 * ph) / 4;
          w *= 0.6;
          break;
        default:
          w = math.sin(ph);
      }
      final a = t < attack ? t / attack : 1.0;
      final rel = math.exp(-4.6 * u);
      o[idx] += w * amp * a * rel;
    }
  }

  /// Adds a struck bell: inharmonic partials, each with its own decay.
  static void _bell(Float64List o, double start, double f, double amp,
      double decay) {
    const ratios = [1.0, 2.76, 5.40, 8.93, 13.34];
    const amps = [1.0, 0.55, 0.28, 0.14, 0.07];
    const dk = [1.0, 0.7, 0.5, 0.35, 0.25];
    final s0 = _len(start);
    final n = _len(decay * 1.6);
    for (var p = 0; p < ratios.length; p++) {
      final fp = f * ratios[p];
      if (fp > 9500) continue;
      final w = _tau * fp / kArenaRate;
      final tau = decay * dk[p] / 4.6;
      for (var i = 0; i < n; i++) {
        final idx = s0 + i;
        if (idx < 0 || idx >= o.length) continue;
        final t = i / kArenaRate;
        final a = t < 0.002 ? t / 0.002 : 1.0;
        o[idx] += math.sin(w * i) * amp * amps[p] * a * math.exp(-t / tau);
      }
    }
  }

  /// Short burst of noise with an exponential decay, added at [start].
  static void _burst(Float64List o, math.Random r, double start, double dur,
      double amp,
      {double hp = 0, double lp = 0}) {
    final s0 = _len(start);
    final n = _len(dur);
    var sh = 0.0;
    var sl = 0.0;
    final kh = hp > 0 ? _k(hp) : 0.0;
    final kl = lp > 0 ? _k(lp) : 1.0;
    for (var i = 0; i < n; i++) {
      final idx = s0 + i;
      if (idx < 0 || idx >= o.length) continue;
      var x = r.nextDouble() * 2 - 1;
      if (lp > 0) {
        sl += kl * (x - sl);
        x = sl;
      }
      if (hp > 0) {
        sh += kh * (x - sh);
        x = x - sh;
      }
      o[idx] += x * amp * math.exp(-4.6 * i / n);
    }
  }

  /// Sparse crackles: [count] tiny noise ticks scattered in [from, to].
  static void _crackle(Float64List o, math.Random r, int count, double from,
      double to, double amp, {double hp = 1500, double len = 0.012}) {
    for (var c = 0; c < count; c++) {
      final st = from + r.nextDouble() * (to - from);
      _burst(o, r, st, len * (0.5 + r.nextDouble()), amp * (0.3 + 0.7 * r.nextDouble()),
          hp: hp);
    }
  }

  /// Filtered noise with a moving band. [fc] and [gain] are functions of time.
  static void _band(Float64List o, math.Random r, double start, double dur,
      double Function(double t) fc, double Function(double t) gain,
      {double widthRatio = 0.3}) {
    final s0 = _len(start);
    final n = _len(dur);
    var s1 = 0.0;
    var s2 = 0.0;
    for (var i = 0; i < n; i++) {
      final idx = s0 + i;
      final t = i / kArenaRate;
      final x = r.nextDouble() * 2 - 1;
      final f = fc(t);
      s1 += _k(f) * (x - s1);
      s2 += _k(f * widthRatio) * (x - s2);
      if (idx < 0 || idx >= o.length) continue;
      o[idx] += (s1 - s2) * gain(t) * 2.2;
    }
  }

  /// Low rumble: low-passed noise plus a sub sine.
  static void _rumble(Float64List o, math.Random r, double start, double dur,
      double amp, double fc, {double decay = 1.0}) {
    final s0 = _len(start);
    final n = _len(dur);
    var s = 0.0;
    var s2 = 0.0;
    for (var i = 0; i < n; i++) {
      final idx = s0 + i;
      if (idx < 0 || idx >= o.length) continue;
      final t = i / kArenaRate;
      final x = r.nextDouble() * 2 - 1;
      s += _k(fc) * (x - s);
      s2 += _k(fc) * (s - s2);
      final roll = 0.65 + 0.35 * math.sin(_tau * 7 * t + 1.3) * math.sin(_tau * 3.1 * t);
      final env = (t < 0.02 ? t / 0.02 : 1.0) * math.exp(-t * 4.6 / (dur * decay));
      o[idx] += s2 * 6.0 * amp * roll * env;
    }
  }

  /// Peak-normalises to [gain], soft-clips, and fades the last 8 ms (not for
  /// loops) so no sound ends on a click.
  static Float64List _finish(Float64List o, {double gain = 0.9, bool fade = true}) {
    var peak = 0.0;
    for (final v in o) {
      final a = v.abs();
      if (a > peak) peak = a;
    }
    final scale = peak > 1e-9 ? gain / peak : 0.0;
    final f = math.min(o.length, _len(0.008));
    final out = Float64List(o.length);
    for (var i = 0; i < o.length; i++) {
      var v = o[i] * scale;
      // gentle saturation, keeps the peak under the gain
      v = v / (1 + 0.25 * v.abs());
      if (fade && i >= o.length - f) v *= (o.length - 1 - i) / f;
      if (fade && i < 12) v *= i / 12; // 0.5 ms fade in, no click at the start
      out[i] = _clampD(v, -1.0, 1.0);
    }
    return out;
  }

  /// Packs samples into a mono 16-bit PCM WAV file.
  static Uint8List _wav(Float64List s) {
    final dataLen = s.length * 2;
    final b = ByteData(44 + dataLen);
    void tag(int off, String t) {
      for (var i = 0; i < 4; i++) {
        b.setUint8(off + i, t.codeUnitAt(i));
      }
    }

    tag(0, 'RIFF');
    b.setUint32(4, 36 + dataLen, Endian.little);
    tag(8, 'WAVE');
    tag(12, 'fmt ');
    b.setUint32(16, 16, Endian.little);
    b.setUint16(20, 1, Endian.little);
    b.setUint16(22, 1, Endian.little);
    b.setUint32(24, kArenaRate, Endian.little);
    b.setUint32(28, kArenaRate * 2, Endian.little);
    b.setUint16(32, 2, Endian.little);
    b.setUint16(34, 16, Endian.little);
    tag(36, 'data');
    b.setUint32(40, dataLen, Endian.little);
    for (var i = 0; i < s.length; i++) {
      b.setInt16(44 + i * 2, (s[i] * 32767).round().clamp(-32768, 32767),
          Endian.little);
    }
    return b.buffer.asUint8List();
  }

  // ------------------------------------------------------------------ fire

  /// Fire cast: a low breath that swells, a rising whoosh.
  static Float64List _fireCast(math.Random r) {
    final o = Float64List(_len(0.7));
    _band(o, r, 0, 0.7, (t) => 200 + 1400 * t / 0.7, (t) => _swell(t, 0.55, 0.7) * 0.8);
    _tone(o, 0, 0.7, 55, 90, 0.35, shape: 3);
    _crackle(o, r, 8, 0.2, 0.65, 0.25);
    return o;
  }

  /// Fire attack: the whoosh. Noise band sweeps up and back, sub rumble,
  /// crackle on top.
  static Float64List _fireAttack(math.Random r) {
    final o = Float64List(_len(0.95));
    _band(o, r, 0, 0.95,
        (t) => 250 + 2800 * math.sin(math.pi * math.min(1.0, t / 0.7)).abs(),
        (t) => _swell(t, 0.24, 0.95));
    _tone(o, 0, 0.9, 80, 45, 0.5, shape: 3);
    _burst(o, r, 0.2, 0.25, 0.5, lp: 3000);
    _crackle(o, r, 26, 0.08, 0.9, 0.35);
    return o;
  }

  /// Fire hit: a thump with a burning crackle tail.
  static Float64List _fireHit(math.Random r) {
    final o = Float64List(_len(0.6));
    _tone(o, 0, 0.35, 150, 38, 1.0);
    _burst(o, r, 0, 0.3, 0.8, lp: 2500);
    _rumble(o, r, 0, 0.55, 0.6, 400, decay: 0.8);
    _crackle(o, r, 22, 0.05, 0.58, 0.35);
    return o;
  }

  /// Fire ultimate: long roaring swell, blast, embers.
  static Float64List _fireUlt(math.Random r) {
    final o = Float64List(_len(2.0));
    _band(o, r, 0, 1.3, (t) => 150 + 2600 * t / 1.3, (t) => _swell(t, 1.2, 1.3) * 0.9);
    _tone(o, 0, 1.3, 50, 110, 0.4, shape: 3);
    _burst(o, r, 1.25, 0.5, 1.0, lp: 4000);
    _tone(o, 1.25, 0.7, 120, 30, 1.1);
    _rumble(o, r, 1.25, 0.75, 0.9, 500, decay: 1.0);
    _crackle(o, r, 40, 0.1, 1.95, 0.3);
    return o;
  }

  // ------------------------------------------------------------------- ice

  /// Ice cast: a cold shimmer rising, small glass pings.
  static Float64List _iceCast(math.Random r) {
    final o = Float64List(_len(0.8));
    for (var i = 0; i < 6; i++) {
      final f = 2200.0 + i * 650 + r.nextDouble() * 200;
      _tone(o, i * 0.07, 0.5, f, f * 1.04, 0.18, vib: 0.01, vibHz: 9);
    }
    _band(o, r, 0, 0.8, (t) => 3000 + 3000 * t, (t) => _swell(t, 0.6, 0.8) * 0.3,
        widthRatio: 0.5);
    return o;
  }

  /// Ice attack: icy whistle sweep with a glittering shimmer.
  static Float64List _iceAttack(math.Random r) {
    final o = Float64List(_len(0.8));
    _band(o, r, 0, 0.8, (t) => 4500 - 2200 * t / 0.8, (t) => _swell(t, 0.2, 0.8) * 0.7,
        widthRatio: 0.55);
    for (var i = 0; i < 9; i++) {
      final f = 2400.0 + r.nextDouble() * 3600;
      _tone(o, 0.02 + i * 0.07, 0.25, f, f * 0.98, 0.16);
    }
    _burst(o, r, 0, 0.1, 0.4, hp: 3500);
    return o;
  }

  /// Ice hit: the crack. Sharp clicks, glass ringing, a shatter tail.
  static Float64List _iceHit(math.Random r) {
    final o = Float64List(_len(0.7));
    for (var i = 0; i < 4; i++) {
      _burst(o, r, i * 0.025 + r.nextDouble() * 0.01, 0.015, 1.0 - i * 0.15, hp: 2500);
    }
    _bell(o, 0, 1850, 0.5, 0.5);
    _bell(o, 0.03, 2900, 0.3, 0.35);
    _tone(o, 0, 0.12, 400, 90, 0.4);
    for (var i = 0; i < 12; i++) {
      _burst(o, r, 0.1 + r.nextDouble() * 0.4, 0.008, 0.25, hp: 4000);
    }
    return o;
  }

  /// Ice ultimate: wind rising, a freeze chord, a huge shatter.
  static Float64List _iceUlt(math.Random r) {
    final o = Float64List(_len(2.0));
    _band(o, r, 0, 1.2, (t) => 500 + 4500 * t / 1.2, (t) => _swell(t, 1.1, 1.2) * 0.7,
        widthRatio: 0.4);
    _bell(o, 1.1, 1400, 0.6, 0.8);
    _bell(o, 1.1, 2100, 0.4, 0.8);
    for (var i = 0; i < 8; i++) {
      _burst(o, r, 1.2 + i * 0.02, 0.02, 1.0, hp: 2000);
    }
    for (var i = 0; i < 30; i++) {
      _burst(o, r, 1.25 + r.nextDouble() * 0.7, 0.01, 0.3, hp: 4200);
    }
    _tone(o, 1.2, 0.4, 300, 60, 0.7);
    return o;
  }

  // --------------------------------------------------------------- thunder

  /// Thunder cast: charging hum with electric flutter.
  static Float64List _thunderCast(math.Random r) {
    final o = Float64List(_len(0.7));
    _tone(o, 0, 0.7, 90, 320, 0.4, shape: 3, vib: 0.03, vibHz: 28);
    _tone(o, 0, 0.7, 180, 640, 0.15, shape: 2, vib: 0.02, vibHz: 41);
    _crackle(o, r, 22, 0.05, 0.68, 0.3, hp: 3000);
    return o;
  }

  /// Thunder attack: zap, sharp crack, rolling rumble.
  static Float64List _thunderAttack(math.Random r) {
    final o = Float64List(_len(1.3));
    _tone(o, 0, 0.14, 3200, 180, 0.6, shape: 3);
    _burst(o, r, 0.04, 0.07, 1.1, hp: 800);
    _burst(o, r, 0.06, 0.4, 0.7, lp: 5000);
    _rumble(o, r, 0.08, 1.2, 1.0, 220, decay: 1.0);
    _tone(o, 0.06, 0.6, 60, 35, 0.7);
    _crackle(o, r, 12, 0.0, 0.4, 0.4, hp: 3000);
    return o;
  }

  /// Thunder hit: crack and short boom.
  static Float64List _thunderHit(math.Random r) {
    final o = Float64List(_len(0.8));
    _burst(o, r, 0, 0.06, 1.2, hp: 600);
    _burst(o, r, 0, 0.25, 0.7, lp: 4000);
    _tone(o, 0, 0.5, 120, 40, 0.9);
    _rumble(o, r, 0.02, 0.75, 0.6, 250, decay: 0.8);
    _crackle(o, r, 10, 0.02, 0.3, 0.4, hp: 3500);
    return o;
  }

  /// Thunder ultimate: build-up of sparks, a double strike, a long roll.
  static Float64List _thunderUlt(math.Random r) {
    final o = Float64List(_len(2.2));
    _tone(o, 0, 1.0, 70, 500, 0.3, shape: 3, vib: 0.04, vibHz: 31);
    _crackle(o, r, 40, 0.1, 1.0, 0.35, hp: 3000);
    for (final s in [1.0, 1.28]) {
      _burst(o, r, s, 0.07, 1.2, hp: 600);
      _burst(o, r, s, 0.3, 0.7, lp: 4500);
      _tone(o, s, 0.5, 110, 38, 0.8);
    }
    _rumble(o, r, 1.0, 1.2, 1.1, 200, decay: 1.0);
    return o;
  }

  // ---------------------------------------------------------------- poison

  /// Poison cast: bubbling, a sly hiss rising.
  static Float64List _poisonCast(math.Random r) {
    final o = Float64List(_len(0.8));
    _band(o, r, 0, 0.8, (t) => 4200 + 1500 * t, (t) =>
        _swell(t, 0.5, 0.8) * (0.55 + 0.45 * math.sin(_tau * 13 * t)).abs() * 0.7,
        widthRatio: 0.6);
    for (var i = 0; i < 7; i++) {
      final f = 260.0 + r.nextDouble() * 200;
      _tone(o, 0.05 + i * 0.1, 0.08, f, f * 2.2, 0.35);
    }
    return o;
  }

  /// Poison attack: the hiss. Bright noise with a pulsing wet flutter and a
  /// bubble or two.
  static Float64List _poisonAttack(math.Random r) {
    final o = Float64List(_len(1.0));
    _band(o, r, 0, 1.0, (t) => 5200, (t) =>
        _swell(t, 0.18, 1.0) * (0.5 + 0.5 * math.sin(_tau * 17 * t + 0.4).abs()),
        widthRatio: 0.55);
    _band(o, r, 0, 1.0, (t) => 1800 - 800 * t, (t) => _swell(t, 0.3, 1.0) * 0.25);
    for (var i = 0; i < 5; i++) {
      final f = 320.0 + r.nextDouble() * 260;
      _tone(o, 0.15 + i * 0.13, 0.07, f, f * 2.0, 0.22);
    }
    return o;
  }

  /// Poison hit: a wet sizzle and a sagging bend.
  static Float64List _poisonHit(math.Random r) {
    final o = Float64List(_len(0.7));
    _tone(o, 0, 0.5, 520, 110, 0.55, vib: 0.06, vibHz: 14);
    _band(o, r, 0, 0.7, (t) => 3800, (t) => _swell(t, 0.04, 0.7) * 0.8, widthRatio: 0.5);
    _burst(o, r, 0, 0.08, 0.6, lp: 2000);
    for (var i = 0; i < 4; i++) {
      final f = 220.0 + r.nextDouble() * 150;
      _tone(o, 0.18 + i * 0.1, 0.06, f, f * 2.4, 0.25);
    }
    return o;
  }

  /// Poison ultimate: a long coiling hiss and a low snake-like glide.
  static Float64List _poisonUlt(math.Random r) {
    final o = Float64List(_len(2.0));
    _band(o, r, 0, 2.0, (t) => 3500 + 2500 * math.sin(_tau * 1.2 * t), (t) =>
        _swell(t, 0.8, 2.0) * (0.55 + 0.45 * math.sin(_tau * 9 * t).abs()),
        widthRatio: 0.5);
    _tone(o, 0, 1.8, 140, 70, 0.5, shape: 3, vib: 0.1, vibHz: 5);
    _burst(o, r, 1.0, 0.3, 0.6, lp: 2500);
    for (var i = 0; i < 12; i++) {
      final f = 200.0 + r.nextDouble() * 250;
      _tone(o, 0.2 + i * 0.14, 0.07, f, f * 2.2, 0.22);
    }
    return o;
  }

  // ------------------------------------------------------------------ moon

  static const List<double> _pent = [659.25, 783.99, 880.0, 987.77, 1174.66, 1318.5];

  /// Moon cast: three soft rising bells.
  static Float64List _moonCast(math.Random r) {
    final o = Float64List(_len(1.2));
    _bell(o, 0.0, _pent[0], 0.6, 0.9);
    _bell(o, 0.15, _pent[2], 0.55, 0.9);
    _bell(o, 0.3, _pent[4], 0.5, 0.9);
    _tone(o, 0, 1.0, 220, 330, 0.15, vib: 0.01, vibHz: 5);
    return o;
  }

  /// Moon attack: the chime. A falling shower of bells over an airy glide.
  static Float64List _moonAttack(math.Random r) {
    final o = Float64List(_len(1.4));
    for (var i = 0; i < 6; i++) {
      _bell(o, i * 0.09, _pent[5 - i], 0.55 - i * 0.04, 0.8);
    }
    _band(o, r, 0, 1.0, (t) => 2500 - 1200 * t, (t) => _swell(t, 0.2, 1.0) * 0.18,
        widthRatio: 0.5);
    _tone(o, 0, 1.2, 440, 330, 0.12, vib: 0.01, vibHz: 4);
    return o;
  }

  /// Moon hit: one low soft bell and a descending sigh.
  static Float64List _moonHit(math.Random r) {
    final o = Float64List(_len(0.9));
    _bell(o, 0, 329.63, 0.8, 0.8);
    _bell(o, 0.02, 493.88, 0.4, 0.6);
    _tone(o, 0, 0.6, 700, 200, 0.2);
    return o;
  }

  /// Moon ultimate: a full rising arpeggio and a big shimmering bell.
  static Float64List _moonUlt(math.Random r) {
    final o = Float64List(_len(2.4));
    for (var i = 0; i < _pent.length; i++) {
      _bell(o, i * 0.11, _pent[i], 0.45, 1.2);
    }
    _bell(o, 0.8, 329.63, 0.8, 1.6);
    _bell(o, 0.8, 659.25, 0.5, 1.6);
    _band(o, r, 0.2, 1.8, (t) => 2000 + 1500 * t, (t) => _swell(t, 0.7, 1.8) * 0.2,
        widthRatio: 0.5);
    _tone(o, 0.0, 2.0, 165, 247, 0.2, vib: 0.01, vibHz: 5);
    return o;
  }

  // -------------------------------------------------------------------- ui

  static Float64List _uiTap() {
    final o = Float64List(_len(0.09));
    _tone(o, 0, 0.09, 880, 760, 0.8);
    _tone(o, 0, 0.05, 1760, 1500, 0.2);
    return o;
  }

  static Float64List _uiSelect() {
    final o = Float64List(_len(0.22));
    _tone(o, 0, 0.1, 660, 660, 0.7, shape: 1);
    _tone(o, 0.07, 0.15, 990, 990, 0.7, shape: 1);
    return o;
  }

  static Float64List _uiConfirm() {
    final o = Float64List(_len(0.5));
    _tone(o, 0, 0.18, 523.25, 523.25, 0.6, shape: 1);
    _tone(o, 0.08, 0.18, 659.25, 659.25, 0.6, shape: 1);
    _tone(o, 0.16, 0.34, 783.99, 783.99, 0.7, shape: 1);
    _bell(o, 0.16, 1567.98, 0.15, 0.3);
    return o;
  }

  static Float64List _uiBack() {
    final o = Float64List(_len(0.2));
    _tone(o, 0, 0.09, 659.25, 659.25, 0.6, shape: 1);
    _tone(o, 0.07, 0.13, 440, 440, 0.6, shape: 1);
    return o;
  }

  static Float64List _uiTab(math.Random r) {
    final o = Float64List(_len(0.06));
    _burst(o, r, 0, 0.03, 0.6, hp: 1500, lp: 5000);
    _tone(o, 0, 0.05, 1200, 900, 0.5);
    return o;
  }

  static Float64List _uiError() {
    final o = Float64List(_len(0.3));
    _tone(o, 0, 0.12, 196, 190, 0.7, shape: 2);
    _tone(o, 0.13, 0.17, 165, 150, 0.7, shape: 2);
    return o;
  }

  static Float64List _uiTick() {
    final o = Float64List(_len(0.05));
    _tone(o, 0, 0.05, 1000, 1000, 0.8);
    return o;
  }

  static Float64List _uiCheer() {
    final o = Float64List(_len(0.55));
    _tone(o, 0, 0.5, 600, 1800, 0.35, shape: 1);
    _bell(o, 0.1, 1568, 0.35, 0.4);
    _bell(o, 0.2, 2093, 0.3, 0.35);
    return o;
  }

  static Float64List _uiEmote() {
    final o = Float64List(_len(0.25));
    _tone(o, 0, 0.12, 500, 900, 0.6);
    _tone(o, 0.08, 0.17, 900, 1200, 0.5);
    return o;
  }

  static Float64List _uiOpen(math.Random r) {
    final o = Float64List(_len(0.45));
    _band(o, r, 0, 0.45, (t) => 400 + 2000 * t / 0.45, (t) => _swell(t, 0.3, 0.45) * 0.6);
    _tone(o, 0.25, 0.2, 784, 784, 0.4, shape: 1);
    return o;
  }

  /// The "versus" hit when two fighters face each other.
  static Float64List _uiVs(math.Random r) {
    final o = Float64List(_len(0.9));
    _tone(o, 0, 0.5, 110, 40, 1.0);
    _burst(o, r, 0, 0.12, 0.7, lp: 3000);
    _bell(o, 0, 220, 0.5, 0.8);
    _band(o, r, 0.0, 0.5, (t) => 3000 - 2000 * t, (t) => _swell(t, 0.02, 0.5) * 0.4);
    return o;
  }

  /// A cheer lands: power goes up.
  static Float64List _uiPower() {
    final o = Float64List(_len(0.4));
    _tone(o, 0, 0.35, 330, 990, 0.5, shape: 1);
    _tone(o, 0.12, 0.28, 660, 1320, 0.3, shape: 1);
    return o;
  }

  /// The episode landed: a gold rise, then a shimmer.
  static Float64List _uiPowerUp(math.Random r) {
    final o = Float64List(_len(1.1));
    _tone(o, 0.00, 0.30, 659.25, 659.25, 0.45, shape: 2);
    _tone(o, 0.09, 0.30, 830.61, 830.61, 0.45, shape: 2);
    _tone(o, 0.18, 0.45, 987.77, 987.77, 0.50, shape: 2);
    _tone(o, 0.18, 0.45, 493.88, 493.88, 0.25, shape: 2);
    _bell(o, 0.20, 1975.5, 0.22, 0.45);
    _band(o, r, 0.20, 0.60, (t) => 5200 - 3800 * t,
        (t) => _swell(t, 0.25, 0.60) * 0.35);
    return o;
  }

  /// One countdown step: a woodblock click.
  static Float64List _uiCount(math.Random r) {
    final o = Float64List(_len(0.12));
    _tone(o, 0, 0.055, 1200, 900, 0.5, shape: 1);
    _burst(o, r, 0, 0.02, 0.25, lp: 6000);
    return o;
  }

  /// FIGHT: the countdown breaks and the round is live.
  static Float64List _uiFight(math.Random r) {
    final o = Float64List(_len(0.9));
    _tone(o, 0, 0.35, 220, 165, 0.7, shape: 3);
    _tone(o, 0, 0.35, 330, 247, 0.4, shape: 3);
    _burst(o, r, 0, 0.06, 0.6, lp: 4200);
    _bell(o, 0.02, 880, 0.3, 0.5);
    return o;
  }

  // ----------------------------------------------------------------- match

  /// Gong and a drum: the round starts.
  static Float64List _roundStart(math.Random r) {
    final o = Float64List(_len(1.8));
    _bell(o, 0, 110, 0.9, 1.7);
    _tone(o, 0, 0.3, 90, 45, 0.9);
    _burst(o, r, 0, 0.05, 0.5, lp: 3000);
    _tone(o, 0.3, 0.3, 120, 50, 0.7);
    return o;
  }

  static Float64List _roundWin() {
    final o = Float64List(_len(1.7));
    const notes = [523.25, 659.25, 783.99, 1046.5];
    for (var i = 0; i < notes.length; i++) {
      _tone(o, i * 0.13, 0.5, notes[i], notes[i], 0.5, shape: 2);
      _tone(o, i * 0.13, 0.5, notes[i] * 2, notes[i] * 2, 0.12, shape: 0);
    }
    _tone(o, 0.52, 1.0, 1046.5, 1046.5, 0.5, shape: 2, vib: 0.006, vibHz: 6);
    _tone(o, 0.52, 1.0, 784, 784, 0.35, shape: 2);
    _tone(o, 0.52, 1.0, 523.25, 523.25, 0.35, shape: 2);
    _bell(o, 0.52, 2093, 0.25, 1.2);
    return o;
  }

  static Float64List _roundLose() {
    final o = Float64List(_len(1.5));
    const notes = [392.0, 349.23, 311.13, 261.63];
    for (var i = 0; i < notes.length; i++) {
      _tone(o, i * 0.2, 0.45, notes[i], notes[i] * 0.98, 0.5, shape: 1);
    }
    _tone(o, 0.8, 0.7, 130.81, 123.47, 0.5, shape: 1);
    return o;
  }

  static Float64List _roundDraw() {
    final o = Float64List(_len(0.9));
    _tone(o, 0, 0.4, 523.25, 523.25, 0.5, shape: 1);
    _tone(o, 0.3, 0.55, 523.25, 523.25, 0.5, shape: 1);
    _tone(o, 0.3, 0.55, 392.0, 392.0, 0.3, shape: 1);
    return o;
  }

  /// The clock runs out: a short gong.
  static Float64List _roundEnd(math.Random r) {
    final o = Float64List(_len(1.2));
    _bell(o, 0, 146.83, 0.8, 1.1);
    _tone(o, 0, 0.2, 100, 50, 0.7);
    _burst(o, r, 0, 0.04, 0.4, lp: 2500);
    return o;
  }

  // --------------------------------------------------------------- ambient

  /// Seamless ambient bed, 10 s, made to loop. Drone frequencies are whole
  /// multiples of 0.1 Hz so every sine finishes whole cycles over the loop,
  /// noise is cross-faded at the seam, and events wrap around the end.
  static Float64List _ambient(math.Random r, String el) {
    const secs = 10;
    final n = kArenaRate * secs;
    final o = Float64List(n);
    void drone(double f, double amp) {
      final fz = (f * secs).round() / secs; // whole cycles
      final w = _tau * fz / kArenaRate;
      for (var i = 0; i < n; i++) {
        o[i] += math.sin(w * i) * amp;
      }
    }

    void swellLfo(double cycles, double depth) {
      // multiply the whole bed by a slow whole-cycle LFO
      final w = _tau * cycles / n;
      for (var i = 0; i < n; i++) {
        o[i] *= 1 - depth + depth * (0.5 + 0.5 * math.sin(w * i));
      }
    }

    // looped noise: generate n + x samples, cross-fade the tail into the head
    Float64List loopNoise(double fc1, double fc2, double amp) {
      final x = kArenaRate;
      final raw = Float64List(n + x);
      var s1 = 0.0;
      var s2 = 0.0;
      // warm-up so the filter is settled
      for (var i = 0; i < 4000; i++) {
        final v = r.nextDouble() * 2 - 1;
        s1 += _k(fc1) * (v - s1);
        s2 += _k(fc2) * (v - s2);
      }
      for (var i = 0; i < n + x; i++) {
        final v = r.nextDouble() * 2 - 1;
        s1 += _k(fc1) * (v - s1);
        s2 += _k(fc2) * (v - s2);
        raw[i] = (fc2 > 0 ? s1 - s2 : s1) * amp;
      }
      final out = Float64List(n);
      for (var i = 0; i < n; i++) {
        if (i < x) {
          final u = i / x;
          // equal power cross-fade of head and the extra tail
          out[i] = raw[i] * math.sin(u * math.pi / 2) +
              raw[n + i] * math.cos(u * math.pi / 2);
        } else {
          out[i] = raw[i];
        }
      }
      return out;
    }

    void addNoise(Float64List a) {
      for (var i = 0; i < n; i++) {
        o[i] += a[i];
      }
    }

    void wrapBurst(double start, double dur, double amp, double hp, double lp) {
      final s0 = _len(start);
      final m = _len(dur);
      var sh = 0.0;
      var sl = 0.0;
      for (var i = 0; i < m; i++) {
        var v = r.nextDouble() * 2 - 1;
        sl += _k(lp) * (v - sl);
        v = sl;
        sh += _k(hp) * (v - sh);
        v -= sh;
        o[(s0 + i) % n] += v * amp * math.exp(-4.6 * i / m);
      }
    }

    void wrapBell(double start, double f, double amp, double decay) {
      final s0 = _len(start);
      final m = _len(decay * 1.4);
      final w = _tau * f / kArenaRate;
      final tau = decay / 4.6;
      for (var i = 0; i < m; i++) {
        final t = i / kArenaRate;
        final a = t < 0.01 ? t / 0.01 : 1.0;
        o[(s0 + i) % n] += (math.sin(w * i) + 0.35 * math.sin(2.76 * w * i)) *
            amp * a * math.exp(-t / tau);
      }
    }

    switch (el) {
      case 'fire':
        drone(55, 0.35);
        drone(82.5, 0.2);
        addNoise(loopNoise(500, 120, 5.0));
        for (var i = 0; i < 70; i++) {
          wrapBurst(r.nextDouble() * secs, 0.012, 0.22 + r.nextDouble() * 0.2, 1500, 8000);
        }
        swellLfo(3, 0.3);
        break;
      case 'ice':
        drone(110, 0.12);
        drone(165, 0.1);
        drone(220.0, 0.06);
        addNoise(loopNoise(3500, 900, 3.5));
        for (var i = 0; i < 8; i++) {
          wrapBell(r.nextDouble() * secs, 1800.0 + r.nextDouble() * 1600, 0.09, 1.0);
        }
        swellLfo(2, 0.35);
        break;
      case 'thunder':
        drone(45, 0.4);
        drone(60, 0.25);
        addNoise(loopNoise(260, 40, 8.0));
        for (var i = 0; i < 2; i++) {
          final st = 1.5 + i * 5.0 + r.nextDouble() * 1.5;
          wrapBurst(st, 0.8, 0.5, 40, 300);
        }
        for (var i = 0; i < 14; i++) {
          wrapBurst(r.nextDouble() * secs, 0.01, 0.12, 3000, 9000);
        }
        swellLfo(4, 0.3);
        break;
      case 'poison':
        drone(73.5, 0.25);
        drone(110.5, 0.12);
        addNoise(loopNoise(5200, 2500, 3.0));
        for (var i = 0; i < 9; i++) {
          final st = r.nextDouble() * secs;
          final f = 240 + r.nextDouble() * 200;
          final m = _len(0.08);
          final s0 = _len(st);
          var ph = 0.0;
          for (var j = 0; j < m; j++) {
            ph += _tau * (f * (1 + 1.2 * j / m)) / kArenaRate;
            o[(s0 + j) % n] += math.sin(ph) * 0.18 * math.exp(-3.0 * j / m);
          }
        }
        swellLfo(5, 0.4);
        break;
      default: // moon
        drone(98.0, 0.25);
        drone(147.0, 0.15);
        drone(196.0, 0.1);
        addNoise(loopNoise(1500, 400, 1.2));
        for (var i = 0; i < 5; i++) {
          wrapBell(i * 2.0 + r.nextDouble() * 1.2, _pent[i % _pent.length], 0.14, 2.0);
        }
        swellLfo(2, 0.25);
    }
    return o;
  }
}
