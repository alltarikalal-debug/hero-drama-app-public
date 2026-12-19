// App-facing wrapper for the Coin Thief: builds it over SharedPreferences,
// exposes the card state as a ValueNotifier, and gives the player and the
// tabs one-line entry points. Nothing here talks to a server.

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/hero_config.dart';
import '../drama/drama_service.dart';
import '../firebase/remote_config_service.dart';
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

  /// The last history the server sent. Empty until the first server read.
  List<ThiefLogEntry> _serverHistory = const [];

  /// True when this build talks to a server. Then the thief is the server's
  /// machine and this class only asks it what to show: the local machine's
  /// ledger is MockApi, which is a device-local balance the account never
  /// receives, so in a server build it must not pay anything at all.
  bool get _serverBuild {
    try {
      return !RemoteConfigService.instance.isOfflineBundle &&
          RemoteConfigService.instance.apiBaseUrl.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  static ThiefPhase _phase(String s) => switch (s) {
        'warning' => ThiefPhase.warning,
        'active' => ThiefPhase.active,
        'protectedWin' => ThiefPhase.protectedWin,
        'robbed' => ThiefPhase.robbed,
        'spared' => ThiefPhase.spared,
        _ => ThiefPhase.none,
      };

  static DateTime? _at(Object? v) {
    if (v is! String || v.isEmpty) return null;
    return DateTime.tryParse(v)?.toLocal();
  }

  /// The server's state, mapped to the card's model. The balance it answers
  /// with is the account's, so the chip is told at the same time: the coins a
  /// win pays and the coins a theft takes are already in that number.
  ///
  /// A failed call shows nothing rather than falling back to the local
  /// machine: the local machine would pay a number the account never sees.
  Future<ThiefState> _serverState() async {
    final res = await DramaService.instance.fetchThiefState();
    return res.fold(
      onSuccess: (m) {
        final bal = (m['balance'] as num?)?.toInt();
        if (bal != null) onBalance?.call(bal);
        final hist = (m['history'] as List?) ?? const [];
        _serverHistory = hist
            .whereType<Map>()
            .map((e) => ThiefLogEntry(
                  '${e['day'] ?? ''}',
                  '${e['outcome'] ?? ''}',
                  (e['coins'] as num?)?.toInt() ?? 0,
                  (e['refund'] as num?)?.toInt() ?? 0,
                  (e['balanceAfter'] as num?)?.toInt() ?? 0,
                ))
            .toList();
        final remain = (m['remainingSeconds'] as num?)?.toInt() ?? 0;
        final until = (m['untilSpawnSeconds'] as num?)?.toInt() ?? 0;
        return ThiefState(
          phase: _phase('${m['phase'] ?? 'none'}'),
          day: '${m['day'] ?? ''}',
          progress: (m['progress'] as num?)?.toInt() ?? 0,
          needed: (m['needed'] as num?)?.toInt() ?? config.episodesNeeded,
          remaining: Duration(seconds: remain < 0 ? 0 : remain),
          untilSpawn: Duration(seconds: until < 0 ? 0 : until),
          strikeAt: _at(m['strikeAt']),
          spawnAt: _at(m['spawnAt']),
          amount: (m['amount'] as num?)?.toInt() ?? 0,
          free: m['free'] == true,
          refundAmount: (m['refundAmount'] as num?)?.toInt() ?? 0,
          refundDay: '${m['refundDay'] ?? ''}',
        );
      },
      onFailure: (e) {
        debugPrint('thief: server state failed (${e.code}); the card stays hidden');
        return ThiefState(phase: ThiefPhase.none, needed: config.episodesNeeded);
      },
    );
  }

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
      if (_serverBuild) {
        if (useHeroConfig) config = fromHero();
        state.value = await _serverState();
        return;
      }
      final t = await _ensure();
      state.value = await t.onAppOpen(TimeService.instance.now());
    } catch (e) {
      debugPrint('thief open failed: $e');
    }
  }

  /// Card tick or resume. Cheap: reads a few prefs keys.
  Future<void> refresh() async {
    try {
      if (_serverBuild) {
        if (useHeroConfig) config = fromHero();
        state.value = await _serverState();
        return;
      }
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
      // In a server build the episode count is the server's: it counts the
      // episodes whose credited watch time reached the threshold, from its own
      // watch_progress. Recording here would be a second, local count of the
      // same thing, and the one the payout depends on is the server's.
      if (_serverBuild) {
        state.value = await _serverState();
        return;
      }
      final t = await _ensure();
      await _counter!.record(
          episodeId: episodeId, playedSeconds: playedSeconds, runtimeSeconds: runtimeSeconds);
      state.value = await t.refresh(TimeService.instance.now());
    } catch (e) {
      debugPrint('thief episodeEnded failed: $e');
    }
  }

  List<ThiefLogEntry> history() =>
      _serverBuild ? _serverHistory : (_thief?.history() ?? const []);
}
