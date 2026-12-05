import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/hero_config.dart';
import '../../models/drama/search_page.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../models/drama/content_type.dart';
import '../../models/drama/genre_model.dart';
import '../../models/drama/home_section_model.dart';
import '../../models/drama/reward_models.dart';
import '../../models/drama/series_model.dart';
import '../../models/drama/sponsor_model.dart';
import '../../models/drama/watch_history_model.dart';
import '../../services/drama/drama_service.dart';

DramaService get _service => DramaService.instance;

// ---------------------------------------------------------------------------
// Catalog
// ---------------------------------------------------------------------------

final dramaGenresProvider = FutureProvider<List<GenreModel>>((ref) async {
  // A failure throws the ApiException into the AsyncValue error channel,
  // where AsyncRefreshBuilder renders NetworkStateView — an error is no
  // longer indistinguishable from an empty catalogue.
  return (await _service.fetchGenres()).requireValue;
});

/// Sponsors for the home screen ('' ) or for one series page (series id).
final sponsorsProvider =
    FutureProvider.family<List<SponsorModel>, String>((ref, seriesId) async {
  return (await _service.fetchSponsors(key: seriesId)).requireValue;
});

final homeFeedProvider = FutureProvider<List<HomeSectionModel>>((ref) async {
  return (await _service.fetchHomeSections()).requireValue;
});

/// Genre chip selected on the Popular feed (null = All).
final discoverGenreChipProvider = StateProvider<String?>((_) => null);

/// Selected top-filter tab on Discover.
final discoverFilterProvider =
    StateProvider<DiscoverFilter>((ref) => DiscoverFilter.popular);

/// Series list for the currently-selected Discover filter.
final discoverListProvider = FutureProvider<List<SeriesModel>>((ref) async {
  final filter = ref.watch(discoverFilterProvider);
  return (await _service.fetchDiscover(filter)).requireValue;
});

/// "For You" feed for the Shorts tab.
final forYouProvider = FutureProvider<List<SeriesModel>>((ref) async {
  return (await _service.fetchForYou()).requireValue;
});

final categorySeriesProvider =
    FutureProvider.family<List<SeriesModel>, String>((ref, genreId) async {
  return (await _service.fetchSeriesByGenre(genreId)).requireValue;
});

/// Same shelf, with a sort applied (most watched / newest / shortest).
final categorySeriesSortedProvider = FutureProvider.family<List<SeriesModel>,
    (String, String?)>((ref, key) async {
  return (await _service.fetchSeriesByGenre(key.$1, sort: key.$2)).requireValue;
});

/// Sort chosen on the genre results: null = catalogue order.
final discoverSortProvider = StateProvider<String?>((_) => null);

/// How long the detail request may run before the screen is allowed to say it
/// failed. dio's own limits are 20s to connect and 30s to receive
/// (api_client.dart), so a host that blackholes the connection would otherwise
/// leave the viewer on a spinner for half a minute with nothing on screen.
const Duration kSeriesDetailTimeout = Duration(seconds: 12);

final seriesDetailProvider =
    FutureProvider.family<SeriesDetailData?, String>((ref, seriesId) async {
  final result =
      await _service.fetchSeriesDetail(seriesId).timeout(kSeriesDetailTimeout);
  return result.requireValue;
});

// ---------------------------------------------------------------------------
// Library
// ---------------------------------------------------------------------------

final myListProvider = FutureProvider<List<SeriesModel>>((ref) async {
  return (await _service.fetchFavorites()).requireValue;
});

final watchHistoryProvider = FutureProvider<List<WatchHistoryEntry>>((ref) async {
  return (await _service.fetchWatchHistory()).requireValue;
});

final continueWatchingProvider =
    FutureProvider<List<WatchHistoryEntry>>((ref) async {
  return (await _service.fetchContinueWatching()).requireValue;
});

// ---------------------------------------------------------------------------
// Rewards
// ---------------------------------------------------------------------------

final rewardsProvider = FutureProvider<RewardsState>((ref) async {
  return (await _service.fetchRewardsState()).requireValue;
});

final coinBalanceProvider = FutureProvider<int>((ref) async {
  return (await _service.fetchCoinBalance()).requireValue;
});

// ---------------------------------------------------------------------------
// Search
// ---------------------------------------------------------------------------

final searchQueryProvider = StateProvider<String>((ref) => '');

/// Sort picked on the search screen; the server falls back to relevance when
/// the dashboard has that sort switched off.
final searchSortProvider = StateProvider<String>((ref) {
  final def = HeroConfig.searchDefaultSort;
  return def;
});

final searchResultsProvider = FutureProvider<SearchPage>((ref) async {
  final query = ref.watch(searchQueryProvider);
  final sort = ref.watch(searchSortProvider);
  return (await _service.searchSeries(query, sort: sort)).requireValue;
});

// ---------------------------------------------------------------------------
// Notifications
// ---------------------------------------------------------------------------

final notificationCountProvider = FutureProvider<int>((ref) async {
  return (await _service.fetchUnreadNotificationCount()).requireValue;
});
