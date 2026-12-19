import 'zt.dart';
import 'dart:math' as math;

/// Dashboard-tunable settings added in build 1.1.0. They arrive inside
/// `GET /config` under the key `hero` (server setting `hero_json`, edited in
/// the admin dashboard, tab "Hero settings"). Every value has a documented
/// default here, used when the API is down or a key is missing, so nothing
/// breaks offline. The offline mock serves the same `hero` block from
/// assets/mock/config.json, so offline and remote look identical to the app.
class HeroConfig {
  HeroConfig._();

  static Map<String, dynamic> _m = const {};

  static void apply(Object? hero) {
    _m = hero is Map ? Map<String, dynamic>.from(hero) : const {};
  }

  static Map<String, dynamic> _sec(String k) {
    final v = _m[k];
    return v is Map ? Map<String, dynamic>.from(v) : const {};
  }

  static int _int(Map<String, dynamic> s, String k, int d,
      {int min = 0, int max = 1000000000}) {
    final v = s[k];
    final n = v is num ? v.toInt() : int.tryParse('${v ?? ''}');
    return (n ?? d).clamp(min, max);
  }

  /// Like [_int], but an out-of-range value falls back to the default instead
  /// of being clamped. The server does the same for the economy settings
  /// (`Number.isInteger(v) && v >= lo && v <= hi ? v : d`), so the app and the
  /// server must not disagree: a dashboard typo has to land on the default,
  /// not on a different number in each place.
  static int _intOr(Map<String, dynamic> s, String k, int d,
      {int min = 0, int max = 1000000000}) {
    final v = s[k];
    final n = v is num ? v.toInt() : int.tryParse('${v ?? ''}');
    if (n == null) return d;
    return (n < min || n > max) ? d : n;
  }

  static bool _bool(Map<String, dynamic> s, String k, bool d) {
    final v = s[k];
    return v is bool ? v : d;
  }

  static String _str(Map<String, dynamic> s, String k, String d) {
    final v = '${s[k] ?? ''}'.trim();
    return v.isEmpty ? d : v;
  }

  static double _dblOr(Map<String, dynamic> s, String k, double d,
      {double min = 0, double max = 1000000}) {
    final v = s[k];
    final n = v is num ? v.toDouble() : double.tryParse('${v ?? ''}');
    if (n == null) return d;
    return (n < min || n > max) ? d : n;
  }

  // ---- Social (default: the owner's pages) ----
  // The owner's own pages, supplied by him on 2026-12-06. The Facebook URL is
  // used exactly as he sent it; the Instagram one drops the ?bqrl= share
  // artefact and keeps the canonical profile URL his path names.
  static const String defaultFacebook =
      'https://www.facebook.com/share/1L4Ga7uSQS/';
  static const String defaultInstagram =
      'https://www.instagram.com/heroapp2026';
  static String get facebookUrl =>
      _str(_sec('social'), 'facebook', defaultFacebook);
  static String get instagramUrl =>
      _str(_sec('social'), 'instagram', defaultInstagram);
  static const String instagramHandle = '@heroapp2026';

  // ---- Login providers (dashboard: enable/disable; keys live on the server) ----
  // First release ships guest, email and Google. Apple and the Chinese
  // providers stay in the code and in the dashboard, switched off until the
  // owner can enable them; a provider that is off is not drawn at all.
  static const Map<String, bool> loginDefaults = {
    'guest': true,
    'email': true,
    'google': true,
    'apple': false,
    'wechat': false,
    'qq': false,
    'weibo': false,
    'douyin': false,
  };
  static const providers = [
    'guest',
    'email',
    'google',
    'apple',
    'wechat',
    'qq',
    'weibo',
    'douyin',
  ];
  static bool loginEnabled(String p) =>
      _bool(_sec('login'), '${p}Enabled', loginDefaults[p] ?? false);

  /// Public app id/client key for [p]. Empty = not configured, the button then
  /// says so honestly instead of pretending to sign in.
  static String loginKey(String p) => _str(_sec('login'), '${p}AppId', '');

  // ---- Search (dashboard: Hero settings > search) ----
  static const List<String> allSearchSorts = [
    'relevance',
    'newest',
    'rating',
    'views'
  ];

  /// Sort buttons the search screen shows, in order. Default: all four.
  static List<String> get searchSorts {
    final v = _sec('search')['enabledSorts'];
    final raw = v is List ? v.map((e) => '$e') : '${v ?? ''}'.split(',');
    final list = raw
        .map((e) => e.trim().toLowerCase())
        .where(allSearchSorts.contains)
        .toList();
    return list.isEmpty ? List<String>.from(allSearchSorts) : list;
  }

