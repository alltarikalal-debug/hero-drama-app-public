// App-facing wrapper for the Coin Thief: builds it over SharedPreferences,
// exposes the card state as a ValueNotifier, and gives the player and the
// tabs one-line entry points. Nothing here talks to a server.

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/hero_config.dart';
import '../time_service.dart';
import 'coin_thief.dart';
import 'thief_prefs.dart';

class ThiefRuntime {
  ThiefRuntime._();
  static final ThiefRuntime instance = ThiefRuntime._();

  /// null until the first open() finishes. The card hides itself on null.
  final ValueNotifier<ThiefState?> state = ValueNotifier<ThiefState?>(null);

  /// Set by MainTabs so a credit or debit refreshes the header chip:
  /// `(b) => context.read(UserProvider).applyCoinBalance(b)`
  void Function(int balance)? onBalance;

  /// Rebuilt from HeroConfig (hero.thief.*) on every call, so a dashboard
  /// change applies without a rebuild. Tests may assign it directly after
  /// setting [useHeroConfig] to false.
  ThiefConfig config = const ThiefConfig();
  bool useHeroConfig = true;

  static ThiefConfig fromHero() => ThiefConfig(
        enabled: HeroConfig.thiefEnabled,
        windowMinutes: HeroConfig.thiefWindowMinutes,
        warnMinutes: HeroConfig.thiefWarnMinutes,
        spawnFromHour: HeroConfig.thiefSpawnFromHour,
        spawnToHour: HeroConfig.thiefSpawnToHour,
        episodesNeeded: HeroConfig.thiefEpisodesNeeded,
        completeFraction: HeroConfig.thiefCompletePercent / 100,
        reward: HeroConfig.thiefReward,
        consolation: HeroConfig.thiefConsolation,
        minToSteal: HeroConfig.thiefMinToSteal,
        stealPercent: HeroConfig.thiefStealPercent,
        stealCap: HeroConfig.thiefStealCap,
        freeVisits: HeroConfig.thiefFreeVisits,
        startDay: HeroConfig.thiefStartDay,
        dormantDays: HeroConfig.thiefDormantDays,
        comebackPercent: HeroConfig.thiefComebackPercent,
      );
  ThiefReminder reminder = const NoopReminder();

  CoinThief? _thief;
  PrefsEpisodeCounter? _counter;

  Future<CoinThief> _ensure() async {
    if (useHeroConfig) config = fromHero();
    final existing = _thief;
    if (existing != null) {
      existing.config = config;
      return existing;
    }
    final p = await SharedPreferences.getInstance();
    final store = PrefsThiefStore(p);
    final counter = PrefsEpisodeCounter(store,
        fraction: config.completeFraction, clock: TimeService.nowAnchored);
    _counter = counter;
    return _thief = CoinThief(
      store: store,
      ledger: PrefsThiefLedger(p, onChanged: (b) => onBalance?.call(b)),
      episodes: counter,
      config: config,
      reminder: reminder,
    );
  }

  /// Call once the home shell is up. Never throws: the thief must not be able
  /// to break app start.
  Future<void> open() async {
    try {
      final t = await _ensure();
      state.value = await t.onAppOpen(TimeService.instance.now());
    } catch (e) {
      debugPrint('thief open failed: $e');
    }
  }

  /// Card tick or resume. Cheap: reads a few prefs keys.
  Future<void> refresh() async {
    try {
      final t = await _ensure();
      state.value = await t.refresh(TimeService.instance.now());
    } catch (e) {
      debugPrint('thief refresh failed: $e');
    }
  }

  /// Player end-of-episode. [playedSeconds] is time actually played, NOT the
  /// position, so seeking to the end earns nothing.
  Future<void> episodeEnded({
    required String episodeId,
    required double playedSeconds,
    required double runtimeSeconds,
  }) async {
    try {
      final t = await _ensure();
      await _counter!.record(
          episodeId: episodeId, playedSeconds: playedSeconds, runtimeSeconds: runtimeSeconds);
      state.value = await t.refresh(TimeService.instance.now());
    } catch (e) {
      debugPrint('thief episodeEnded failed: $e');
    }
  }

  List<ThiefLogEntry> history() => _thief?.history() ?? const [];
}
