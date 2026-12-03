import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/hero_config.dart';
import '../widgets/weather_overlay.dart';
import 'audio_service.dart';

enum WxKind { rain, storm, clouds, snow, petals, sparks }

class WeatherEvent {
  WeatherEvent(this.kind, this.duration, this.id);
  final WxKind kind;
  final Duration duration;
  final int id;
}

/// Surprise weather on browse screens only: appears suddenly with sound,
/// plays a few seconds, fades out. Never over the video player, never over
/// dialogs or the paywall. Each world has its own weather. The companion
/// reacts (see WeatherLayer). Everything is local and free.
class WeatherService extends ChangeNotifier {
  WeatherService._();
  static final WeatherService instance = WeatherService._();

  @visibleForTesting
  factory WeatherService.forTest() = WeatherService._;

  /// Weather per world id. Classic gets the gentle ones only.
  static const Map<String, List<WxKind>> byWorld = {
    'classic': [WxKind.rain, WxKind.clouds],
    'huoling': [WxKind.sparks, WxKind.storm],
    'blaze': [WxKind.sparks, WxKind.storm],
    'jinlei': [WxKind.storm, WxKind.sparks],
    'thunder': [WxKind.storm, WxKind.sparks],
    'shenyue': [WxKind.clouds, WxKind.rain],
    'luna': [WxKind.clouds, WxKind.rain],
    'fengyu': [WxKind.petals, WxKind.rain],
    'viper': [WxKind.petals, WxKind.rain],
    'xuelian': [WxKind.snow, WxKind.clouds],
    'frost': [WxKind.snow, WxKind.clouds],
  };

  static const Map<WxKind, String?> sound = {
    WxKind.rain: 'wx_rain',
    WxKind.storm: 'wx_storm',
    WxKind.clouds: 'wx_wind',
    WxKind.snow: 'wx_snow',
    WxKind.petals: 'wx_petals',
    WxKind.sparks: 'wx_fire',
  };

  static const Map<WxKind, String> label = {
    WxKind.rain: 'Rain',
    WxKind.storm: 'Thunderstorm',
    WxKind.clouds: 'Clouds',
    WxKind.snow: 'Snow',
    WxKind.petals: 'Petals',
    WxKind.sparks: 'Sparks',
  };

  /// Pure rule, unit-tested: may an event start now?
  static bool canFire({
    required bool enabled,
    required bool remoteOn,
    required bool blocked,
    required bool eventActive,
    required Duration sinceLast,
    required Duration gap,
  }) =>
      enabled && remoteOn && !blocked && !eventActive && sinceLast >= gap;

  /// Gap between events for a frequency level (1 rare, 2 normal, 3 often).
  /// Normal is the owner's number: about ten seconds of clear sky, then the
  /// next event, so browsing keeps showing weather instead of one burst.
  static Duration gapFor(int freq, math.Random r) {
    final base = switch (freq) { 1 => 25, 3 => 7, _ => 10 };
    return Duration(seconds: base + r.nextInt(base ~/ 2 + 1));
  }

  bool enabled = true;

  /// Calm mode: ambient sound only, no animation, no character reaction.
  bool calm = false;
  int frequency = 2;
  bool remoteOn = true;
  WeatherEvent? current;

  /// Set by screens/observers that must stay clear (player, shorts, dialogs).
  bool shortsActive = false;
  int popupDepth = 0;
  String? topRouteName;
  String Function() worldId = () => 'classic';

  static const _blockedRoutes = {
    '/pricing',
    '/splash-screen',
    '/login',
    '/ready-to-start',
    '/maintenance',
  };

  bool get blocked {
    final a = AudioService.instance;
    return (a?.inPlayer ?? false) ||
        (a?.splashHolding ?? false) ||
        shortsActive ||
        popupDepth > 0 ||
        _blockedRoutes.contains(topRouteName);
  }

  final math.Random _rand = math.Random();
  Timer? _tick;
  Timer? _end;
  DateTime _last = DateTime.now();
  Duration _gap = const Duration(minutes: 2);
  int _seq = 0;
  bool _loaded = false;

  /// QA only: `--dart-define=QA_WEATHER=storm` (or rain/clouds/snow/petals/
  /// sparks) pins one weather event for the whole session so the emulator can
  /// capture the overlay and the companion's reaction on demand. Never set in
  /// a shipping build.
  static const String _qaKind = String.fromEnvironment('QA_WEATHER');

  static WxKind? get qaForced {
    switch (_qaKind) {
      case 'rain':
        return WxKind.rain;
      case 'storm':
        return WxKind.storm;
      case 'clouds':
        return WxKind.clouds;
      case 'snow':
        return WxKind.snow;
      case 'petals':
        return WxKind.petals;
      case 'sparks':
        return WxKind.sparks;
    }
    return null;
  }

