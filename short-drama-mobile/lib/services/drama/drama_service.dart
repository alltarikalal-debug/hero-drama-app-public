import 'package:drama_now/models/drama/cast_member.dart';
import 'package:drama_now/services/api/api_client.dart';
import 'package:drama_now/services/api/api_exception.dart';
import 'package:drama_now/core/api_result.dart';

import '../../core/media_url.dart';
import '../../models/drama/content_type.dart';
import '../../models/drama/episode_model.dart';
import '../../models/drama/short_item.dart';
import '../../models/drama/genre_model.dart';
import '../../models/drama/catalogue_facets.dart';
import '../../models/drama/sponsor_model.dart';
import '../../models/drama/home_section_model.dart';
import '../../models/drama/notification_model.dart';
import '../../models/drama/reward_models.dart';
import '../../models/drama/season_model.dart';
import '../../models/drama/series_model.dart';
import '../../models/drama/search_page.dart';
import '../../models/drama/watch_history_model.dart';
import '../arena/arena_round.dart';

/// Bundle returned for the series detail screen.
class SeriesDetailData {
  final SeriesModel series;
  final List<SeasonModel> seasons;
  final List<EpisodeModel> episodes;
  final List<SeriesModel> related;
  final List<CastMember> cast;
  final bool isFavorite;
  final bool isFollowing;
  final bool isLiked;
  final int? resumeEpisodeNumber;

  /// The exact episode to resume (round 2, S3). Episode numbers repeat
  /// across seasons, so the number alone cannot identify the resume target
  /// in a multi-season series; the id can.
  final String? resumeEpisodeId;

  const SeriesDetailData({
    required this.series,
    this.seasons = const [],
    this.episodes = const [],
    this.related = const [],
    this.cast = const [],
    this.isFavorite = false,
    this.isFollowing = false,
    this.isLiked = false,
    this.resumeEpisodeNumber,
    this.resumeEpisodeId,
  });
}

/// Where the player should start for a series (round 2, S3): the resume
/// episode when it can be identified unambiguously, else the first episode.
/// The id match is exact; the number match is used only when exactly one
/// episode carries that number (multi-season series repeat numbers).
int resolvePlayerStartIndex(
  List<EpisodeModel> episodes, {
  String? resumeEpisodeId,
  int? resumeEpisodeNumber,
}) {
  if (episodes.isEmpty) return 0;
  if (resumeEpisodeId != null) {
    final byId = episodes.indexWhere((e) => e.id == resumeEpisodeId);
    if (byId >= 0) return byId;
  }
  if (resumeEpisodeNumber != null) {
    var found = -1;
    for (var i = 0; i < episodes.length; i++) {
      if (episodes[i].episodeNumber == resumeEpisodeNumber) {
        if (found >= 0) return 0; // ambiguous — do not guess
        found = i;
      }
    }
    if (found >= 0) return found;
  }
  return 0;
}

/// Why a playback-URL resolution failed (SIM-A F3). Only [unauthorized]
/// is distinguished: a session-less (or expired-session) caller gets a
/// 401 from the playback endpoint, and the player must be able to show a
/// "sign in to watch" prompt instead of the generic load failure.
enum PlaybackFailure { unauthorized, other }

/// Result of resolving an episode's playable URL: either [url], or a
/// classified [failure] (never both).
class PlaybackUrlResult {
  const PlaybackUrlResult({this.url, this.failure});

  final String? url;
  final PlaybackFailure? failure;

  bool get needsSignIn => failure == PlaybackFailure.unauthorized;
}

/// Maps any playback error to its [PlaybackFailure]. Pure and top-level
/// so the mapping is unit-testable without the HTTP layer. The backend's
/// auth gate answers 401 with code UNAUTHORIZED; either signal suffices.
PlaybackFailure playbackFailureForError(Object error) {
  if (error is ApiException &&
      (error.statusCode == 401 || error.code == 'UNAUTHORIZED')) {
    return PlaybackFailure.unauthorized;
  }
  return PlaybackFailure.other;
}

/// Central data layer for DramaNow content (web `/api/v1`).
///
/// Every method returns an [ApiResult]: a success carries the value (an
/// empty list / a null "nothing to claim" is a legitimate success), and a
/// failure carries an [ApiError] saying what actually went wrong. Nothing
/// here swallows an error into an empty result anymore — callers decide
/// what a failure means for their surface (an error state, a retry, or a
/// deliberate local fallback via `valueOr` / `valueOrNull`).
class DramaService {
  DramaService._();
  static final DramaService instance = DramaService._();

  ApiClient get _api => ApiClient.instance;

