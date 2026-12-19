import 'dart:async';
import 'package:flutter/material.dart';

import '../bootstrap.dart';
import '../services/drama/drama_service.dart';
import '../presentation/arena/arena_lobby_screen.dart';
import '../presentation/arena/arena_screen.dart';
import '../presentation/drama/episode_player_screen.dart';
import 'qa_boot.dart';
import '../presentation/drama/series_detail_screen.dart';
import '../presentation/main_tabs/main_tabs.dart';

/// QA ONLY (`--dart-define=QA_START_SCREEN=...`, never in a shipping build).
///
/// Boots the app straight onto one screen with a stable first frame, so a
/// review still does not depend on a chain of coordinate taps that a keyboard,
/// an ad or a transition can eat. Each screen resolves its own data from the
/// same service the app uses, so what is captured is the real screen.
class QaStartScreen extends StatelessWidget {
  const QaStartScreen({super.key, required this.screen});

  final String screen;

  @override
  Widget build(BuildContext context) {
    // The splash is the only thing that calls AppBootstrap, and a QA boot skips
    // the splash. So a QA run has been running with no Firebase app at all:
    // "❌ Error initializing UserProvider: [core/no-app] No Firebase App
    // '[DEFAULT]' has been created" in run 50130790020, which is why the player
    // opened with an empty URL and playback answered 401. Start it here, once,
    // for every QA entry. It is idempotent, and the screens that need it await
    // it before their first call.
    unawaited(AppBootstrap.ensureInitialized());
    final tab = qaStartScreenIndex(screen);
    if (tab != null) return MainTabs(initialIndex: tab);
    switch (screen) {
      case 'arena':
        return const ArenaScreen();
      case 'arena_lobby':
        return const ArenaLobbyScreen();
      case 'series_detail':
      case 'player':
        return _Resolved(
          wantPlayer: screen == 'player',
        );
      default:
        return const MainTabs();
    }
  }
}

/// The shell tab a QA screen name means, or null when the name is not a tab.
///
/// Pulled out of the widget so the mapping is testable without mounting the
/// shell: a QA run that names a screen is only worth dispatching if the name
/// reaches the tab the harness expects.
int? qaStartScreenIndex(String screen) => switch (screen) {
      'discover' => 0,
      'shorts' => 1,
      'rewards' => 2,
      'my_list' => 3,
      'profile' => 4,
      'games' => 5,
      _ => null,
    };

/// The screen a QA player run leaves behind once the player is pushed over it.
///
/// It says what it is on purpose: a frame taken after a close has to read as
/// "the player left", not as a blank screen a reviewer would log as a crash.
class _QaStandIn extends StatelessWidget {
  const _QaStandIn();

  @override
  Widget build(BuildContext context) => const Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'QA stand-in: the player was pushed over this screen',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70),
            ),
          ),
        ),
      );
}

/// Resolves the first catalogue series (and its episodes for the player) and
/// shows that screen. A failure says so on screen instead of showing a blank
/// page that a review would log as an empty screen.
class _Resolved extends StatefulWidget {
  const _Resolved({required this.wantPlayer});

  final bool wantPlayer;

  @override
  State<_Resolved> createState() => _ResolvedState();
}

