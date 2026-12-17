import 'package:flutter/widgets.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../character/character_service.dart';

/// Smart music + UI sound effects for Classic and every world.
/// Music fades out while a video plays, fades in while browsing, pauses when
/// the app is in the background. Light on low-end phones: one music player,
/// one small SFX pool, files decoded on demand. All audio is CC0, see
/// assets/audio/LICENSES.md. Every call is safe when audio is unavailable.
class AudioService extends ChangeNotifier with WidgetsBindingObserver {
  AudioService([this._chars]) {
    instance = this;
    WidgetsBinding.instance.addObserver(this);
    _chars?.addListener(_onWorld);
    _load();
  }

  final CharacterService? _chars;

  /// Latest service, so screens outside the provider tree (splash) can use it.
  static AudioService? instance;

  /// The intro video owns the speakers: no music until the splash is done.
  bool _splashHold = true;
  void releaseSplash() {
    if (!_splashHold) return;
    _splashHold = false;
    notifyListeners();
    _onWorld(force: true);
  }

  /// Pure policy, unit-tested: music may play only when nothing else owns audio.
  static bool musicAllowed({
    required bool muted,
    required bool inPlayer,
    required bool background,
    required bool splash,
    required double volume,
  }) =>
      !muted && !inPlayer && !background && !splash && volume > 0;

  Future<void>? _switching;
  bool _again = false;

  /// Music file per world id. Placeholder routing until more verified tracks exist.
  static const Map<String, String> worldTrack = {
    'classic': 'assets/audio/music/theme_calm.ogg',
    'huoling': 'assets/audio/music/theme_fire.ogg',
    'blaze': 'assets/audio/music/theme_fire.ogg',
    'jinlei': 'assets/audio/music/theme_fire.ogg',
    'thunder': 'assets/audio/music/theme_fire.ogg',
    'shenyue': 'assets/audio/music/theme_calm.ogg',
    'luna': 'assets/audio/music/theme_calm.ogg',
    'fengyu': 'assets/audio/music/theme_calm.ogg',
    'viper': 'assets/audio/music/theme_calm.ogg',
    'xuelian': 'assets/audio/music/theme_calm.ogg',
    'frost': 'assets/audio/music/theme_calm.ogg',
  };
  /// Same two CC0 tracks, shaped per world (speed) so each mode sounds
  /// different until more verified tracks are added.
  static const Map<String, double> worldSpeed = {
    'classic': 1.0, 'huoling': 1.0, 'jinlei': 1.12, 'shenyue': 0.9,
    'fengyu': 1.06, 'xuelian': 0.82,
    'blaze': 1.0, 'thunder': 1.12, 'luna': 0.9, 'viper': 1.06, 'frost': 0.82,
  };
  static const Map<String, String> sfxFile = {
    'tap': 'assets/audio/sfx/tap.ogg',
    'tab': 'assets/audio/sfx/tab.ogg',
    'equip': 'assets/audio/sfx/equip.ogg',
    'levelup': 'assets/audio/sfx/levelup.ogg',
    'success': 'assets/audio/sfx/success.ogg',
    'error': 'assets/audio/sfx/error.ogg',
    'open': 'assets/audio/sfx/open.ogg',
    'wx_rain': 'assets/audio/sfx/wx_rain.ogg',
    'wx_storm': 'assets/audio/sfx/wx_storm.ogg',
    'wx_thunder': 'assets/audio/sfx/wx_thunder.ogg',
    'wx_wind': 'assets/audio/sfx/wx_wind.ogg',
    'wx_snow': 'assets/audio/sfx/wx_snow.ogg',
    'wx_petals': 'assets/audio/sfx/wx_petals.ogg',
    'wx_fire': 'assets/audio/sfx/wx_fire.ogg',
    // Match-3 game SFX (synthesised in-house, no licence burden)
    'm3_swap': 'assets/audio/sfx/m3_swap.wav',
    'm3_reject': 'assets/audio/sfx/m3_reject.wav',
    'm3_pop1': 'assets/audio/sfx/m3_pop1.wav',
    'm3_pop2': 'assets/audio/sfx/m3_pop2.wav',
    'm3_pop3': 'assets/audio/sfx/m3_pop3.wav',
    'm3_cascade': 'assets/audio/sfx/m3_cascade.wav',
    'm3_special': 'assets/audio/sfx/m3_special.wav',
    'm3_line': 'assets/audio/sfx/m3_line.wav',
    'm3_bomb': 'assets/audio/sfx/m3_bomb.wav',
    'm3_rainbow': 'assets/audio/sfx/m3_rainbow.wav',
    'm3_shuffle': 'assets/audio/sfx/m3_shuffle.wav',
    'm3_warn': 'assets/audio/sfx/m3_warn.wav',
    'm3_win': 'assets/audio/sfx/m3_win.wav',
    'm3_over': 'assets/audio/sfx/m3_over.wav',
    'm3_coin': 'assets/audio/sfx/m3_coin.wav',
  };