  /// Single-use rewarded-ad session token (F6 client follow-up, C2 (f)).
  /// Minted by [beginAdSession] when a rewarded ad starts and presented
  /// once by [claimAdReward]; the server rejects a claim without one
  /// (403 AD_TOKEN_INVALID), a claim made before the minimum dwell has
  /// elapsed (403 AD_TOO_FAST), and any replay of a spent token.
  String? _adSessionToken;

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  List<SeriesModel> _parseSeriesList(dynamic raw) {
    if (raw is! List) return [];
    return raw
        .whereType<Map>()
        .map((e) => SeriesModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  List<EpisodeModel> _parseEpisodeList(dynamic raw) {
    if (raw is! List) return [];
    return raw
        .whereType<Map>()
        .map((e) => EpisodeModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  List<CastMember> _parseCastList(dynamic raw) {
    if (raw is! List) return [];
    return raw
        .whereType<Map>()
        .map((e) => CastMember.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  List<SeasonModel> _seasonsFromEpisodes(
    String seriesId,
    List<EpisodeModel> episodes,
  ) {
    if (episodes.isEmpty) return const [];
    final counts = <int, int>{};
    for (final e in episodes) {
      counts[e.seasonNumber] = (counts[e.seasonNumber] ?? 0) + 1;
    }
    final numbers = counts.keys.toList()..sort();
    return [
      for (final n in numbers)
        SeasonModel(
          id: '$seriesId-s$n',
          seriesId: seriesId,
          seasonNumber: n,
          episodeCount: counts[n]!,
        ),
    ];
  }

  WatchHistoryEntry? _parseHistoryEntry(Map<String, dynamic> r) {
    final seriesRaw = r['series'];
    if (seriesRaw is! Map) return null;
    return WatchHistoryEntry(
      series: SeriesModel.fromJson(Map<String, dynamic>.from(seriesRaw)),
      episodeId: r['episodeId'] as String?,
      episodeNumber: (r['episodeNumber'] as num?)?.toInt() ?? 1,
      positionSeconds: (r['positionSeconds'] as num?)?.toInt() ?? 0,
      durationSeconds: (r['durationSeconds'] as num?)?.toInt() ?? 0,
      completed: (r['completed'] as bool?) ?? false,
      watchedAt: r['watchedAt'] != null
          ? DateTime.tryParse(r['watchedAt'].toString())
          : null,
    );
  }

  UserNotificationModel _notificationFromJson(Map<String, dynamic> j) {
    DateTime? readAt;
    if (j['readAt'] != null) {
      readAt = DateTime.tryParse(j['readAt'].toString());
    } else if (j['read'] == true) {
      readAt = DateTime.tryParse(j['createdAt']?.toString() ?? '') ??
          DateTime.now().toUtc();
    }
    return UserNotificationModel(
      id: (j['id'] ?? '') as String,
      userId: (j['userId'] as String?) ?? '',
      type: (j['type'] as String?) ?? 'system',
      title: (j['title'] as String?) ?? '',
      body: j['body'] as String?,
      imageUrl: rewriteMediaUrl(j['imageUrl'] as String?),
      payload: j['payload'] is Map
          ? Map<String, dynamic>.from(j['payload'] as Map)
          : null,
      readAt: readAt,
      createdAt: DateTime.tryParse(j['createdAt']?.toString() ?? '') ??
          DateTime.now().toUtc(),
    );
  }

  List<WatchHistoryEntry> _parseHistoryList(dynamic raw) {
    if (raw is! List) return [];
    final entries = <WatchHistoryEntry>[];
    for (final r in raw) {
      if (r is! Map) continue;
      final entry = _parseHistoryEntry(Map<String, dynamic>.from(r));
      if (entry != null) entries.add(entry);
    }
    return entries;
  }

  // ---------------------------------------------------------------------------
  // Genres
  // ---------------------------------------------------------------------------

  /// [key]: '' = home, `p:<seriesId>` = video player, else a series id.
  Future<ApiResult<List<SponsorModel>>> fetchSponsors({String? key}) {
    return apiGuard(() async {
      final k = key ?? '';
      final isPlayer = k.startsWith('p:');
      final isPromo = k.startsWith('promo:');
      final isOverlay = k.startsWith('o:'); // o:<seriesId>:<episodeNumber>
      final oParts = isOverlay ? k.substring(2).split(':') : const <String>[];
      final seriesId = isOverlay
          ? oParts.first
          : (isPlayer ? k.substring(2) : (isPromo ? k.substring(6) : k));
      final data = await _api.get('/sponsors', query: {
        'area': isOverlay
            ? 'overlay'
            : isPromo
                ? 'promo'
                : isPlayer
                    ? 'player'
                    : (seriesId.isEmpty ? 'home' : 'series'),
        if (seriesId.isNotEmpty) 'seriesId': seriesId,
        if (isOverlay && oParts.length > 1) 'episodeNumber': oParts[1],
      });
      final raw = data['sponsors'];
      if (raw is! List) return <SponsorModel>[];
      return raw
          .whereType<Map>()
          .map((e) => SponsorModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    });
  }

  /// What the catalogue can answer: the countries, years and genres that
  /// actually exist in it. Used by the first-run interest picker and by any
  /// filter UI, so neither ever offers a value with nothing behind it.
  Future<ApiResult<CatalogueFacets>> fetchCatalogueFacets() {
    return apiGuard(() async {
      final data = await _api.get('/catalogue/facets');
      return CatalogueFacets.fromJson(data);
    });
  }

  Future<ApiResult<List<GenreModel>>> fetchGenres() {
    return apiGuard(() async {
      final data = await _api.get('/categories');
      final raw = data['genres'];
      if (raw is! List) return <GenreModel>[];
      return raw
          .whereType<Map>()
          .map((e) => GenreModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    });
  }

  // ---------------------------------------------------------------------------
  // Series
  // ---------------------------------------------------------------------------

  Future<ApiResult<List<SeriesModel>>> fetchSeriesByGenre(String genreId,
      {int limit = 60, String? sort}) {
    return apiGuard(() async {
      final data = await _api.get(
        '/genres/$genreId/series',
        query: {
          'limit': limit,
          if (sort != null && sort.isNotEmpty) 'sort': sort
        },
      );
      return _parseSeriesList(data['series']);
    });
  }

  /// Discover tab lists: Popular / New / Ranking.
  Future<ApiResult<List<SeriesModel>>> fetchDiscover(DiscoverFilter filter,
      {int limit = 60}) {
    return apiGuard(() async {
      final filterName = switch (filter) {
        DiscoverFilter.popular || DiscoverFilter.categories => 'popular',
        DiscoverFilter.latest => 'latest',
        DiscoverFilter.ranking => 'ranking',
      };
      final data = await _api.get(
        '/discover',
        query: {'filter': filterName, 'limit': limit},
      );
      return _parseSeriesList(data['series']);
    });
  }

  /// One page of the Discover lists. The catalogue holds over a thousand
  /// series and the server caps a page at 100, so the tabs page through it
  /// with offset/total/hasMore instead of showing only the first 100 forever.
  Future<ApiResult<DiscoverPage>> fetchDiscoverPage(DiscoverFilter filter,
      {int limit = 60, int offset = 0}) {
    return apiGuard(() async {
      final filterName = switch (filter) {
        DiscoverFilter.popular || DiscoverFilter.categories => 'popular',
        DiscoverFilter.latest => 'latest',
        DiscoverFilter.ranking => 'ranking',
      };
      final data = await _api.get(
        '/discover',
        query: {'filter': filterName, 'limit': limit, 'offset': offset},
      );
      final items = _parseSeriesList(data['series']);
      final total = (data['total'] as num?)?.toInt() ?? items.length;
      final hasMore = data['hasMore'] == true ||
          (items.isNotEmpty && offset + items.length < total);
      return DiscoverPage(items: items, total: total, hasMore: hasMore);
    });
  }

  /// A curated "For You" feed for the Shorts tab.
  Future<ApiResult<List<SeriesModel>>> fetchForYou({int limit = 40}) {
    return apiGuard(() async {
      final data = await _api.get('/for-you', query: {'limit': limit});
      return _parseSeriesList(data['series']);
    });
  }

  /// Round 4: one page of the vertical Shorts feed (GET /shorts, cursor
  /// pagination). A failed page is an [ApiFailure] — the tab renders its
  /// error state instead of mistaking the failure for an empty feed.
  Future<ApiResult<ShortsPage>> fetchShorts({String? cursor, int limit = 20}) {
    return apiGuard(() async {
      final data = await _api.get('/shorts', query: {
        'limit': limit,
        if (cursor != null) 'cursor': cursor,
      });
      return parseShortsPage(data);
    });
  }

  /// One search response: the ranked series, the suggestion labels for the
  /// query box, and the sort the server actually applied (it falls back to
  /// relevance when a sort is not enabled in the dashboard).
  Future<ApiResult<SearchPage>> searchSeries(String query,
      {int limit = 40, String sort = 'relevance'}) {
    final q = query.trim();
    if (q.isEmpty) {
      return Future.value(
          const ApiSuccess(SearchPage(series: [], suggestions: [])));
    }
    return apiGuard(() async {
      final data = await _api.get(
        '/search',
        query: {'q': q, 'limit': limit, 'sort': sort},
      );
      final sug = data['suggestions'];
      return SearchPage(
        series: _parseSeriesList(data['series']),
        suggestions: sug is List ? sug.map((e) => '$e').toList() : const [],
        sort: '${data['sort'] ?? sort}',
      );
    });
  }

  // ---------------------------------------------------------------------------
  // Home feed
  // ---------------------------------------------------------------------------

  Future<ApiResult<List<HomeSectionModel>>> fetchHomeSections(
      {String locale = 'en'}) {
    return apiGuard(() async {
      final data = await _api.get('/home', query: {'locale': locale});
      final sections = data['sections'];
      if (sections is! List) return <HomeSectionModel>[];

      return sections
          .whereType<Map>()
          .map((s) {
            final map = Map<String, dynamic>.from(s);
            final items = _parseSeriesList(map['series']);
            return HomeSectionModel.fromJson(map, items: items);
          })
          .where((s) => !s.isEmpty)
          .toList();
    });
  }

  // ---------------------------------------------------------------------------
  // Episodes
  // ---------------------------------------------------------------------------

  Future<ApiResult<List<EpisodeModel>>> fetchEpisodes(String seriesId) {
    return apiGuard(() async {
      final data = await _api.get('/series/$seriesId/episodes');
      return _parseEpisodeList(data['episodes']);
    });
  }

  /// Derives seasons from the series episode list (no dedicated seasons endpoint).
  Future<ApiResult<List<SeasonModel>>> fetchSeasons(String seriesId) async {
    final res = await fetchEpisodes(seriesId);
    return res.map((episodes) => _seasonsFromEpisodes(seriesId, episodes));
  }

  /// Finds [episodeId] in the episodes list for [seriesId] when provided.
  /// A success with a null value means the episode is not in the list;
  /// a failure means the list itself could not be loaded.
  Future<ApiResult<EpisodeModel?>> fetchEpisode(
    String episodeId, {
    String? seriesId,
  }) async {
    if (seriesId == null || seriesId.isEmpty) {
      return const ApiSuccess(null);
    }
    final res = await fetchEpisodes(seriesId);
    return res.map((episodes) {
      for (final e in episodes) {
        if (e.id == episodeId) return e;
      }
      return null;
    });
  }

  /// Fetches the playable stream URL for an episode in [lang] (null = original
  /// track). Returns null when the caller is not entitled (server enforces
  /// VIP / coin unlock).
  Future<String?> getEpisodeVideoUrl(String episodeId, {String? lang}) async {
    return (await resolveEpisodeVideoUrl(episodeId, lang: lang)).url;
  }

  /// Like [getEpisodeVideoUrl] but classifies failures (SIM-A F3): a
  /// 401/UNAUTHORIZED (no session, or a session the server rejected) is
  /// reported as [PlaybackFailure.unauthorized] so callers can prompt for
  /// sign-in instead of collapsing it into the generic load failure.
  /// Entitlement failures (403 VIP_REQUIRED / EPISODE_LOCKED) stay
  /// [PlaybackFailure.other] — those callers are already signed in.
  Future<PlaybackUrlResult> resolveEpisodeVideoUrl(String episodeId,
      {String? lang}) async {
    try {
      final data = await _api.get(
        '/episodes/$episodeId/playback',
        query: lang != null && lang.isNotEmpty ? {'lang': lang} : null,
      );
      return PlaybackUrlResult(url: rewriteMediaUrl(preferredPlaybackUrl(data)));
    } catch (e) {
      return PlaybackUrlResult(failure: playbackFailureForError(e));
    }
  }

  // ---------------------------------------------------------------------------
  // Series detail
  // ---------------------------------------------------------------------------

  Future<ApiResult<SeriesDetailData?>> fetchSeriesDetail(String seriesId) {
    return apiGuard(() async {
      final detail = await _api.get('/series/$seriesId');
      final seriesRaw = detail['series'];
      if (seriesRaw is! Map) return null;
      final series = SeriesModel.fromJson(Map<String, dynamic>.from(seriesRaw));

      // A failed episode load fails the detail: half a detail screen is
      // worse than an honest error state with a retry.
      final episodes = (await fetchEpisodes(seriesId)).requireValue;
      final seasons = _seasonsFromEpisodes(seriesId, episodes);
      final cast = _parseCastList(detail['cast']);
      final related = _parseSeriesList(detail['related']);

      return SeriesDetailData(
        series: series,
        seasons: seasons,
        episodes: episodes,
        related: related,
        cast: cast,
        isFavorite: (detail['isFavorite'] as bool?) ?? false,
        isFollowing: (detail['isFollowing'] as bool?) ?? false,
        isLiked: (detail['isLiked'] as bool?) ?? false,
        resumeEpisodeNumber: (detail['resumeEpisodeNumber'] as num?)?.toInt(),
        resumeEpisodeId: detail['resumeEpisodeId'] as String?,
      );
    });
  }

  /// Like / unlike a series. Returns the new like count; a success with a
  /// null value means the server answered without confirming the like.
  Future<ApiResult<int?>> toggleLike(String seriesId, bool like) {
    return apiGuard(() async {
      final data = await _api.post(
        '/series/$seriesId/like',
        data: {'like': like},
      );
      if (data['success'] == true) {
        return (data['likeCount'] as num?)?.toInt();
      }
      return null;
    });
  }

  // ---------------------------------------------------------------------------
  // My List (favorites) + follow
  // ---------------------------------------------------------------------------

  Future<ApiResult<List<SeriesModel>>> fetchFavorites() {
    return apiGuard(() async {
      final data = await _api.get('/me/library/my-list');
      return _parseSeriesList(data['series']);
    });
  }

  Future<ApiResult<bool>> toggleFavorite(String seriesId, bool add) {
    return apiGuard(() async {
      final data = await _api.post(
        '/series/$seriesId/favorite',
        data: {'add': add},
      );
      if (data['success'] == true) return add;
      return false;
    });
  }

  Future<ApiResult<bool>> toggleFollow(String seriesId, bool follow) {
    return apiGuard(() async {
      final data = await _api.post(
        '/series/$seriesId/follow',
        data: {'follow': follow},
      );
      if (data['success'] == true) return follow;
      return false;
    });
  }

  // ---------------------------------------------------------------------------
  // Watch history / continue watching
  // ---------------------------------------------------------------------------

  Future<ApiResult<List<WatchHistoryEntry>>> fetchWatchHistory(
      {int limit = 40}) {
    return apiGuard(() async {
      final data = await _api.get(
        '/me/library/history',
        query: {'limit': limit},
      );
      return _parseHistoryList(data['history']);
    });
  }

  Future<ApiResult<List<WatchHistoryEntry>>> fetchContinueWatching(
      {int limit = 12}) {
    return apiGuard(() async {
      final data = await _api.get(
        '/me/library/continue',
        query: {'limit': limit},
      );
      return _parseHistoryList(data['history']);
    });
  }

  /// Per-episode progress for one series (round 2, S5): watched checkmarks
  /// and per-episode resume positions. A failure is an [ApiFailure] —
  /// callers that fall back to the one-row-per-series history do so
  /// deliberately, at the call site.
  Future<ApiResult<List<EpisodeProgress>>> fetchSeriesEpisodeProgress(
      String seriesId) {
    return apiGuard(() async {
      final data = await _api.get('/me/library/history/series/$seriesId');
      final rows = data['episodes'];
      if (rows is! List) return <EpisodeProgress>[];
      return rows
          .whereType<Map>()
          .map((r) => EpisodeProgress.fromJson(Map<String, dynamic>.from(r)))
          .where((p) => p.episodeId.isNotEmpty)
          .toList();
    });
  }

  Future<ApiResult<void>> recordWatch({
    required String seriesId,
    String? episodeId,
    required int episodeNumber,
    int positionSeconds = 0,
    int durationSeconds = 0,
    bool completed = false,
  }) {
    return apiGuard(() async {
      await _api.post('/me/watch-history', data: {
        'seriesId': seriesId,
        'episodeId': episodeId,
        'episodeNumber': episodeNumber,
        'positionSeconds': positionSeconds,
        'durationSeconds': durationSeconds,
        'completed': completed,
      });
    });
  }

  Future<ApiResult<void>> incrementView(String type, String id) {
    return apiGuard(() async {
      await _api.post('/content/view', data: {'type': type, 'id': id});
    });
  }

  // ---------------------------------------------------------------------------
  // Coins & rewards
  // ---------------------------------------------------------------------------

  Future<ApiResult<int>> fetchCoinBalance() {
    return apiGuard(() async {
      final data = await _api.get('/me/coins');
      return (data['balance'] as num?)?.toInt() ?? 0;
    });
  }

  Future<ApiResult<RewardsState>> fetchRewardsState() {
    return apiGuard(() async {
      final data = await _api.get('/rewards');
      final daysRaw = data['days'];
      final tasksRaw = data['tasks'];

      final days = <CheckinDay>[];
      if (daysRaw is List) {
        for (final d in daysRaw) {
          if (d is! Map) continue;
          final m = Map<String, dynamic>.from(d);
          days.add(CheckinDay(
            dayIndex: (m['dayIndex'] as num?)?.toInt() ?? 0,
            coins: (m['coins'] as num?)?.toInt() ?? 0,
            claimed: (m['claimed'] as bool?) ?? false,
            isToday: (m['isToday'] as bool?) ?? false,
          ));
        }
      }

      final tasks = <RewardTaskModel>[];
      if (tasksRaw is List) {
        for (final t in tasksRaw) {
          if (t is! Map) continue;
          final m = Map<String, dynamic>.from(t);
          tasks.add(RewardTaskModel.fromJson(
            m,
            completed: (m['completed'] as bool?) ?? false,
          ));
        }
      }

      // Phase 2 sections — every block is optional; a Phase-1-shaped payload
      // (or a partially built backend) just leaves the defaults in place.
      var wheel = const WheelState();
      final wheelRaw = data['wheel'];
      if (wheelRaw is Map) {
        wheel = WheelState.fromJson(Map<String, dynamic>.from(wheelRaw));
      }

      final chests = <ChestState>[];
      final chestsRaw = data['chests'];
      if (chestsRaw is List) {
        for (final c in chestsRaw) {
          if (c is! Map) continue;
          chests.add(ChestState.fromJson(Map<String, dynamic>.from(c)));
        }
      }

      var watchTime = const WatchTimeState();
      final watchTimeRaw = data['watchTime'];
      if (watchTimeRaw is Map) {
        watchTime =
            WatchTimeState.fromJson(Map<String, dynamic>.from(watchTimeRaw));
      }

      final missions = <DailyMission>[];
      final missionsRaw = data['missions'];
      if (missionsRaw is List) {
        for (final m in missionsRaw) {
          if (m is! Map) continue;
          missions.add(DailyMission.fromJson(Map<String, dynamic>.from(m)));
        }
      }

      ActiveEventState? activeEvent;
      final eventRaw = data['activeEvent'];
      if (eventRaw is Map) {
        activeEvent =
            ActiveEventState.fromJson(Map<String, dynamic>.from(eventRaw));
      }

      return RewardsState(
        coinBalance: (data['coinBalance'] as num?)?.toInt() ?? 0,
        claimedToday: (data['claimedToday'] as bool?) ?? false,
        currentDay: (data['currentDay'] as num?)?.toInt() ?? 1,
        days: days,
        tasks: tasks,
        wheel: wheel,
        chests: chests,
        watchTime: watchTime,
        missions: missions,
        currentStreak: (data['currentStreak'] as num?)?.toInt() ?? 0,
        xp: (data['xp'] as num?)?.toInt() ?? 0,
        level: (data['level'] as num?)?.toInt() ?? 1,
        nextLevelXp: (data['nextLevelXp'] as num?)?.toInt() ?? 100,
        activeEvent: activeEvent,
        referralCode: (data['referralCode'] as String?) ?? '',
        graceAvailable: (data['graceAvailable'] as bool?) ?? false,
        streakAtRisk: (data['streakAtRisk'] as bool?) ?? false,
        daysSinceLastClaim: (data['daysSinceLastClaim'] as num?)?.toInt(),
        referralApplyBy: data['referralApplyBy'] != null
            ? DateTime.tryParse(data['referralApplyBy'].toString())
            : null,
        hasReferred: (data['hasReferred'] as bool?) ?? false,
      );
    });
  }

  /// Returns coins awarded; a success with a null value means the claim
  /// was refused (already claimed / not eligible), a failure means the
  /// call itself did not get through.
  Future<ApiResult<int?>> claimDailyCheckin() {
    return apiGuard(() async {
      final data = await _api.post('/rewards/checkin');
      if (data['success'] == true) {
        return (data['coins'] as num?)?.toInt();
      }
      return null;
    });
  }

  /// Opens a rewarded-ad session on the server (F6 client follow-up,
  /// C2 (f)): POST /rewards/ad/session mints the single-use token the
  /// claim must present. Called when a rewarded ad starts (AdmobService
  /// fires it as the ad is shown); the token's age is the server's dwell
  /// evidence, so it must be minted at ad start, never at claim time.
  /// Best-effort: on failure the stored token is cleared and the claim
  /// proceeds without one — against MockApi that is fine (the mock claim
  /// ignores tokens), and against the real server the claim then fails
  /// honestly instead of paying out on a bare POST.
  Future<void> beginAdSession() async {
    final result = await apiGuard(() async {
      final data = await _api.post('/rewards/ad/session');
      if (data['success'] == true) {
        return data['adToken'] as String?;
      }
      return null;
    });
    _adSessionToken = result.valueOrNull;
  }

  /// Credits coins after a rewarded ad. Returns the coins granted, or a
  /// successful null if the daily limit was hit; a failure means the coins
  /// were not credited and the reason is on the error (offline/timeout, or a
  /// refused session token).
  ///
  /// The `amount` argument is a dev-build number only. The real server
  /// ignores it: `backend/src/routes.js` pays `sAdAmount()` from the settings
  /// store, per claim, and caps by `sAdCap()` — proven against a running
  /// server, where an amount of 999999 still credited the store's 7, then 3
  /// after the store was changed to 3. MockApi is the only place `amount`
  /// means anything (mock_api.dart:1055), which is what makes the dev flow
  /// pay the configured number. Do not treat the client value as a payout.
  ///
  /// Presents the session token minted by [beginAdSession] when one is held.
  /// The token is single-use, so it is dropped once the claim has actually
  /// settled — the server answered, either way. It used to be dropped before
  /// the POST, which lost the token whenever the request never reached the
  /// server: the user had watched the ad, the credit failed, and the retry
  /// could only ever be a bare claim the server refuses.
  Future<ApiResult<int?>> claimAdReward(int amount) async {
    final token = _adSessionToken;
    final result = await apiGuard(() async {
      final data = await _api.post('/rewards/ad', data: {
        'amount': amount,
        if (token != null) 'adToken': token,
      });
      if (data['success'] == true) {
        return (data['coins'] as num?)?.toInt();
      }
      return null;
    });
    final settled = result.isSuccess || result.errorOrNull?.statusCode != null;
    if (settled) _adSessionToken = null;
    return result;
  }

  /// A tapped lantern. Returns {coins, balance} when a coin was granted,
  /// or a successful null when the daily lantern cap is reached.
  Future<ApiResult<({int coins, int balance})?>> claimLanternCoin() {
    return apiGuard(() async {
      final data = await _api.post('/rewards/lantern');
      if (data['success'] == true) {
        return (
          coins: (data['coins'] as num?)?.toInt() ?? 1,
          balance: (data['balance'] as num?)?.toInt() ?? 0
        );
      }
      return null;
    });
  }

  /// Coin bubble payout, idempotent per [sourceId]. A successful null
  /// means no grant; a failure means the caller should retry (the bubble
  /// layer keys its retry on exactly this distinction).
  /// [duplicate] is true for a replayed bubble.
  Future<ApiResult<({int coins, int balance, bool duplicate})?>>
      claimBubbleCoins({required String sourceId, required int points}) {
    return apiGuard(() async {
      final data = await _api.post('/rewards/bubble',
          data: {'sourceId': sourceId, 'points': points});
      if (data['success'] == true) {
        return (
          coins: (data['coins'] as num?)?.toInt() ?? 0,
          balance: (data['balance'] as num?)?.toInt() ?? 0,
          duplicate: data['duplicate'] == true
        );
      }
      return null;
    });
  }

  /// Records that the viewer did what a reward task asks for, for the tasks
  /// whose action leaves no other trace on the server (opening the store
  /// listing, switching notifications on). The claim endpoint reads this row
  /// and refuses the payout without it, so this is the app's own account of a
  /// real action, not a flag the claim screen sets.
  Future<ApiResult<bool>> recordTaskEvidence(String slug) {
    return apiGuard(() async {
      final data = await _api.post('/rewards/tasks/$slug/evidence');
      return data['success'] == true;
    });
  }

  Future<ApiResult<int?>> completeRewardTask(String slug) {
    return apiGuard(() async {
      final data = await _api.post('/rewards/tasks/$slug/complete');
      if (data['success'] == true) {
        return (data['coins'] as num?)?.toInt();
      }
      return null;
    });
  }

  // ---------------------------------------------------------------------------
  // Phase 2 economy: wheel, chests, watch-time, missions, referrals, shares
  // ---------------------------------------------------------------------------

  /// Spin the rewards wheel. The server decides the outcome — the returned
  /// [WheelSpinResult.segmentIndex] is where the client animation must land.
  /// A successful null means the spin was refused (no spins left,
  /// insufficient coins); a failure means the call did not get through.
  Future<ApiResult<WheelSpinResult?>> spinWheel() {
    return apiGuard(() async {
      final data = await _api.post('/rewards/wheel/spin');
      if (data['success'] == true) {
        return WheelSpinResult.fromJson(data);
      }
      return null;
    });
  }

  /// Settles the spin the wheel just stopped on: the prize is credited here,
  /// after the animation, not when the spin request returned. Returns the coins
  /// actually credited (zero when nothing was owed).
  Future<ApiResult<int?>> settleWheel() {
    return apiGuard(() async {
      final data = await _api.post('/rewards/wheel/settle');
      if (data['success'] == true) {
        return (data['coins'] as num?)?.toInt();
      }
      return null;
    });
  }

  /// Claim an unlocked treasure chest. Returns coins awarded, or a
  /// successful null when the claim was refused.
  Future<ApiResult<int?>> claimChest(String id) {
    return apiGuard(() async {
      final data = await _api.post('/rewards/chests/$id/claim');
      if (data['success'] == true) {
        return (data['coins'] as num?)?.toInt();
      }
      return null;
    });
  }

  /// Claim coins earned from today's watch time. Returns coins, or a
  /// successful null when there was nothing to claim.
  Future<ApiResult<int?>> claimWatchTime() {
    return apiGuard(() async {
      final data = await _api.post('/rewards/watch-time/claim');
      if (data['success'] == true) {
        return (data['coins'] as num?)?.toInt();
      }
      return null;
    });
  }

  /// Claim a completed daily mission. Returns coins awarded, or a
  /// successful null when the claim was refused.
  Future<ApiResult<int?>> claimMission(String slug) {
    return apiGuard(() async {
      final data = await _api.post('/rewards/missions/$slug/claim');
      if (data['success'] == true) {
        return (data['coins'] as num?)?.toInt();
      }
      return null;
    });
  }

  /// Apply someone else's referral code. Returns the bonus coins, or a
  /// successful null when the code was refused (or empty — no call made).
  Future<ApiResult<ReferralOutcome>> applyReferral(String code) async {
    final trimmed = code.trim();
    if (trimmed.isEmpty) {
      return const ApiSuccess(
          ReferralOutcome.refused(ReferralFailure.invalidCode));
    }
    final result = await apiGuard(() async {
      final data = await _api.post('/auth/referral', data: {'code': trimmed});
      if (data['success'] == true) {
        return ReferralOutcome.applied((data['coins'] as num?)?.toInt() ?? 0);
      }
      return ReferralOutcome.refused(
          referralFailureFromCode('${data['code'] ?? ''}') ??
              ReferralFailure.invalidCode);
    });
    // The server also refuses with an HTTP error carrying its code
    // (409 ALREADY_REFERRED, 403 REFERRAL_WINDOW_CLOSED, 400 INVALID_CODE).
    // Keep that cause instead of reporting every one of them as a bad code,
    // and keep a transport failure distinct from a refusal: telling someone
    // their code is invalid when the request never left the device is wrong.
    if (result is ApiFailure<ReferralOutcome>) {
      final error = result.error;
      final cause = referralFailureFromCode(error.code);
      return ApiSuccess(ReferralOutcome.refused(cause ??
          (error.statusCode == null ? ReferralFailure.network
              : ReferralFailure.invalidCode)));
    }
    return result;
  }

  /// Fire-and-forget share ping so the server can credit share missions.
  /// The outcome is an [ApiResult] like everything else; callers that
  /// fire-and-forget simply do not await it.
  Future<ApiResult<void>> shareSeries(String seriesId) {
    return apiGuard(() async {
      await _api.post('/content/share', data: {'seriesId': seriesId});
    });
  }

  /// Companion accessory purchase: debits the one real balance.
  /// On success the raw result map ({success, balance} on a grant). A
  /// refusal the server *answered* (e.g. INSUFFICIENT_COINS) arrives as an
  /// [ApiFailure] whose [ApiError] carries the server code and message —
  /// the same details the old failure map carried.
  Future<ApiResult<Map<String, dynamic>>> purchaseAccessory(
      String itemId, int cost) {
    return apiGuard(() async {
      return await _api.post('/accessories/purchase',
          data: {'itemId': itemId, 'cost': cost});
    });
  }

  /// Attempt to unlock an episode with coins. On success, the unlock
  /// result map. A server refusal arrives as an [ApiFailure] whose
  /// [ApiError] carries the server code and message.
  Future<ApiResult<Map<String, dynamic>>> unlockEpisode(String episodeId) {
    return apiGuard(() async {
      return await _api.post('/episodes/$episodeId/unlock');
    });
  }

  // ---------------------------------------------------------------------------
  // Notifications
  // ---------------------------------------------------------------------------

  Future<ApiResult<int>> fetchUnreadNotificationCount() {
    return apiGuard(() async {
      final data = await _api.get('/notifications');
      return (data['unread'] as num?)?.toInt() ?? 0;
    });
  }

  // ---------------------------------------------------------------------------
  // Arena: the round is issued and settled by the server
  // ---------------------------------------------------------------------------

  /// Today's Arena round, issued by the server.
  ///
  /// GET /arena/opponents does two jobs: it answers with the cast, and it
  /// ISSUES the match. POST /arena/matches/settle accepts only a match the
  /// server issued, so a round that never asks here cannot be paid at all - it
  /// answers 409 MATCH_NOT_ISSUED. That is why this call comes before the round
  /// and not at the end of it.
  /// The Coin Thief's state, from the server's own machine.
  ///
  /// The machine is lazy on read: this call rolls the day, opens the window,
  /// resolves an expired one, pays a win or strikes a miss, and answers the
  /// state with the account balance it just wrote. The client used to run its
  /// own copy of that machine over a device-local ledger, so the coins it paid
  /// never reached the account. Rates and the 85% completion threshold are the
  /// server's config (hero.thief.*); nothing is passed from here.
  Future<ApiResult<Map<String, dynamic>>> fetchThiefState() {
    return apiGuard(() async => await _api.post('/thief/state'));
  }

  Future<ApiResult<ArenaRound>> fetchArenaRound(
      {String? tab, String? charId}) {
    return apiGuard(() async {
      final query = <String, dynamic>{};
      if (tab != null && tab.isNotEmpty) query['tab'] = tab;
      if (charId != null && charId.isNotEmpty) query['charId'] = charId;
      final data = await _api.get('/arena/opponents',
          query: query.isEmpty ? null : query);
      return ArenaRound.fromJson(data);
    });
  }

  /// Settles a round the server issued.
  ///
  /// The response carries what the round actually paid: `coins`, `balance`,
  /// `outcome`, `countedViews`, `minutes`, `ladderPoints`, `coinsToday`,
  /// `ceiling`, and `duplicate` when the same round is settled twice (it then
  /// pays nothing and repeats the original numbers). The request's own outcome
  /// and view count are accepted by the server and ignored: it derives both
  /// from its own credited-watch ledger.
  Future<ApiResult<Map<String, dynamic>>> settleArenaMatch({
    required String roundKey,
    required String opponentId,
    required String charId,
    required String mode,
  }) {
    return apiGuard(() async {
      return await _api.post('/arena/matches/settle', data: {
        'roundKey': roundKey,
        'sourceId': 'arena-round:$roundKey',
        'opponentId': opponentId,
        'charId': charId,
        'mode': mode,
      });
    });
  }

  Future<ApiResult<List<UserNotificationModel>>> fetchNotifications() {
    return apiGuard(() async {
      final data = await _api.get('/notifications');
      final items = data['items'];
      if (items is! List) return <UserNotificationModel>[];
      return items
          .whereType<Map>()
          .map((e) => _notificationFromJson(Map<String, dynamic>.from(e)))
          .toList();
    });
  }

  Future<ApiResult<void>> markNotificationRead(String id) {
    return apiGuard(() async {
      await _api.post('/notifications/read', data: {
        'ids': [id],
      });
    });
  }

  Future<ApiResult<void>> markAllNotificationsRead() {
    return apiGuard(() async {
      await _api.post('/notifications/read');
    });
  }
  /// Removes ONE series from the watch history — its shelf row and, server
  /// side, its per-episode progress. Returns false on any failure so the
  /// caller can restore the item and say so.
  Future<bool> removeWatchHistoryEntry(String seriesId) async {
    try {
      final data = await _api.delete('/me/library/history/$seriesId');
      return data['success'] == true;
    } catch (_) {
      return false;
    }
  }

  /// Clears the WHOLE watch history. Returns false on any failure.
  Future<bool> clearWatchHistory() async {
    try {
      final data = await _api.delete('/me/library/history');
      return data['success'] == true;
    } catch (_) {
      return false;
    }
  }

}

/// One page of a paged Discover list (see DramaService.fetchDiscoverPage).
class DiscoverPage {
  final List<SeriesModel> items;
  final int total;
  final bool hasMore;

  const DiscoverPage(
      {required this.items, required this.total, required this.hasMore});

}
