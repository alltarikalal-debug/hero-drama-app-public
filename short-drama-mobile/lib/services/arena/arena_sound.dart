import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../media/audio_service.dart';
import 'arena_synth.dart';

/// Top-level so it can run in an isolate through [compute].
Uint8List _renderWav(String id) => ArenaSynth.render(id);

/// A WAV held in memory, fed to just_audio without any file or asset.
// ignore: experimental_member_use
class _WavSource extends StreamAudioSource {
  _WavSource(this.bytes) : super(tag: 'arena-sound');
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

/// All Arena sound: per-character effects (fire whoosh, ice crack, thunder,
/// poison hiss, moon chime), UI sounds, round start / win / lose / draw and an
/// ambient loop per element. Every sound is synthesised in code by
/// [ArenaSynth] (no assets), cached after the first use, and played through
/// a small pool of just_audio players.
///
/// One mute switch for the whole Arena ([muted], saved on the device). The
/// app-wide sound-effects switch and volume in [AudioService] are respected
/// too. Every call is safe when audio is unavailable: it never throws.
class ArenaSound extends ChangeNotifier with WidgetsBindingObserver {
  ArenaSound._();

  static final ArenaSound instance = ArenaSound._();

  static const _prefKey = 'arena_sound_muted';
  static const int _poolMax = 6;

  bool _muted = false;
  bool get muted => _muted;
  bool _loaded = false;
  Future<void>? _loading;

  /// Loads the saved mute switch. Safe to call many times.
  Future<void> init() {
    return _loading ??= _doInit();
  }

  Future<void> _doInit() async {
    try {
      final p = await SharedPreferences.getInstance();
      _muted = p.getBool(_prefKey) ?? false;
    } catch (_) {}
    if (!_loaded) {
      _loaded = true;
      try {
        WidgetsBinding.instance.addObserver(this);
      } catch (_) {}
    }
    notifyListeners();
  }

  /// True under `flutter test`, where just_audio has no platform behind it:
  /// building a player there throws MissingPluginException outside the await.
  static bool get _noPlatform {
    if (kIsWeb) return false;
    try {
      return Platform.environment['FLUTTER_TEST'] == 'true';
    } catch (_) {
      return false;
    }
  }

  bool get _enabled {
    if (_noPlatform) return false;
    if (_muted) return false;
    final a = AudioService.instance;
    if (a != null && (a.sfxMuted || a.sfxVolume <= 0)) return false;
    return true;
  }

  double get _sfxScale {
    final v = AudioService.instance?.sfxVolume ?? 0.7;
    return (v / 0.7).clamp(0.2, 1.3);
  }

  Future<void> setMuted(bool m) async {
    if (_muted == m) return;
    _muted = m;
    notifyListeners();
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool(_prefKey, m);
    } catch (_) {}
    if (m) {
      await _haltAmbient();
    } else {
      await _syncAmbient();
    }
  }

  Future<void> toggleMute() => setMuted(!_muted);

  // ------------------------------------------------------------- rendering

  final Map<String, Future<Uint8List>> _bytes = {};

  Future<Uint8List> _get(String id) {
    return _bytes.putIfAbsent(id, () async {
      try {
        return await compute(_renderWav, id);
      } catch (_) {
        return ArenaSynth.render(id);
      }
    });
  }

  /// Renders the sounds a screen is about to need, in the background, so the
  /// first hit does not wait for synthesis.
  Future<void> warm(String? charId, {bool match = false}) async {
    // Nothing to warm in tests (no platform, and compute() would spin an
    // isolate) and nothing to warm while muted.
    if (_noPlatform || _muted) return;
    final el = ArenaSynth.elementOf(charId);
    final ids = <String>[
      'ui_tap', 'ui_select', 'ui_confirm', 'ui_tab', 'ui_back',
      '${el}_attack', '${el}_hit',
      if (match) ...[
        'ui_vs', 'round_start', 'round_win', 'round_lose', 'ui_cheer',
        'ui_powerup', 'ui_count', 'ui_fight',
        '${el}_cast', '${el}_ult',
      ],
    ];
    for (final id in ids) {
      try {
        await _get(id);
      } catch (_) {}
    }
  }

  // --------------------------------------------------------------- playing

  final List<AudioPlayer> _pool = [];
  final List<String?> _held = [];
  int _rr = 0;
  final Map<String, int> _lastAt = {};

  static bool _busy(AudioPlayer p) =>
      p.playing &&
      p.processingState != ProcessingState.completed &&
      p.processingState != ProcessingState.idle;

