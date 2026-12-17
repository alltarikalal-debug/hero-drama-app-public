import 'package:flutter/material.dart';

import '../../models/drama/episode_model.dart';
import '../../models/drama/genre_model.dart';
import '../../models/drama/series_model.dart';
import 'category_series_screen.dart';
import 'episode_player_screen.dart';
import 'search_screen.dart';
import 'series_detail_screen.dart';

/// Centralized navigation for the drama surfaces.
///
/// Every push goes through [pushOnce]. A second tap that lands while the first
/// route is still sliding in used to stack a duplicate screen: two series
/// pages, two search pages, or two players each opening its own video and its
/// own audio session. The window is short enough that a real second tap after
/// the transition is unaffected.
class DramaNav {
  static const Duration _repeatWindow = Duration(milliseconds: 450);

  static String? _lastKey;
  static DateTime? _lastAt;

  /// True when this is the first push for [key] inside [_repeatWindow].
  static bool _allow(String key) {
    final now = DateTime.now();
    final lastAt = _lastAt;
    if (lastAt != null &&
        _lastKey == key &&
        now.difference(lastAt) < _repeatWindow) {
      return false;
    }
    _lastKey = key;
    _lastAt = now;
    return true;
  }

  /// Test hook: forget the last push.
  @visibleForTesting
  static void resetPushGuard() {
    _lastKey = null;
    _lastAt = null;
  }

  /// Pushes one route for [key]; a repeat inside the tap window is ignored.
  static Future<void> pushOnce(
    BuildContext context, {
    required String key,
    required WidgetBuilder builder,
    RouteSettings? settings,
    bool fullscreenDialog = false,
  }) async {
    if (!context.mounted || !_allow(key)) return;
    await Navigator.of(context).push(MaterialPageRoute(
      settings: settings,
      fullscreenDialog: fullscreenDialog,
      builder: builder,
    ));
  }

  static Future<void> openSeries(BuildContext context, SeriesModel series) =>
      pushOnce(context,
          key: 'series:${series.id}',
          builder: (_) =>
              SeriesDetailScreen(seriesId: series.id, initial: series));

  static Future<void> openSeriesById(BuildContext context, String seriesId) =>
      pushOnce(context,
          key: 'series:$seriesId',
          builder: (_) => SeriesDetailScreen(seriesId: seriesId));

  static Future<void> openPlayer(
    BuildContext context, {
    required SeriesModel series,
    required List<EpisodeModel> episodes,
    int startIndex = 0,
  }) =>
      pushOnce(context,
          key: 'player:${series.id}',
          builder: (_) => EpisodePlayerScreen(
                series: series,
                episodes: episodes,
                startIndex: startIndex,
              ));

  static Future<void> openCategory(BuildContext context, GenreModel genre) =>
      pushOnce(context,
          key: 'category:${genre.id}',
          builder: (_) => CategorySeriesScreen(genre: genre));

  static Future<void> openSearch(BuildContext context) => pushOnce(
        context,
        key: 'search',
        // Named, so the bubble layer knows this is not a browsing screen.
        settings: const RouteSettings(name: '/search'),
        builder: (_) => const SearchScreen(),
      );
}