  /// Sort used when the viewer opens search. Falls back to relevance.
  static String get searchDefaultSort {
    final v = _str(_sec('search'), 'defaultSort', 'relevance');
    return allSearchSorts.contains(v) && searchSorts.contains(v)
        ? v
        : 'relevance';
  }

  static bool get searchSuggestionsEnabled =>
      _bool(_sec('search'), 'suggestionsEnabled', true);
  static int get searchMaxSuggestions =>
      _int(_sec('search'), 'maxSuggestions', 6, min: 0, max: 20);

  /// Whether the caller is drawing Chinese. Takes the locale the caller named
  /// and falls back to the process-wide one, the seasonTier shape: every getter
  /// below that carries copy takes a localeName for the same reason.
  static bool _zh(String? localeName) => (localeName ?? ZT.code) == 'zh';

  /// Label for a sort key, shown on the chips.
  static String searchSortLabel(String key, {String? localeName}) {
    final zh = _zh(localeName);
    return switch (key) {
      'newest' => zh ? '最新' : 'Newest',
      'rating' => zh ? '评分最高' : 'Top rated',
      'views' => zh ? '观看最多' : 'Most watched',
      _ => zh ? '最佳匹配' : 'Best match',
    };
  }

  // ---- Network states (dashboard: Hero settings > network) ----
  /// Shown instead of an empty screen when the phone has no connection.
  static String networkOfflineTitle({String? localeName}) => _str(
      _sec('network'),
      'offlineTitle',
      _zh(localeName) ? '无网络连接' : 'No internet connection');
  static String networkOfflineBody({String? localeName}) => _str(
      _sec('network'),
      'offlineBody',
      _zh(localeName)
          ? '请检查网络连接，然后点“重试”。你的金币和进度都是安全的。'
          : 'Check your connection, then tap Retry. Your coins and progress are safe.');

  /// Shown when a request keeps timing out (slow mobile data, weak Wi-Fi).
  static String networkSlowTitle({String? localeName}) => _str(
      _sec('network'),
      'slowTitle',
      _zh(localeName) ? '网络连接较慢' : 'Slow connection');
  static String networkSlowBody({String? localeName}) => _str(
      _sec('network'),
      'slowBody',
      _zh(localeName)
          ? '加载时间太长了。请到信号更好的地方再试一次。'
          : 'This is taking too long. Try again where the signal is better.');

  /// Shown when the server itself answered with an error.
  static String networkServerTitle({String? localeName}) => _str(
      _sec('network'),
      'serverTitle',
      _zh(localeName) ? '加载失败' : 'Could not load');
  static String networkServerBody({String? localeName}) => _str(
      _sec('network'),
      'serverBody',
      _zh(localeName)
          ? '我们这边出了点问题。请稍后再试。'
          : 'Something went wrong on our side. Try again in a moment.');
  static String networkRetryLabel({String? localeName}) =>
      _str(_sec('network'), 'retryLabel', _zh(localeName) ? '重试' : 'Retry');

  /// A request still running after this many seconds is reported as slow.
  static int get networkSlowSeconds =>
      _int(_sec('network'), 'slowSeconds', 8, min: 3, max: 120);