  /// Plays sound [id] once. [volume] 0..1 relative to the normal level.
  Future<void> play(String id, {double volume = 1.0}) async {
    if (!_enabled) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    final last = _lastAt[id] ?? 0;
    if (now - last < 45) return; // double taps do not stack
    _lastAt[id] = now;
    try {
      final bytes = await _get(id);
      if (!_enabled) return;
      var idx = -1;
      for (var i = 0; i < _pool.length; i++) {
        if (_held[i] == id && !_busy(_pool[i])) {
          idx = i;
          break;
        }
      }
      if (idx < 0) {
        for (var i = 0; i < _pool.length; i++) {
          if (!_busy(_pool[i])) {
            idx = i;
            break;
          }
        }
      }
      if (idx < 0 && _pool.length < _poolMax) {
        _pool.add(AudioPlayer());
        _held.add(null);
        idx = _pool.length - 1;
      }
      if (idx < 0) idx = _rr++ % _pool.length;
      final p = _pool[idx];
      final vol = (0.9 * volume * _sfxScale).clamp(0.0, 1.0);
      if (_held[idx] == id) {
        await p.seek(Duration.zero);
      } else {
        _held[idx] = id;
        await p.setAudioSource(_WavSource(bytes));
      }
      await p.setVolume(vol);
      unawaited(p.play());
    } catch (_) {
      // Audio is optional. A failure here must never reach the screen.
    }
  }

  // UI sounds (quiet, they sit under the character effects).
  void tap() => play('ui_tap', volume: 0.55);
  void select() => play('ui_select', volume: 0.6);
  void confirm() => play('ui_confirm', volume: 0.7);
  void back() => play('ui_back', volume: 0.5);
  void tab() => play('ui_tab', volume: 0.5);
  void error() => play('ui_error', volume: 0.6);
  void tick() => play('ui_tick', volume: 0.4);
  void cheer() => play('ui_cheer', volume: 0.8);
  void emote() => play('ui_emote', volume: 0.6);
  void open() => play('ui_open', volume: 0.6);
  void versus() => play('ui_vs', volume: 0.9);
  void power() => play('ui_power', volume: 0.7);

  /// The viewer came back from an episode and the power bar rose.
  void powerUp() => play('ui_powerup', volume: 0.95);

  /// One step of the round countdown.
  void countTick() => play('ui_count', volume: 0.55);

  /// The countdown breaks: the round is live.
  void fight() => play('ui_fight', volume: 0.9);

  // Round.
  void roundStart() => play('round_start');
  void roundEnd() => play('round_end', volume: 0.9);
  void win() => play('round_win');
  void lose() => play('round_lose');
  void draw() => play('round_draw');

  /// Character effects. [charId] is the pack character id (blaze, frost,
  /// thunder, viper, luna, or the pinyin ids).
  void cast(String? charId) => play('${ArenaSynth.elementOf(charId)}_cast');
  void attack(String? charId) => play('${ArenaSynth.elementOf(charId)}_attack');
  void hit(String? charId) => play('${ArenaSynth.elementOf(charId)}_hit');
  void ultimate(String? charId) => play('${ArenaSynth.elementOf(charId)}_ult');

  // --------------------------------------------------------------- ambient

  AudioPlayer? _amb;
  String? _ambPlaying;
  String? _ambWanted;
  int _ambRefs = 0;
  Timer? _ambStop;
  Future<void>? _ambBusy;

  /// A screen asks for the ambient bed of [charId]'s element. Counted: the
  /// loop stops when the last screen that asked has left (with a short grace
  /// so moving between two Arena screens does not cut it).
  void ambientEnter(String? charId) {
    _ambRefs++;
    _ambStop?.cancel();
    _ambWanted = 'amb_${ArenaSynth.elementOf(charId)}';
    unawaited(_syncAmbient());
  }

  /// Test seam: how many screens currently hold the ambient bed.
  @visibleForTesting
  int get ambientRefs => _ambRefs;

  /// Set while the episode player is open. A layer over the ref count: the hub,
  /// the lobby and the match each hold a ref, so a single leave cannot silence
  /// the bed.
  int _playerSilence = 0;

  /// Test seam: is the bed silenced for the player?
  @visibleForTesting
  int get playerSilence => _playerSilence;

  /// Test seam: the bed the screens still want while the layer is up.
  @visibleForTesting
  String? get ambientWanted => _ambWanted;

  /// The episode player is opening: stop the bed now and keep it off until
  /// [playerSilenceLeave]. The screens' wanted bed is left alone, so it comes
  /// back when the player closes.
  void playerSilenceEnter() {
    _playerSilence++;
    _ambStop?.cancel();
    unawaited(_haltAmbient());
  }

