import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import '../../services/media/audio_service.dart';

enum SnakeSound { turn, eat, bonusSpawn, power, slow, trap, levelUp, crush, die }

const int _sr = 22050;

/// Procedural sound: every effect is synthesised here as a WAV in memory, so
/// the game needs no audio files and no licence. Any audio failure is swallowed:
/// the game must never crash or stall because of sound.
class SnakeSfx {
  SnakeSfx._();
  static final SnakeSfx instance = SnakeSfx._();

  final Map<SnakeSound, AudioPlayer> _players = {};
  bool _ready = false;
  bool _loading = false;

  /// Follows the app-wide sound-effects switch and volume (AudioService), so
  /// the user's existing settings apply. The world background music keeps
  /// playing underneath; this class adds no music of its own.
  bool get _allowed {
    final a = AudioService.instance;
    return a == null || (!a.sfxMuted && a.sfxVolume > 0);
  }

  double get _vol => (AudioService.instance?.sfxVolume ?? 0.7).clamp(0.0, 1.0);

  /// True under `flutter test`, where there is no audio platform behind
  /// just_audio: building a player there throws MissingPluginException outside
  /// the await, so the game stays silent in tests instead.
  static bool get _noPlatform {
    if (kIsWeb) return false;
    try {
      return Platform.environment['FLUTTER_TEST'] == 'true';
    } catch (_) {
      return false;
    }
  }

  Future<void> init() async {
    if (_noPlatform || _ready || _loading) return;
    _loading = true;
    final g = ++_gen;
    try {
      for (final s in SnakeSound.values) {
        final p = AudioPlayer();
        // dispose() ran while we were building: drop what we made.
        if (g != _gen) {
          await p.dispose();
          return;
        }
        await p.setAudioSource(_WavSource(_wav(_synth(s))));
        // dispose() can run inside that await: drop this player rather than
        // leaking one ExoPlayer per Snake screen closed during load.
        if (g != _gen) {
          await p.dispose();
          return;
        }
        _players[s] = p;
      }
      _ready = true;
    } catch (_) {
      // silent fallback
    } finally {
      _loading = false;
    }
  }

  void play(SnakeSound s) {
    if (!_ready || !_allowed) return;
    final p = _players[s];
    if (p == null) return;
    try {
      p.setVolume((s == SnakeSound.turn ? 0.3 : 1.0) * _vol);
      p.seek(Duration.zero);
      p.play();
    } catch (_) {}
  }

  int _gen = 0;

  Future<void> dispose() async {
    _gen++;
    for (final p in _players.values) {
      try {
        await p.dispose();
      } catch (_) {}
    }
    _players.clear();
    _ready = false;
  }
}

// The just_audio streaming API is flagged experimental. It is the only way to
// play the synthesised WAV bytes without writing a file, and the surface used
// here is the plain request/response pair.
// ignore: experimental_member_use
class _WavSource extends StreamAudioSource {
  _WavSource(this.bytes);
  final Uint8List bytes;
  @override
  // ignore: experimental_member_use
  Future<StreamAudioResponse> request([int? start, int? end]) async {
    final s = start ?? 0;
    final e = end ?? bytes.length;
    // ignore: experimental_member_use
    return StreamAudioResponse(
      sourceLength: bytes.length,
      contentLength: e - s,
      offset: s,
      stream: Stream.value(bytes.sublist(s, e)),
      contentType: 'audio/wav',
    );
  }
}

Uint8List _wav(List<double> samples) {
  final n = samples.length;
  final b = ByteData(44 + n * 2);
  void s(int o, String t) {
    for (var i = 0; i < t.length; i++) {
      b.setUint8(o + i, t.codeUnitAt(i));
    }
  }

  s(0, 'RIFF');
  b.setUint32(4, 36 + n * 2, Endian.little);
  s(8, 'WAVE');
  s(12, 'fmt ');
  b.setUint32(16, 16, Endian.little);
  b.setUint16(20, 1, Endian.little);
  b.setUint16(22, 1, Endian.little);
  b.setUint32(24, _sr, Endian.little);
  b.setUint32(28, _sr * 2, Endian.little);
  b.setUint16(32, 2, Endian.little);
  b.setUint16(34, 16, Endian.little);
  s(36, 'data');
  b.setUint32(40, n * 2, Endian.little);
  for (var i = 0; i < n; i++) {
    b.setInt16(44 + i * 2, (samples[i].clamp(-1.0, 1.0) * 32000).round(), Endian.little);
  }
  return b.buffer.asUint8List();
}

// ---- synthesis helpers ----

List<double> _buf(double sec) => List<double>.filled((sec * _sr).round(), 0.0);