  /// Dashboard-controlled track URLs per world id (incl. 'classic'). Empty
  /// until the backend config provides them; bundled tracks are the fallback.
  Map<String, String> remoteTracks = {};

  Future<void> setRemoteTracks(Map<String, String> m) async {
    remoteTracks = Map.of(m);
    _track = null; // force reload on next world check
    await _onWorld();
  }

  AudioPlayer? _music;
  final List<AudioPlayer> _sfx = [];
  int _sfxNext = 0;
  String? _track;
  bool _inPlayer = false;
  bool get inPlayer => _inPlayer;
  bool get splashHolding => _splashHold;
  bool _background = false;
  double musicVolume = 0.35;
  double sfxVolume = 0.7;
  bool musicMuted = false;
  bool sfxMuted = false;
  int _fadeToken = 0;

  Future<void> _load() async {
    try {
      final p = await SharedPreferences.getInstance();
      musicVolume = p.getDouble('aud_music_vol') ?? musicVolume;
      sfxVolume = p.getDouble('aud_sfx_vol') ?? sfxVolume;
      musicMuted = p.getBool('aud_music_mute') ?? false;
      sfxMuted = p.getBool('aud_sfx_mute') ?? false;
    } catch (_) {}
    notifyListeners();
    _onWorld();
  }