  void playerSilenceLeave() {
    if (_playerSilence > 0) _playerSilence--;
    if (_playerSilence == 0) unawaited(_syncAmbient());
  }

  void ambientLeave() {
    if (_ambRefs > 0) _ambRefs--;
    if (_ambRefs > 0) return;
    _ambStop?.cancel();
    // No audio platform in tests: leaving a 600 ms timer behind would trip
    // the test binding's pending-timer check.
    if (_noPlatform) return;
    _ambStop = Timer(const Duration(milliseconds: 600), () {
      if (_ambRefs > 0) return;
      _ambWanted = null;
      unawaited(_haltAmbient());
    });
  }

  Future<void> _syncAmbient() {
    // serialise: one change at a time
    final prev = _ambBusy ?? Future<void>.value();
    final next = prev.then((_) => _doSyncAmbient());
    _ambBusy = next.catchError((_) {});
    return _ambBusy!;
  }

  Future<void> _doSyncAmbient() async {
    // The episode player owns the audio while it is open: no bed at all,
    // whatever the screen ref count says.
    final want = _playerSilence > 0 ? null : _ambWanted;
    if (want == null || !_enabled) {
      if (_ambPlaying != null) await _stopAmb();
      return;
    }
    try {
      if (_ambPlaying == want && (_amb?.playing ?? false)) return;
      final bytes = await _get(want);
      if (_ambWanted != want || _playerSilence > 0 || !_enabled) return;
      _amb ??= AudioPlayer();
      await _amb!.setAudioSource(_WavSource(bytes));
      await _amb!.setLoopMode(LoopMode.one);
      await _amb!.setVolume((0.22 * _sfxScale).clamp(0.0, 0.5));
      _ambPlaying = want;
      unawaited(_amb!.play());
    } catch (_) {
      _ambPlaying = null;
    }
  }

  Future<void> _stopAmb() async {
    try {
      await _amb?.stop();
    } catch (_) {}
    _ambPlaying = null;
  }

  Future<void> _haltAmbient() async {
    final prev = _ambBusy ?? Future<void>.value();
    _ambBusy = prev.then((_) => _stopAmb()).catchError((_) {});
    await _ambBusy;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final p = _amb;
    if (p == null) return;
    if (state == AppLifecycleState.resumed) {
      if (_ambWanted != null && _enabled && _ambPlaying != null) {
        unawaited(p.play());
      }
    } else {
      unawaited(p.pause());
    }
  }

  /// Stops everything and frees the players (tests, sign-out).
  Future<void> shutdown() async {
    _ambStop?.cancel();
    _ambRefs = 0;
    _ambWanted = null;
    await _haltAmbient();
    for (final p in _pool) {
      try {
        await p.dispose();
      } catch (_) {}
    }
    _pool.clear();
    _held.clear();
    try {
      await _amb?.dispose();
    } catch (_) {}
    _amb = null;
  }
}

/// Mix into the State of an Arena screen: loads the mute switch, starts the
/// element ambient for [soundCharId] and releases it on dispose.
mixin ArenaSoundState<T extends StatefulWidget> on State<T> {
  /// Character whose element sets the ambient bed. Null: the gentle moon bed.
  String? get soundCharId => null;

  bool _ambJoined = false;

  @override
  void initState() {
    super.initState();
    unawaited(ArenaSound.instance.init().then((_) {
      if (!mounted) return;
      _ambJoined = true;
      ArenaSound.instance.ambientEnter(soundCharId);
      unawaited(ArenaSound.instance.warm(soundCharId));
    }));
  }

  @override
  void dispose() {
    if (_ambJoined) ArenaSound.instance.ambientLeave();
    super.dispose();
  }
}

/// The reward for watching, as a moment instead of a number that quietly
/// changes. The match screen arms it before it re-reads the watch counters;
/// the FX engine consumes it on the first rise in power. One shot, and it
/// expires, so a return that earns nothing cannot fire later.
class ArenaPowerMoment {
  ArenaPowerMoment._();

  static const Duration _window = Duration(seconds: 20);
  static DateTime? _armedAt;

  /// Armed by the match screen immediately before it re-reads the counters.
  static void arm() => _armedAt = DateTime.now();

  /// True once per [arm], inside the window. Plays the gold rise when it
  /// fires, so the caller only has to draw it.
  static bool fire() {
    final at = _armedAt;
    if (at == null) return false;
    _armedAt = null;
    if (DateTime.now().difference(at) > _window) return false;
    ArenaSound.instance.powerUp();
    return true;
  }

  /// Test seam: is a moment armed right now?
  @visibleForTesting
  static bool get armed => _armedAt != null;
}
