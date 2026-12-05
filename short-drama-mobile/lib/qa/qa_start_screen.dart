import 'package:flutter/material.dart';

import '../services/drama/drama_service.dart';
import '../presentation/arena/arena_lobby_screen.dart';
import '../presentation/arena/arena_screen.dart';
import '../presentation/drama/episode_player_screen.dart';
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
    switch (screen) {
      case 'arena':
        return const ArenaScreen();
      case 'arena_lobby':
        return const ArenaLobbyScreen();
      case 'shorts':
        return const MainTabs(initialIndex: 1);
      case 'rewards':
        return const MainTabs(initialIndex: 2);
      case 'my_list':
        return const MainTabs(initialIndex: 3);
      case 'profile':
        return const MainTabs(initialIndex: 4);
      case 'games':
        return const MainTabs(initialIndex: 5);
      case 'discover':
        return const MainTabs();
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

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list =
          (await DramaService.instance.fetchForYou(limit: 5)).requireValue;
      if (list.isEmpty) {
        setState(() => _error = 'No series in the catalogue');
        return;
      }
      // QA_SERIES_ID pins the series a review still is about, so two stills can
      // be shot on two different posters (a bright one and a dark one) from the
      // same build. Empty = the first catalogue series.
      const wantId = String.fromEnvironment('QA_SERIES_ID');
      final s = wantId.isEmpty
          ? list.first
          : list.firstWhere((e) => e.id == wantId, orElse: () => list.first);
      if (!widget.wantPlayer) {
        setState(
            () => _screen = SeriesDetailScreen(seriesId: s.id, initial: s));
        return;
      }
      final detail =
          (await DramaService.instance.fetchSeriesDetail(s.id)).requireValue;
      if (detail == null || detail.episodes.isEmpty) {
        setState(() => _error = 'No episodes for ${s.title}');
        return;
      }
      setState(() => _screen = EpisodePlayerScreen(
            series: detail.series,
            episodes: detail.episodes,
          ));
    } catch (e) {
      setState(() => _error = 'Could not load: $e');
    }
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