  Future<void> start() async {
    if (_tick != null) return;
    await _load();
    final forced = qaForced;
    if (forced != null) {
      current = WeatherEvent(forced, const Duration(hours: 6), ++_seq);
      notifyListeners();
      _tick = Timer.periodic(const Duration(seconds: 3), (_) {});
      return;
    }
    _gap = const Duration(seconds: 10);
    _last = DateTime.now();
    _tick = Timer.periodic(const Duration(seconds: 3), (_) => _check());
  }

  Future<void> _load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final p = await SharedPreferences.getInstance();
      enabled = p.getBool('wx_enabled') ?? true;
      frequency = p.getInt('wx_freq') ?? 2;
      calm = p.getBool('wx_calm') ?? false;
    } catch (_) {}
    notifyListeners();
  }

  Future<void> setEnabled(bool v) async {
    enabled = v;
    if (!v) _stop();
    notifyListeners();
    try {
      (await SharedPreferences.getInstance()).setBool('wx_enabled', v);
    } catch (_) {}
  }

  Future<void> setCalm(bool v) async {
    calm = v;
    notifyListeners();
    try {
      (await SharedPreferences.getInstance()).setBool('wx_calm', v);
    } catch (_) {}
  }

  Future<void> setFrequency(int f) async {
    frequency = f.clamp(1, 3);
    notifyListeners();
    try {
      (await SharedPreferences.getInstance()).setInt('wx_freq', frequency);
    } catch (_) {}
  }

  void _check() {
    if (!canFire(
      enabled: enabled,
      remoteOn: remoteOn,
      blocked: blocked,
      eventActive: current != null,
      sinceLast: DateTime.now().difference(_last),
      gap: _gap,
    )) {
      return;
    }
    final forced = _forcedKind();
    if (forced != null) {
      trigger(forced);
      return;
    }
    final kinds = byWorld[worldId()] ?? byWorld['classic']!;
    trigger(kinds[_rand.nextInt(kinds.length)]);
  }

  /// Dashboard `weather.force` names one kind to fire next (screenshots,
  /// QA). Empty or unknown means the normal random pick for the world.
  WxKind? _forcedKind() {
    final name = HeroConfig.weatherForce;
    if (name.isEmpty) return null;
    for (final k in WxKind.values) {
      if (k.name == name) return k;
    }
    return null;
  }

  /// Starts an event now (also used by the Preview buttons). Respects the
  /// "never over video / dialogs" rule even for previews.
  bool trigger(WxKind kind) {
    if (current != null || blocked) return false;
    final dur = Duration(seconds: kind == WxKind.storm ? 8 : 6);
    current = WeatherEvent(kind, dur, ++_seq);
    _last = DateTime.now();
    _gap = gapFor(frequency, _rand);
    final s = sound[kind];
    if (s != null) AudioService.instance?.ambient(s);
    _cancelThunder();
    if (kind == WxKind.storm) {
      // Thunder rolls in shortly after each flash (same schedule as the painter).
      for (final st in WeatherOverlayPainter.strikeTimes(current!.id, dur.inMilliseconds / 1000.0)) {
        _thunder.add(Timer(Duration(milliseconds: ((st + 0.35) * 1000).round()), () {
          if (current?.kind == WxKind.storm) AudioService.instance?.sfx('wx_thunder');
        }));
      }
    }
    notifyListeners();
    _end?.cancel();
    _end = Timer(dur, () {
      current = null;
      _cancelThunder();
      notifyListeners();
    });
    return true;
  }

  final List<Timer> _thunder = [];

  void _cancelThunder() {
    for (final t in _thunder) {
      t.cancel();
    }
    _thunder.clear();
  }

  void _stop() {
    _end?.cancel();
    _cancelThunder();
    AudioService.instance?.stopAmbient();
    current = null;
  }

  @override
  void dispose() {
    _tick?.cancel();
    _end?.cancel();
    super.dispose();
  }
}

/// Tracks dialogs/sheets and the top named route for [WeatherService].
class WeatherNavObserver extends NavigatorObserver {
  final List<Route<dynamic>> _stack = [];

  void _sync() {
    final w = WeatherService.instance;
    w.popupDepth = _stack.where((r) => r is PopupRoute).length;
    w.topRouteName = _stack.isEmpty ? null : _stack.last.settings.name;
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.add(route);
    _sync();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.remove(route);
    _sync();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.remove(route);
    _sync();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (oldRoute != null) _stack.remove(oldRoute);
    if (newRoute != null) _stack.add(newRoute);
    _sync();
  }
}