class _ResolvedState extends State<_Resolved> {
  String? _error;
  Widget? _screen;
  Widget? _pendingPlayer;
  bool _pushed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      // Firebase, the API context and the session (when QA asked for one) must
      // exist before the first authenticated call, or playback is a 401.
      //
      // The prints are for the route test, which can otherwise only report that
      // the player never mounted. A QA boot that stalls says which await it
      // stalled on instead of leaving an empty screen with no strings in it.
      debugPrint('QA load: bootstrap start');
      await AppBootstrap.ensureInitialized();
      debugPrint('QA load: bootstrap done');
      // QA_SERIES_ID pins the series a review still is about, so two stills can
      // be shot on two different posters (a bright one and a dark one) from the
      // same build.
      //
      // It is resolved by FETCHING that id, not by looking for it inside the
      // first five "for you" series. The old lookup silently fell back to
      // list.first whenever the wanted series was not in that window, so a run
      // asking for one series quietly photographed another: two emulator cells
      // were spent proving that, and every future still of a specific series
      // (subtitles, the arena, a particular episode) would have paid it again.
      // A pinned id is now opened directly; the first-five path stays for the
      // case where no id was asked for, and a pinned id that does not resolve
      // says so on screen instead of pretending it is a different series.
      const wantId = String.fromEnvironment('QA_SERIES_ID');
      if (wantId.isNotEmpty) {
        debugPrint('QA load: pinned detail start $wantId');
        final pinnedDetail =
            (await DramaService.instance.fetchSeriesDetail(wantId))
                .requireValue;
        debugPrint('QA load: pinned detail done');
        if (pinnedDetail == null) {
          setState(() => _error = 'No series with id $wantId');
          return;
        }
        final pinnedSeries = pinnedDetail.series;
        if (!widget.wantPlayer) {
          setState(() => _screen = SeriesDetailScreen(
              seriesId: pinnedSeries.id, initial: pinnedSeries));
          return;
        }
        if (pinnedDetail.episodes.isEmpty) {
          setState(() => _error = 'No episodes for ${pinnedSeries.title}');
          return;
        }
        _showPlayer(pinnedDetail);
        return;
      }
      debugPrint('QA load: for-you start');
      final list =
          (await DramaService.instance.fetchForYou(limit: 5)).requireValue;
      debugPrint('QA load: for-you done, ${list.length} series');
      if (list.isEmpty) {
        setState(() => _error = 'No series in the catalogue');
        return;
      }
      final s = list.first;
      if (!widget.wantPlayer) {
        setState(
            () => _screen = SeriesDetailScreen(seriesId: s.id, initial: s));
        return;
      }
      debugPrint('QA load: detail start ${s.id}');
      final detail =
          (await DramaService.instance.fetchSeriesDetail(s.id)).requireValue;
      debugPrint('QA load: detail done');
      if (detail == null || detail.episodes.isEmpty) {
        setState(() => _error = 'No episodes for ${s.title}');
        return;
      }
      // QA ONLY, and it is not cosmetic: the player is pushed as its own
      // route over this screen instead of being mounted as its child.
      //
      // A QA run boots on exactly one route (main.dart), so a player mounted
      // as a child of it is the FIRST route. The player's own exit calls
      // Navigator.maybePop, and for the first route popDisposition is bubble:
      // maybePop refuses to pop it and returns false, so the exit hands the
      // stream to the mini bar and the screen stays. That is what runs
      // 47957894745 and 47964582401 measured - one tap at 28,28 left the
      // player up, a second tap changed nothing (byte-identical frames), and
      // adb keyevent 4 left the app entirely, because there the bubble is
      // consumed by the platform. A user only ever meets the player as a
      // pushed route (drama_navigation.dart:80), so the QA entry was testing a
      // state the app never has. Push it, and the close is testable the way a
      // user meets it.
      _showPlayer(detail);
      return;
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'QA start screen failed: $e');
    }
  }

  void _showPlayer(SeriesDetailData detail) {
    final player = EpisodePlayerScreen(
      series: detail.series,
      episodes: detail.episodes,
    );
    setState(() {
      _screen = const _QaStandIn();
      _pendingPlayer = player;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final pending = _pendingPlayer;
      if (!mounted || pending == null || _pushed) return;
      _pushed = true;
      Navigator.of(context).push(MaterialPageRoute<void>(
        settings: const RouteSettings(name: kQaPlayerRoute),
        builder: (_) => pending,
      ));
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(_error!, textAlign: TextAlign.center),
          ),
        ),
      );
    }
    return _screen ??
        const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}