  Future<void> _save() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setDouble('aud_music_vol', musicVolume);
      await p.setDouble('aud_sfx_vol', sfxVolume);
      await p.setBool('aud_music_mute', musicMuted);
      await p.setBool('aud_sfx_mute', sfxMuted);
    } catch (_) {}
  }

  String get _worldId => _chars?.isClassic ?? true
      ? 'classic'
      : (_chars?.current?.id ?? 'classic');

  bool get _shouldPlay => musicAllowed(
      muted: musicMuted,
      inPlayer: _inPlayer,
      background: _background,
      splash: _splashHold,
      volume: musicVolume);

  /// Switches are serialized so two tracks can never start at once: a
  /// request that arrives mid-switch is re-run once the current one ends.
  Future<void> _onWorld({bool force = false}) async {
    if (force) _track = null;
    if (_switching != null) {
      _again = true;
      return _switching;
    }
    do {
      _again = false;
      _switching = _doSwitch();
      await _switching;
      _switching = null;
    } while (_again);
  }

  Future<void> _doSwitch() async {
    final remote = remoteTracks[_worldId];
    final track = (remote != null && remote.startsWith('http'))
        ? remote
        : (worldTrack[_worldId] ?? worldTrack['classic']!);
    if (track == _track) return;
    _track = track;
    try {
      _music ??= AudioPlayer();
      await _fade(0, 350);
      if (track.startsWith('http')) {
        try {
          await _music!.setUrl(track);
        } catch (_) {
          await _music!.setAsset(worldTrack[_worldId] ?? worldTrack['classic']!);
        }
      } else {
        await _music!.setAsset(track);
      }
      await _music!.setLoopMode(LoopMode.all);
      try {
        await _music!.setSpeed(worldSpeed[_worldId] ?? 1.0);
      } catch (_) {}
      await _music!.setVolume(0);
      if (_shouldPlay) {
        _music!.play();
        await _fade(musicVolume, 900);
      }
    } catch (_) {}
  }

  Future<void> _fade(double to, int ms) async {
    final m = _music;
    if (m == null) return;
    final token = ++_fadeToken;
    final from = m.volume;
    const steps = 12;
    for (var i = 1; i <= steps; i++) {
      if (token != _fadeToken) return;
      await Future.delayed(Duration(milliseconds: ms ~/ steps));
      try {
        await m.setVolume(from + (to - from) * i / steps);
      } catch (_) {}
    }
  }

  /// Call when the video player screen opens: music fades out and pauses.
  Future<void> enterPlayer() async {
    _inPlayer = true;
    notifyListeners();
    await _fade(0, 500);
    if (_inPlayer) {
      try {
        await _music?.pause();
      } catch (_) {}
    }
  }

  /// Call when the player closes: music fades back in.
  Future<void> exitPlayer() async {
    _inPlayer = false;
    notifyListeners();
    if (!_shouldPlay || _music == null) return;
    try {
      _music!.play();
    } catch (_) {}
    await _fade(musicVolume, 900);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final bg = state != AppLifecycleState.resumed;
    if (bg == _background) return;
    _background = bg;
    if (bg) {
      _fadeToken++;
      _music?.pause();
    } else if (_shouldPlay) {
      _music?.setVolume(musicVolume);
      _music?.play();
    }
  }

  Future<void> sfx(String name) async {
    if (sfxMuted || sfxVolume <= 0) return;
    final file = sfxFile[name];
    if (file == null) return;
    try {
      if (_sfx.length < 3) _sfx.add(AudioPlayer());
      final pl = _sfx[_sfxNext++ % _sfx.length];
      await pl.setAsset(file);
      await pl.setVolume(sfxVolume);
      pl.play();
    } catch (_) {}
  }

  AudioPlayer? _amb;

  /// Long ambient sound (weather) on its own player so a tap sound can never
  /// cut it. Follows the sound-effects switch and volume.
  Future<void> ambient(String name) async {
    if (sfxMuted || sfxVolume <= 0) return;
    final file = sfxFile[name];
    if (file == null) return;
    try {
      _amb ??= AudioPlayer();
      await _amb!.setAsset(file);
      await _amb!.setVolume((sfxVolume * 0.9).clamp(0.0, 1.0));
      _amb!.play();
    } catch (_) {}
  }

  /// Stops the weather ambient early (event ended or calm mode turned on).
  Future<void> stopAmbient() async {
    try {
      await _amb?.stop();
    } catch (_) {}
  }

  Future<void> setMusicVolume(double v) async {
    musicVolume = v.clamp(0.0, 1.0);
    if (_shouldPlay) await _music?.setVolume(musicVolume);
    notifyListeners();
    await _save();
  }

  Future<void> setSfxVolume(double v) async {
    sfxVolume = v.clamp(0.0, 1.0);
    notifyListeners();
    await _save();
  }

  Future<void> setMusicMuted(bool m) async {
    musicMuted = m;
    if (m) {
      await _music?.pause();
    } else if (_shouldPlay) {
      await _music?.setVolume(musicVolume);
      _music?.play();
    }
    notifyListeners();
    await _save();
  }

  Future<void> setSfxMuted(bool m) async {
    sfxMuted = m;
    notifyListeners();
    await _save();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _chars?.removeListener(_onWorld);
    _music?.dispose();
    for (final s in _sfx) {
      s.dispose();
    }
    super.dispose();
  }
}