  // ---- Paywall honesty (dashboard: Hero settings > paywall) ----
  /// Real end of a running promotion (ISO-8601, e.g. 2026-12-05T23:59:00Z).
  /// Empty or already past = the paywall shows no countdown at all: urgency is
  /// only ever shown when the owner actually set a deadline.
  static DateTime? get paywallOfferEndsAt {
    final raw = _str(_sec('paywall'), 'offerEndsAt', '');
    if (raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }

  /// Time left on [paywallOfferEndsAt], or null when there is none left.
  static Duration? get paywallOfferRemaining {
    final ends = paywallOfferEndsAt;
    if (ends == null) return null;
    final left = ends.difference(DateTime.now());
    return left.inSeconds <= 0 ? null : left;
  }

  /// Optional social-proof line. Empty by default: no statistic is printed on
  /// the paywall until the owner supplies a real one in the dashboard.
  static String get paywallSocialProof =>
      _str(_sec('paywall'), 'socialProof', '');

  // ---- Episode price ladder + unlocking ----
  /// His ladder, in his own numbers: after the free episodes the first three
  /// paid episodes cost 45, the next three 60, and every paid episode after that
  /// 45. Positional, not a percentage of the series, and it slides with the free
  /// count so the first paid episode is always the first price here. When the
  /// list runs out the last price repeats: a long series must not keep paying
  /// the peak price, which would read as a penalty for length.
  static const List<int> defaultPaidPrices = [45, 45, 45, 60, 60, 60, 45];

  static List<int> get paidPrices {
    final v = _sec('unlock')['ladder'];
    if (v is List && v.isNotEmpty) {
      final out = <int>[];
      for (final e in v) {
        if (e is num) {
          out.add(e.toInt());
        } else if (e is Map && e['price'] is num) {
          // The old percentage-band rows, read in order so an untouched
          // dashboard keeps pricing episodes instead of falling back silently.
          out.add((e['price'] as num).toInt());
        }
      }
      final valid = out.where((p) => p >= 0).toList();
      if (valid.isNotEmpty) return valid;
    }
    return defaultPaidPrices;
  }

  static int get freeEpisodes =>
      _int(_sec('unlock'), 'freeEpisodes', 3, max: 1000);
  static bool get sequentialUnlock => _bool(_sec('unlock'), 'sequential', true);

  /// Price in coins of episode [n] of [total]. 0 for free episodes.
  ///
  /// [total] no longer affects the price: the ladder is positional among paid
  /// episodes, which is what the owner's numbers describe. It stays in the
  /// signature because every caller already has it and a series length is still
  /// the right thing to log next to a price.
  static int episodePrice(int n, int total,
      {List<int>? pricesOverride, int? free}) {
    final f = free ?? freeEpisodes;
    if (n <= f) return 0;
    final prices = pricesOverride ?? paidPrices;
    if (prices.isEmpty) return 0;
    final pos = n - f; // 1 for the first paid episode
    return prices[math.min(pos - 1, prices.length - 1)];
  }

  // ---- Ads ----
  /// First episode that may show an interstitial (default 3).
  static int get adsFromEpisode =>
      _int(_sec('ads'), 'fromEpisode', 3, min: 1, max: 1000);

  /// 'mid' (default) = once at a random moment inside the
  /// episode; 'break' = at the end of the episode. At most one per episode.
  static String get adPlacement => _str(_sec('ads'), 'placement', 'mid');

  /// AdMob units from the dashboard (`hero.ads.interstitialUnit` /
  /// `rewardedUnit`, Android). Empty = fall back to the server app config,
  /// then to Google's public TEST units. The AdMob *app id* lives in the
  /// Android manifest (`admob_app_id` string) and must be set at build time.
  static String get interstitialUnit =>
      _str(_sec('ads'), 'interstitialUnit', '');
  static String get rewardedUnit => _str(_sec('ads'), 'rewardedUnit', '');
  static String get bannerUnit => _str(_sec('ads'), 'bannerUnit', '');
  static int get rewardedCoins =>
      _int(_sec('ads'), 'rewardedCoins', 20, max: 1000);

  /// Rewarded ads per day. One source: the server applies hero.ads.* first, then its older Economy settings.
  static int get rewardedDailyAds =>
      _int(_sec('ads'), 'rewardedDailyAds', 5, max: 100);

  /// How many browsing image ads (the picture ad on Home) may show in one
  /// app session. Default 1: the five-second repeat that made the app look
  /// cheap is a defect, not a setting anyone should ship.
  static int get imageAdMaxPerSession =>
      _intOr(_sec('ads'), 'imageMaxPerSession', 1, min: 1, max: 5);

  /// Minutes between two browsing image ads. Default 10.
  static int get imageAdMinGapMinutes =>
      _intOr(_sec('ads'), 'imageMinGapMinutes', 10, min: 10, max: 1440);

  // ---- Subscription split ----
  static bool get subNoAds => _bool(_sec('subscription'), 'noAds', true);
  static bool get subUnlockAll =>
      _bool(_sec('subscription'), 'unlockAll', true);
  static bool get subHdQuality =>
      _bool(_sec('subscription'), 'hdQuality', true);
  static bool get subBonusCoins =>
      _bool(_sec('subscription'), 'bonusCoinsMultiplier', true);

  /// Whether the catalogue actually carries VIP-only series/episodes
  /// (the model's `isVipOnly` flag). Default false: the shipped
  /// catalogue flags nothing VIP-only, so the paywall must not promise
  /// the VIP-only perk until the owner enables this alongside real
  /// VIP-only content.
  static bool get subVipOnly => _bool(_sec('subscription'), 'vipOnly', false);

  // ---- Games economy (Snake, Match-3, and Arena when it awards) ----
  // One shared pot: one points-per-coin rate and one daily cap, both set from
  // the dashboard (`hero.snake.pointsPerCoin` / `hero.snake.dailyCapCoins`).
  // The section keeps its historical name so existing saved config keeps
  // working; `game*` below is the name new code should use.
  static int get snakePointsPerCoin =>
      _intOr(_sec('snake'), 'pointsPerCoin', 15, min: 1, max: 100000);
  static int get snakeDailyCapCoins =>
      _intOr(_sec('snake'), 'dailyCapCoins', 120, min: 0, max: 100000);

  /// Hour (0-23, device-local) at which the daily games cap resets.
  static int get snakeResetHour =>
      _intOr(_sec('snake'), 'resetHour', 0, max: 23);
  static bool get snakeEnabled => _bool(_sec('snake'), 'enabled', true);

  /// Points needed for one coin. Default 15, dashboard-controlled.
  static int get gamePointsPerCoin => snakePointsPerCoin;

  /// Coins a player can earn from games (Snake, Match-3, Arena) per day.
  /// Default 120, dashboard-controlled, shared by every game.
  static int get gameDailyCapCoins => snakeDailyCapCoins;

  /// Local hour at which the shared daily cap resets. Default 0.
  static int get gameResetHour => snakeResetHour;

  /// Coins for a round of [score] points (pure; shared by UI, mock and tests).
  static int snakeCoinsFor(int score, {int? pointsPerCoin}) =>
      score ~/ (pointsPerCoin ?? snakePointsPerCoin);

  /// Same maths under the shared name, for code that is not about Snake.
  static int gameCoinsFor(int score, {int? pointsPerCoin}) =>
      snakeCoinsFor(score, pointsPerCoin: pointsPerCoin);

  // ---- World picker ----
  /// Classic shown as one large card above the character worlds (default true).
  static bool get classicOnTop => _bool(_sec('worlds'), 'classicOnTop', true);

  // ---- Share ----
  static String get shareBase =>
      _str(_sec('share'), 'baseUrl', 'https://www.herodramaapp.com');
  static String shareText({String? localeName}) => _str(
      _sec('share'),
      'text',
      _zh(localeName) ? '在 HERO Drama 观看' : 'Watch this on HERO Drama');

  // ---- Notifications (types switchable from the dashboard) ----
  /// OneSignal app id from the dashboard (`hero.push.appId`); used when the app config and remote config have none.
  // ---- Weather art ----
  // weather.art  'pack' = Muse's lightning layered over the drawn storm
  // (default, the one effect the owner approved), 'drawn' = drawn weather only.
  // Every other kind is drawn in code either way.
  static String get weatherArt {
    final v = _str(_sec('weather'), 'art', 'pack').toLowerCase();
    return v == 'drawn' ? 'drawn' : 'pack';
  }

  static Map<String, dynamic> get _cloudsSec {
    final v = _sec('weather')['clouds'];
    return v is Map ? Map<String, dynamic>.from(v) : const {};
  }

  // weather.clouds.art  'pack' = the owner's drifting cloud (default),
  // 'drawn' = the code-painted clouds. Anything else falls back to 'pack'.
  // 'muse' = Muse's four cloud variants (opt-in, owner's cloud stays default).
  static String get cloudArt {
    final v = _str(_cloudsSec, 'art', 'pack').toLowerCase();
    if (v == 'drawn') return 'drawn';
    if (v == 'muse') return 'muse';
    return 'pack';
  }

  // weather.fog.enabled  Muse's fog layer under the clouds (default off).
  static bool get fogEnabled {
    final v = _sec('weather')['fog'];
    return v is Map && _bool(Map<String, dynamic>.from(v), 'enabled', false);
  }

  // weather.clouds.count  how many clouds drift at once (default 3, 1-4).
  // Out of range falls back to 3, the same way the economy settings do.
  static int get cloudCount => _intOr(_cloudsSec, 'count', 3, min: 1, max: 4);

  // weather.force  a kind name (rain, storm, clouds, snow, petals, sparks) to
  // force the next event, for testing and screenshots. Empty = random by world.
  static String get weatherForce =>
      _str(_sec('weather'), 'force', '').toLowerCase();

  // ---- Companion pack (the five animated characters) ----
  // characters.pack.enabled      false hides every pack character (default on)
  // characters.pack.character    which character is shown (default thunder)
  // characters.pack.moments.<m>  false stops that moment drawing (default on)
  static Map<String, dynamic> get _pack {
    final v = _sec('characters')['pack'];
    return v is Map ? Map<String, dynamic>.from(v) : const {};
  }

  static bool get packEnabled => _bool(_pack, 'enabled', true);

  static String get packCharacter => _str(_pack, 'character', 'thunder');

  // companions.bust   false hides the bust portraits (default on). They are
  // stills, so they degrade to the pack portrait rather than to nothing.
  static bool get bustEnabled {
    final v = _sec('companions')['bust'];
    return v is bool ? v : true;
  }

  static bool packMomentEnabled(String moment) {
    final v = _pack['moments'];
    return v is Map ? _bool(Map<String, dynamic>.from(v), moment, true) : true;
  }

  // ---- Arena (九州擂台) ----
  // Every value below has a documented default and falls back to it when the
  // dashboard is down, the key is missing, or the value is out of range. The
  // Arena is additive: `arena.enabled` false removes its entry point and its
  // screens from the app without a rebuild.
  //
  // Coins: the Arena does not have its own pot. It pays through the shared
  // games pot (gamePointsPerCoin / gameDailyCapCoins above), so no Arena key
  // here can raise a player's daily earnings past the one cap.
  static Map<String, dynamic> get _arena => _sec('arena');

  /// Whole feature switch. Default on. Off = no Arena row on Discover and
  /// every Arena route falls back to Discover.
  static bool get arenaEnabled => _bool(_arena, 'enabled', true);

  static Map<String, dynamic> get _arenaVisuals {
    final v = _arena['visuals'];
    return v is Map ? v.map((k, val) => MapEntry('$k', val)) : const {};
  }

  /// Arena art switches, all default on. Each piece can be turned off from the
  /// dashboard for a weak phone without a rebuild.
  static bool get arenaBackdropEnabled =>
      _bool(_arenaVisuals, 'backdrop', true);
  static bool get arenaSigilsEnabled => _bool(_arenaVisuals, 'sigils', true);

  /// v1 opponents are seeded snapshots only: no live player is involved and
  /// nothing in the UI may imply live player-versus-player. This is a constant
  /// on purpose, not a dashboard key, so no config value can switch on live
  /// PvP before the backend that would serve it exists.
  static const String arenaOpponents = 'seeded';

  /// Challenge rounds a player gets per day. Default 3, dashboard-tunable.
  static int get arenaRoundsPerDay =>
      _intOr(_arena, 'roundsPerDay', 3, min: 0, max: 50);

  /// QA only: `--dart-define=ARENA_EPISODES=1` shortens the round so Settle
  /// and the payout can be reached in a test. 0 (no define) leaves production
  /// behaviour untouched.
  static const int _episodesDefine =
      int.fromEnvironment('ARENA_EPISODES', defaultValue: 0);

  /// Episodes a round is made of. Default 3: short enough that a round
  /// finishes in one sitting, long enough that it has a shape.
  ///
  /// A round is denominated in episodes, not minutes, on purpose: a round that
  /// is a length of time can be won by leaving the app open, which is the
  /// opposite of what the Arena is for. There is no roundMinutes any more.
  static int get arenaEpisodesPerRound => _episodesDefine > 0
      ? _episodesDefine
      : _intOr(_arena, 'episodesPerRound', 3, min: 1, max: 20);

  /// Minutes of a typical episode, used only to price what a round can yield.
  static int get arenaEpisodeMinutes =>
      _intOr(_arena, 'episodeMinutes', 2, min: 1, max: 240);

  /// Power a whole round can yield: every episode's own minutes plus the
  /// completion bonus, at one power per minute. 3 x (2 + 1.5) = 10.5 by
  /// default. The opponent is a fraction of this, so the match keeps its shape
  /// when the round length changes.
  static double get arenaEpisodeYieldPower =>
      arenaEpisodesPerRound *
      (arenaEpisodeMinutes + arenaCompletionBonusMaxSec / 60.0);

  /// Points a watch minute is worth. Default 1 point per minute.
  static int get arenaPointsPerWatchMinute =>
      _intOr(_arena, 'pointsPerWatchMinute', 1, min: 0, max: 1000);

  /// Points a finished episode is worth. Default 10.
  static int get arenaPointsPerEpisode =>
      _intOr(_arena, 'pointsPerEpisode', 10, min: 0, max: 10000);

  /// Points a streak day is worth. Default 5.
  static int get arenaPointsPerStreakDay =>
      _intOr(_arena, 'pointsPerStreakDay', 5, min: 0, max: 10000);

  /// Start hour (device-local) of the x2 power window. Default 19.
  static int get arenaPeakHourStart =>
      _intOr(_arena, 'peakHourStart', 19, max: 23);

  /// End hour of the x2 power window. Default 22. Equal start and end means
  /// no peak window at all, which is the safe reading of a dashboard mistake.
  static int get arenaPeakHourEnd => _intOr(_arena, 'peakHourEnd', 22, max: 24);

  /// Multiplier inside the peak window. Default 2.
  static int get arenaPeakMultiplier =>
      _intOr(_arena, 'peakMultiplier', 2, min: 1, max: 10);

  /// The three modes, each switchable on its own. All default on.
  static Map<String, dynamic> get _arenaModes {
    final v = _arena['modes'];
    return v is Map ? Map<String, dynamic>.from(v) : const {};
  }

  static bool get arenaChallengeEnabled => _bool(_arenaModes, 'challenge', true);
  static bool get arenaLadderEnabled => _bool(_arenaModes, 'ladder', true);
  static bool get arenaGroupsEnabled => _bool(_arenaModes, 'groups', true);

  /// Where the school standings live: 'ranks' (default, the Ranks character
  /// tab) or 'lobby' (a strip on the lobby).
  static String get arenaSchoolStandings {
    final v = _str(_arena, 'schoolStandings', 'ranks').toLowerCase();
    return v == 'lobby' ? 'lobby' : 'ranks';
  }

  /// Length of a season in weeks. Default 4.
  static int get arenaSeasonWeeks =>
      _intOr(_arena, 'seasonWeeks', 4, min: 1, max: 52);

  /// Weekday the season and the weekly board reset, 1 = Monday. Default 1.
  static int get arenaResetWeekday =>
      _intOr(_arena, 'resetWeekday', 1, min: 1, max: 7);

  /// Group memberships one player may have. Default 1 for v1.
  static int get arenaGroupsMax =>
      _intOr(_arena, 'groupsMax', 1, min: 0, max: 10);

  /// Weekly group goal in episodes. Default 500.
  static int get arenaGroupGoalEpisodes =>
      _intOr(_arena, 'groupGoalEpisodes', 500, min: 1, max: 100000);

  /// Seeded demo players used offline and for the snapshot opponents.
  /// Default 60, the number the GDD's demo data set was sized at.
  static int get arenaDemoPlayers =>
      _intOr(_arena, 'demoPlayers', 60, min: 1, max: 500);

  /// The taste quiz on Arena first run. Default on.
  static bool get arenaTasteQuiz => _bool(_arena, 'tasteQuiz', true);

  /// The emote strip. One phrase set shared with the player's preset danmaku.
  static List<String> defaultArenaEmotes({String? localeName}) => _zh(localeName)
      ? ['加油', '好看', '佩服']
      : ['Go!', 'Great', 'Respect'];

  /// The dashboard ships the demo emotes in Chinese. The English UI still has
  /// to read English, so the built-in phrases are translated; any other phrase
  /// is the owner's own wording and is kept as written.
  static const _emoteEn = <String, String>{
    '加油': 'Go!',
    '好看': 'Great',
    '佩服': 'Respect',
    '赞': 'Nice',
  };

  static String _localizedEmote(String s, {String? localeName}) {
    final en = _emoteEn[s];
    return en == null || _zh(localeName) ? s : en;
  }

  static List<String> arenaEmotes({String? localeName}) {
    final v = _arena['emotes'];
    if (v is! List) return defaultArenaEmotes(localeName: localeName);
    final out = v
        .map((e) => _localizedEmote('$e'.trim(), localeName: localeName))
        .where((e) => e.isNotEmpty)
        .take(6)
        .toList(growable: false);
    return out.isEmpty ? defaultArenaEmotes(localeName: localeName) : out;
  }

  /// Fighter display names by pack slug. The dashboard can rename any of them;
  /// an empty or missing name falls back to the built-in one, never to the
  /// slug, so a player card is never blank.
  static const Map<String, String> defaultArenaFighterNames = {
    'thunder': 'Thunder',
    'viper': 'Viper',
    'frost': 'Frost',
    'blaze': 'Blaze',
    'luna': 'Luna',
  };

  static Map<String, dynamic> get _arenaFighters {
    final v = _arena['fighters'];
    return v is Map ? Map<String, dynamic>.from(v) : const {};
  }

  static String arenaFighterName(String slug) {
    final dflt = defaultArenaFighterNames[slug] ?? slug;
    final v = _str(_arenaFighters, slug, dflt);
    // A Chinese-only dashboard name must not reach an English UI.
    if (ZT.code != 'zh' && RegExp(r'[\u3400-\u9fff]').hasMatch(v)) return dflt;
    return v;
  }

  /// Full fighter name map for the five pack characters, dashboard overrides
  /// applied on top of the defaults.
  static Map<String, String> get arenaFighterNames {
    final out = Map<String, String>.from(defaultArenaFighterNames);
    for (final k in defaultArenaFighterNames.keys) {
      out[k] = arenaFighterName(k);
    }
    return out;
  }

  // --- coins ---------------------------------------------------------------
  // The one home for the coin rate and the daily ceiling. AppKnobs is
  // compile-time const and already holds startingCoins, so a second copy there
  // would silently disagree with this one. The ceiling is derived here and
  // nowhere hand-typed.

  static Map<String, dynamic> get _coins => _sec('coins');

  static Map<String, dynamic> _coinSource(String source) {
    final v = _coins['sources'];
    if (v is! Map) return const {};
    final e = v[source];
    return e is Map ? Map<String, dynamic>.from(e) : const {};
  }

  /// The local hour the coin day rolls over. 0 = midnight.
  static int get coinResetHour => _int(_coins, 'resetHour', 0, max: 23);

  /// How long a heavy user is meant to watch to reach the daily ceiling.
  static int get coinTargetHours => _int(_coins, 'targetHours', 8, min: 1, max: 24);

  /// Coins per minute of Arena watching. Every Arena coin comes from watching.
  static int get coinArenaCoinsPerMinute =>
      _int(_coinSource('arena'), 'coinsPerWatchMinute', 20, max: 10000);

  /// Coins for an episode the viewer actually finished. The Arena exists to
  /// raise views, so the finished episode is the best-paid unit in it.
  static int get coinArenaCoinsPerEpisode =>
      _int(_coinSource('arena'), 'coinsPerEpisode', 40, max: 100000);

  // No coinArenaStreakDay. His 20 coins a streak day stays written down in the
  // plan doc, unwired, until the arena has a streak signal to read: a key that
  // shows in the dashboard and credits nothing is worse than no key, because
  // the next person reads the number and believes it is being paid.

  /// The one daily ceiling across every source: 2400, his number, and a
  /// dashboard setting (`coins.dailyCeiling`) so he can move it himself.
  /// It used to be derived as rate x 60 x targetHours, which moved whenever
  /// someone tuned a rate - a ceiling that moves on its own is a ceiling nobody
  /// can reason about. 2400 is the default the app runs with when the key is
  /// missing, so an API outage cannot uncap the economy, and a dashboard typo
  /// lands back on 2400 rather than on a clamped 100 (the economy-settings
  /// convention: out of range means the default, on both sides).
  static int get coinDailyCeiling =>
      _intOr(_coins, 'dailyCeiling', 2400, min: 100, max: 100000);

  /// Per-source daily cap. 0 means the ceiling is the only limit, which is the
  /// Arena's case: its rate already reaches the ceiling in the target hours.
  static int coinSourceCap(String source) =>
      _int(_coinSource(source), 'dailyCap', 0);

  /// How many times a source may pay per day. 0 = unlimited.
  static int coinSourceMaxUnits(String source) =>
      _int(_coinSource(source), 'maxUnits', 0);

  /// The bundled catalogue's measured average episode length: 761 s over the
  /// ten trial episodes.
  static int get coinArenaAverageEpisodeSeconds =>
      _int(_coinSource('arena'), 'averageEpisodeSeconds', 76, min: 1, max: 3600);

  /// Coins for one finished episode at the Arena rate. 76 s pays 25, under the
  /// 30 coin cheapest unlock, so an episode never buys the next one.
  static int get coinArenaEpisodeCoins =>
      coinArenaEpisode(coinArenaAverageEpisodeSeconds);

  /// Coins for one episode of [seconds] of real video at the Arena rate. A 76 s
  /// episode pays 25, under the 30 coin cheapest unlock, so an episode never
  /// buys the next one.
  static int coinArenaEpisode(int seconds) {
    if (seconds <= 0) return 0;
    return (seconds * coinArenaCoinsPerMinute / 60).round();
  }

  // ---- Arena: views engine (spec: docs/arena-views-engine-spec.md) ----
  // Power comes from verified playback only. These keys tune how much a
  // watched minute and a finished episode are worth, and how far a round or
  // a day can go. Every one falls back to its default when the dashboard is
  // down, the key is missing, or the value is out of range.
  static int get arenaWpPerMinute =>
      _intOr(_arena, 'wpPerMinute', 1, min: 0, max: 10);
  static int get arenaCompletionBonusPct =>
      _intOr(_arena, 'completionBonusPct', 50, min: 0, max: 200);
  static int get arenaCompletionBonusMinSec =>
      _intOr(_arena, 'completionBonusMinSec', 20, min: 0, max: 300);
  static int get arenaCompletionBonusMaxSec =>
      _intOr(_arena, 'completionBonusMaxSec', 90, min: 0, max: 600);

  // arenaRoundPowerCap (60) and arenaDailyPowerCap (180) are gone: both were
  // sized for a 30-minute round, and a limit that cannot bind is worse than no
  // limit because the next person designs around a number that does nothing.


  // No per-result scoring keys. The win/draw/loss points table and the
  // per-result view bonus are gone: a round is scored by the ladder, which
  // pays for watching and applies the result as a factor at read. A table that
  // pays a result directly is a second scoring model, and the app carried two
  // until this was removed.

  /// How hard the simulated opponent watches, as a multiple of the player's
  /// own seven-day pace, clamped to a band so a new account still has a fair
  /// target and a heavy viewer still has a reachable one.
  static double get arenaOpponentPaceBase =>
      _dblOr(_arena, 'opponentPaceBase', 0.60, min: 0, max: 2);
  static double get arenaOpponentPaceFloor =>
      _dblOr(_arena, 'opponentPaceFloor', 0.55, min: 0.1, max: 5);
  static double get arenaOpponentPaceCeil =>
      _dblOr(_arena, 'opponentPaceCeil', 1.90, min: 0.1, max: 5);

  /// A deficit this large (percent) turns on the comeback surge.
  static int get arenaComebackThresholdPct =>
      _intOr(_arena, 'comebackThresholdPct', 25, min: 0, max: 100);
  static int get arenaComebackMultiplierPct =>
      _intOr(_arena, 'comebackMultiplierPct', 125, min: 100, max: 300);

  /// Cheers are an emote and a stage effect. They never buy power.
  static int get arenaCheersPerRound =>
      _intOr(_arena, 'cheersPerRound', 3, min: 0, max: 10);
  static int get arenaCheerPower =>
      _intOr(_arena, 'cheerPower', 0, min: 0, max: 50);

  /// The per-visit meter. It sits under the round and day caps so a heavy
  /// viewer still sees a gain after every episode, even on a capped day.
  static int get arenaSessionPowerCap =>
      _intOr(_arena, 'sessionPowerCap', 20, min: 0, max: 1000);
  static int get arenaPointsPerSessionWp =>
      _intOr(_arena, 'pointsPerSessionWp', 2, min: 0, max: 1000);

  /// Views that keep a streak day alive.
  static int get arenaStreakMinViews =>
      _intOr(_arena, 'streakMinViews', 5, min: 1, max: 50);

  static String get pushAppId => _str(_sec('push'), 'appId', '');
  static bool get pushNewEpisode => _bool(_sec('push'), 'newEpisode', true);
  static bool get pushStreak => _bool(_sec('push'), 'streakReminder', true);
  static bool get pushCoinsReady => _bool(_sec('push'), 'coinsReady', true);

  // ---- Coin Thief (hero.thief.*) ----
  // Every number of the daily thief is a dashboard key; defaults live here and
  // in ThiefConfig (lib/services/thief/coin_thief.dart). The thief settles on
  // the local ledger, so none of this reaches a server tonight.
  static Map<String, dynamic> get _thief => _sec('thief');
  static bool get thiefEnabled => _bool(_thief, 'enabled', true);
  static int get thiefWindowMinutes =>
      _intOr(_thief, 'windowMinutes', 120, min: 30, max: 480);
  static int get thiefWarnMinutes =>
      _intOr(_thief, 'warnMinutes', 60, min: 0, max: 240);
  static int get thiefSpawnFromHour =>
      _intOr(_thief, 'spawnFromHour', 18, max: 23);
  static int get thiefSpawnToHour {
    final to = _intOr(_thief, 'spawnToHour', 22, min: 1, max: 24);
    return to > thiefSpawnFromHour ? to : 22;
  }

  static int get thiefEpisodesNeeded =>
      _intOr(_thief, 'episodesNeeded', 3, min: 1, max: 10);

  /// Percent of an episode that must really be played to count. Default 85.
  static int get thiefCompletePercent =>
      _intOr(_thief, 'completePercent', 85, min: 50, max: 100);
  static int get thiefReward => _intOr(_thief, 'reward', 50, max: 500);
  static int get thiefConsolation => _intOr(_thief, 'consolation', 20, max: 200);

  /// Under this balance nothing is stolen. Default 20.
  static int get thiefMinToSteal =>
      _intOr(_thief, 'minToSteal', 20, max: 10000);
  static int get thiefStealPercent =>
      _intOr(_thief, 'stealPercent', 50, max: 100);

  /// Bound on one strike, 0 = no cap. Default 300. Keep it in the range of one
  /// day's earning: a full games day pays gameDailyCapCoins (120). If that cap
  /// rises, move this key with it.
  static int get thiefStealCap =>
      _intOr(_thief, 'stealCap', 300, max: 100000);
  static int get thiefFreeVisits => _intOr(_thief, 'freeVisits', 2, max: 10);
  static int get thiefStartDay => _intOr(_thief, 'startDay', 3, min: 1, max: 30);
  static int get thiefDormantDays =>
      _intOr(_thief, 'dormantDays', 3, min: 1, max: 30);

  /// Percent of a strike returned by a win the next day. Default 25.
  static int get thiefComebackPercent =>
      _intOr(_thief, 'comebackPercent', 25, max: 100);
}