/// Adds a tone with a pitch glide f0 -> f1, soft attack and exponential decay.
void _tone(List<double> out, double start, double dur, double f0, double f1, double vol,
    {int wave = 0, double decay = 4.0}) {
  final i0 = (start * _sr).round();
  final n = (dur * _sr).round();
  var phase = 0.0;
  for (var i = 0; i < n && i0 + i < out.length; i++) {
    final t = i / n;
    final f = f0 + (f1 - f0) * t;
    phase += 2 * math.pi * f / _sr;
    double v;
    switch (wave) {
      case 1: // square-ish buzz
        v = math.sin(phase) > 0 ? 1.0 : -1.0;
        v *= 0.6;
        break;
      case 2: // saw
        v = ((phase / (2 * math.pi)) % 1.0) * 2 - 1;
        v *= 0.7;
        break;
      default:
        v = math.sin(phase) + 0.25 * math.sin(phase * 2) + 0.1 * math.sin(phase * 3);
    }
    final att = math.min(1.0, i / (_sr * 0.004));
    final env = att * math.exp(-decay * t);
    out[i0 + i] += v * env * vol;
  }
}

void _noise(List<double> out, double start, double dur, double vol, {double decay = 6.0}) {
  final r = math.Random(7);
  final i0 = (start * _sr).round();
  final n = (dur * _sr).round();
  var lp = 0.0;
  for (var i = 0; i < n && i0 + i < out.length; i++) {
    final t = i / n;
    lp += (r.nextDouble() * 2 - 1 - lp) * 0.35; // dull the hiss
    out[i0 + i] += lp * math.exp(-decay * t) * vol;
  }
}

double _hz(int semitonesFromA4) => 440.0 * math.pow(2, semitonesFromA4 / 12.0).toDouble();

List<double> _synth(SnakeSound s) {
  switch (s) {
    case SnakeSound.turn: {
      final o = _buf(0.04);
      _tone(o, 0, 0.04, 900, 700, 0.5, decay: 8);
      return o;
    }
    case SnakeSound.eat: { // bright two-note "ding"
      final o = _buf(0.34);
      _tone(o, 0, 0.18, _hz(3), _hz(3), 0.5, decay: 5);
      _tone(o, 0.07, 0.26, _hz(10), _hz(10), 0.5, decay: 6);
      return o;
    }
    case SnakeSound.bonusSpawn: { // sparkle arpeggio, rising
      final o = _buf(0.5);
      for (var i = 0; i < 5; i++) {
        _tone(o, i * 0.07, 0.2, _hz(5 + i * 4), _hz(5 + i * 4), 0.35, decay: 6);
      }
      return o;
    }
    case SnakeSound.power: { // rising sweep + chord
      final o = _buf(0.8);
      _tone(o, 0, 0.5, 220, 880, 0.35, wave: 2, decay: 2.5);
      _tone(o, 0.3, 0.5, _hz(0), _hz(0), 0.3, decay: 3);
      _tone(o, 0.3, 0.5, _hz(4), _hz(4), 0.3, decay: 3);
      _tone(o, 0.3, 0.5, _hz(7), _hz(7), 0.3, decay: 3);
      return o;
    }
    case SnakeSound.slow: { // soft descending bloop
      final o = _buf(0.6);
      _tone(o, 0, 0.5, 700, 180, 0.55, decay: 3.5);
      _tone(o, 0.12, 0.4, 520, 140, 0.3, decay: 4);
      return o;
    }
    case SnakeSound.trap: { // nasty warble
      final o = _buf(0.7);
      _tone(o, 0, 0.35, 330, 110, 0.4, wave: 1, decay: 2.5);
      _tone(o, 0.18, 0.4, 247, 80, 0.4, wave: 1, decay: 2.5);
      _noise(o, 0, 0.2, 0.25);
      return o;
    }
    case SnakeSound.levelUp: { // major arpeggio fanfare
      final o = _buf(0.9);
      const notes = [0, 4, 7, 12];
      for (var i = 0; i < notes.length; i++) {
        _tone(o, i * 0.11, 0.45, _hz(notes[i]), _hz(notes[i]), 0.4, decay: 3.5);
      }
      _tone(o, 0.44, 0.45, _hz(16), _hz(16), 0.4, decay: 3);
      return o;
    }
    case SnakeSound.crush: { // stone smash
      final o = _buf(0.35);
      _noise(o, 0, 0.3, 0.9, decay: 5);
      _tone(o, 0, 0.25, 140, 50, 0.7, decay: 5);
      return o;
    }
    case SnakeSound.die: { // sad descending + thud
      final o = _buf(0.9);
      _tone(o, 0, 0.7, 440, 90, 0.5, wave: 2, decay: 2.5);
      _noise(o, 0, 0.25, 0.5);
      _tone(o, 0.05, 0.3, 90, 40, 0.8, decay: 4);
      return o;
    }
  }
}
