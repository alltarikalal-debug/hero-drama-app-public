import 'dart:async';
import '../../core/cta_height.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/hero_config.dart';
import '../../l10n/app_localizations.dart';
import '../../services/arena/arena_social.dart';
import '../../services/api/mock_api.dart';
import '../../services/arena/arena_watch.dart';
import '../../providers/app/user_provider.dart';
import '../../services/drama/drama_service.dart';
import '../../services/firebase/remote_config_service.dart';
import '../../services/level_service.dart';
import '../../services/character/pack_characters.dart';
import '../character/widgets/character_peek.dart';
import '../weather/widgets/weather_layer.dart';
import '../../services/arena/arena_modes.dart';
import '../../services/arena/arena_duel.dart';
import '../../services/arena/arena_ladder.dart';
import '../../services/arena/arena_watch_clock.dart';
import '../../services/arena/arena_sound.dart';
import '../../widgets/top_toast.dart';
import '../drama/drama_navigation.dart';
import 'arena_duel_stage.dart';
import 'arena_world.dart';
import 'arena_mute_button.dart';
import '../../theme/app_theme.dart';
import '../../theme/world_theme.dart';

Color _cw(Color classic, Color world) =>
    WorldTheme.accent == null ? classic : world;

Color get _ink => _cw(const Color(0xFF0B0205), AppTheme.backgroundDarkBlue);
Color get _panel => _cw(const Color(0xFF1E0A0F), AppTheme.backgroundDarkBlueSecondary);
const _gold = Color(0xFFF5C451);
const _goldDeep = Color(0xFFD4902A);
Color get _line => _cw(const Color(0xFF785428), AppTheme.accentBlueDark.withValues(alpha: 0.7));
Color get _crimson => _cw(const Color(0xFFC1121F), AppTheme.accentBlueDark);
const _text = Color(0xFFF6EEE2);
const _dim = Color(0xFFC4AC94);

/// The round screen: versus banner, the two fighters on the duel stage, both
/// power bars, the round clock, the way out (go watch to earn power) and the
/// result when the round ends.
///
/// Every number comes from the dashboard's `arena` block. My power is the
/// verified watch power earned inside this round, read from
/// [ArenaWatchClock]: nothing else raises it, and the cheers are an emote.
/// The opponent is the figure the lobby paced for this slot, walked up across
/// the round so both bars move for the whole round.
/// The coin door a settle credits through, returning what moved. The real one
/// is the shared ledger; a test injects one that throws to pin the failure
/// path, which is a state the configured rates cannot reach but the catch can.
typedef ArenaSettleCredit = ({int granted, int ceiling, int totalToday})
    Function({
  required String source,
  required String sourceId,
  required int points,
  required String type,
});

class ArenaMatchScreen extends StatefulWidget {
  const ArenaMatchScreen({
    super.key,
    required this.opponentName,
    required this.opponentPower,
    this.round = 1,
    this.modeTitle,
    this.modeId = 'challenge',
    this.opponentCharId,
    this.watchOpener,
    this.credit,
    this.issuedRoundKey,
    this.issuedOpponentId,
    this.opponentSimulated = true,
  });

  final String opponentName;
  final int opponentPower;
  final int round;

  /// The mode the lobby started (Challenge / Ladder / Groups). The header has
  /// to name the mode that actually started, not a fixed one.
  final String? modeTitle;

  /// 'challenge' (default), 'ladder' or 'groups'. The lobby passes its pick.
  final String modeId;

  /// The figure the lobby showed for this opponent, so the name and the
  /// portrait can never disagree.
  final String? opponentCharId;

  /// The round the server issued, when the lobby already asked for it.
  ///
  /// The lobby deals the round on open (GET /arena/opponents both answers and
  /// ISSUES the match), so the screen it starts must settle that same round.
  /// Looking the opponent up again by name cannot work for a real pairing: the
  /// name came from the local cast, and a real player is not in it.
  final String? issuedRoundKey;
  final String? issuedOpponentId;

  /// Whether the server dealt a simulated opponent for this round.
  ///
  /// Drives the "simulated" line and nothing else. It comes from the server's
  /// pairKind, never from whether a name was found: a real opponent shown as a
  /// fake one is dishonest, and a fake one shown as real is the thing a store
  /// reviewer would read as a disguised fake user.
  final bool opponentSimulated;

  /// What the power-up prompt does. Null opens the user's next episode in the
  /// real player; tests inject their own so no network is needed.
  final Future<bool> Function(BuildContext context)? watchOpener;

  /// Test seam only; null in the app, where the settle credits through the one
  /// shared ledger.
  final ArenaSettleCredit? credit;

  @override
  State<ArenaMatchScreen> createState() => _ArenaMatchScreenState();
}

class _ArenaMatchScreenState extends State<ArenaMatchScreen>
    with ArenaSoundState<ArenaMatchScreen> {
  @override
  String? get soundCharId => PackCharacters.activeId;

  /// Power earned by watching this round, read straight from the verified
  /// watch clock. Nothing else in the Arena can raise it: not a tap, not a
  /// timer, not a streak.
  int get _watchPower => ArenaWatchClock.instance.wpThisRound();

  /// Cheers used this round. A cheer is an emote and a stage effect; it pays
  /// no power.
  int _cheers = 0;

  /// How this round ended, once it has.
  DuelOutcome _outcome = DuelOutcome.draw;

  /// The emote last sent, shown over the opponent for a moment.
  String? _emote;
  Timer? _emoteTimer;

  /// Height the duel stage gets on this screen: the room the fixed rows
  /// leave. Set in build from the viewport, so a tall phone is not left with a
  /// dead band and a short one keeps a usable stage.
  double _stageH = 270;

  /// Episodes the viewer has finished, for the group goal.
  int _episodes = 0;

  /// The ladder's standing, computed from verified watching by the ledger.
  /// Nothing here is a stored point total: the ledger derives it at read.
  int _seasonPoints = 0;
  int _rung = 1;
  int _toNextRung = 0;

  /// Which mode this round belongs to: 'challenge', 'ladder' or 'groups'.
  late final String _modeId = widget.modeId;

  /// Drives the duel stage effects (cheers, end of round).
  final ArenaDuelController _duel = ArenaDuelController();

  /// Episodes finished in this round. The round is a number of episodes, not
  /// a length of time: a round denominated in minutes can be won by leaving
  /// the app open, which is the opposite of what the Arena is for.
  int _views = 0;
  AppLocalizations get _l10n =>
      AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'));

  int get _target => HeroConfig.arenaEpisodesPerRound;
  Timer? _tick;
  bool _over = false;
  /// False for the first two seconds of the result overlay.
  bool _resultArmed = false;
  Timer? _armTimer;
  bool _settled = false;
  /// True when the player came back from an episode and nothing counted, so
  /// the screen can say why instead of showing a counter that did not move.
  bool _episodeUncounted = false;
  bool _settling = false;

  /// What the settlement actually paid, once it has run: coins granted by
  /// the shared games pot, and coins left in that pot today afterwards.
  int _coinsWon = 0;
  int _potLeft = -1;
  /// What the ladder credited for this round, read at settle and stored.
  /// Never computed here: the card renders the number the ledger produced.
  int _roundPoints = 0;

  /// The day's ladder score when this round opened. The round's own score is
  /// the ledger's total at settle minus this, so earlier rounds on the same day
  /// are not counted twice and nothing is recomputed from a formula.
  int _pointsAtOpen = 0;

  PackCharacter get _me => PackCharacters.byId(PackCharacters.activeId);
  PackCharacter get _opp {
    final byId = widget.opponentCharId == null
        ? null
        : PackCharacters.byIdOrNull(widget.opponentCharId!);
    if (byId != null && byId.id != _me.id) return byId;
    final byName = PackCharacters.byIdOrNull(widget.opponentName.toLowerCase());
    if (byName != null) return byName;
    // A dashboard name that is not a character still gets a stable figure: the
    // same name always shows the same fighter, never "whoever is first".
    final others = PackCharacters.all.where((c) => c.id != _me.id).toList();
    if (others.isEmpty) return _me;
    return others[widget.opponentName.hashCode.abs() % others.length];
  }

  /// How far the round has got, 0..1, in episodes.
  double get _progress =>
      _target <= 0 ? 0.0 : (_views / _target).clamp(0.0, 1.0);

  /// The opponent's power the server pinned when it dealt the match, once a
  /// settle has told us. The settle compares against this exact number, so the
  /// bar and the payout cannot disagree.
  int? _serverOpponentPower;

  /// The opponent's power right now: the figure the lobby showed, walked up
  /// as the round's episodes are finished so both bars move.
  int get _theirPower => opponentPowerAt(
      finalPower: _serverOpponentPower ?? widget.opponentPower,
      progress: _progress);

  bool get _cheersUsedUp => _cheers >= HeroConfig.arenaCheersPerRound;

  @override
  void initState() {
    super.initState();
    WeatherLayer.hold();
    CharacterPeek.hold();
    // The visit's own meter, so a gain shows after every episode even on a
    // day whose round and daily caps are already full.
    ArenaWatchClock.instance.beginSession();
    // A round that was started and left keeps its count: the episodes are the
    // clock. Read after the watch clock has hydrated.
    ArenaWatchClock.instance.ensureLoaded().then((_) {
      if (!mounted) return;
      final v = ArenaWatchClock.instance.rawViewsThisRound();
      if (v != _views) setState(() => _views = v);
      if (v >= _target) _finish();
    });
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _over) return;
      final v = ArenaWatchClock.instance.rawViewsThisRound();
      if (v != _views) setState(() => _views = v);
      if (v >= _target) {
        _finish();
      }
    });
    _loadPower();
    _loadSeason();
    _dealFromServer();
    ArenaSound.instance.warm(PackCharacters.activeId, match: true);
  }

  /// The round the server issued for this match, and the opponent it issued it
  /// for. Both null when no server is configured or the deal failed - a round
  /// with no issued match is local-only and pays nothing.
  String? _serverRoundKey;
  String? _serverOpponentId;
  bool _serverDealTried = false;

  /// True when this build talks to a server. The local mock ledger is for the
  /// offline bundle only; in a server build it is how Arena coins used to be
  /// paid into a wallet that dies with a reinstall.
  bool get _serverBuild {
    try {
      return !RemoteConfigService.instance.isOfflineBundle &&
          RemoteConfigService.instance.apiBaseUrl.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Ask the server for today's round before it is played.
  ///
  /// GET /arena/opponents both answers with the cast and ISSUES the match, and
  /// POST /arena/matches/settle accepts only an issued match. So the round has
  /// to be asked for here, at the start; asking at the end answers
  /// 409 MATCH_NOT_ISSUED and pays nothing.
  Future<void> _dealFromServer() async {
    if (!_serverBuild || _serverDealTried) return;
    _serverDealTried = true;

    // The lobby already dealt and issued this round: settle exactly that one.
    final handedKey = widget.issuedRoundKey;
    final handedId = widget.issuedOpponentId;
    if (handedKey != null &&
        handedKey.isNotEmpty &&
        handedId != null &&
        handedId.isNotEmpty) {
      _serverRoundKey = handedKey;
      _serverOpponentId = handedId;
      debugPrint('ARENA deal: round $handedKey vs $handedId '
          '(${widget.opponentName}, simulated=${widget.opponentSimulated})');
      return;
    }

    final res = await DramaService.instance
        .fetchArenaRound(tab: _modeId, charId: PackCharacters.activeId);
    res.fold(onSuccess: (round) {
      // The server's opponent IS the opponent. It used to be looked up by name
      // against the cast, which cannot work: the name on screen comes from the
      // local fighters and the cast is the server's own list, so no round ever
      // matched and none ever paid.
      final opp = round.opponent;
      if (!mounted) return;
      if (round.roundKey.isNotEmpty && opp != null && opp.id.isNotEmpty) {
        setState(() {
          _serverRoundKey = round.roundKey;
          _serverOpponentId = opp.id;
        });
        debugPrint('ARENA deal: round ${round.roundKey} vs ${opp.id} '
            '(${opp.name}, pairKind=${round.pairKind})');
      } else {
        debugPrint('ARENA deal: the server issued no opponent for this round '
            '(pairKind=${round.pairKind}, disabled=${round.disabled}); this '
            'round is local-only and will pay nothing');
      }
    }, onFailure: (e) {
      debugPrint('ARENA deal failed (${e.code}): this round is local-only and '
          'will pay nothing');
    });
  }

  /// The groups card still counts finished episodes; the power bar no longer
  /// reads any lifetime counter. It reads the verified watch clock, which the
  /// player feeds while this screen is open.
  Future<void> _loadPower() async {
    await ArenaWatchClock.instance.ensureLoaded();
    try {
      final c = await LevelService().counters();
      if (!mounted) return;
      setState(() => _episodes = c.episodes);
    } catch (_) {
      // No counters on this device yet: the group card shows zero and the
      // power bar still moves from real playback.
    }
  }

  Future<void> _loadSeason() async {
    try {
      final ledger = await ArenaLadderLedger.open();
      await ledger.capture();
      _pointsAtOpen = ledger.pointsOn(DateTime.now());
      if (!mounted) return;
      setState(() {
        _seasonPoints = ledger.seasonPoints;
        _rung = ledger.rung;
        _toNextRung = ledger.episodesToNextRung;
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _armTimer?.cancel();
    WeatherLayer.release();
    CharacterPeek.release();
    _tick?.cancel();
    _emoteTimer?.cancel();
    super.dispose();
  }

  /// Ends the round and works out the result. Idempotent: the clock and the
  /// button can both ask for it.
  void _finish() {
    if (_over) return;
    final mine = _watchPower;
    final theirs = _theirPower;
    final outcome = duelOutcome(mine: mine, theirs: theirs);
    setState(() {
      _over = true;
      _outcome = outcome;
      // No score is computed here. The round's points are what the ladder
      // credited at settle, read once and stored there - a number recomputed
      // in this widget would be a second source for a figure the ladder owns,
      // and the one on the screen would be the one that is not authoritative.
    });
    // A round that ends while the player is open stays silent.
    _duel.finish(
        won: outcome == DuelOutcome.win,
        draw: outcome == DuelOutcome.draw,
        sound: !_opening);
    _tick?.cancel();
    // The overlay holds for two seconds before its Back button arms, so the
    // payoff cannot be dismissed by the tap that revealed it.
    _armTimer?.cancel();
    _armTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _resultArmed = true);
    });
    // Settlement runs the moment the round ends, not when the viewer finds
    // a button: the result overlay covers the pinned Settle CTA, and its
    // Back button used to leave without settling at all, so the payout and
    // the ladder factor never ran in the normal flow. _settle is guarded,
    // so it still runs exactly once; the CTA can retry a failed settle.
    unawaited(_settle());
  }

  /// Settles the round exactly once: the ladder factor for the slot, and
  /// the round's points paid as coins through the shared games pot. Called
  /// by [_finish] the moment the round ends; the pinned CTA afterwards only
  /// retries a failed settle or leaves. Every step is idempotent on its
  /// own — the ladder factor behind the match's own round marker, the pot
  /// payment behind its source id — so a retry can never pay twice.
  Future<void> _settle() async {
    if (_settled || _settling) return;
    _settling = true;
    try {
      ArenaSound.instance.confirm();
      if (_serverBuild) {
        await _settleOnServer();
        return;
      }
      final store = await ArenaSocialStore.open();
      final now = DateTime.now();
      final key = roundKey(now);
      if (!store.matchRoundPaid(key)) {
        // The ladder pays for watching, not for a win. A settled round
        // multiplies the day's watching at read; it never writes points.
        // The marker is the match's own: the social challenge's marker
        // settles a different flow and must never consume this one.
        final ladder = await ArenaLadderLedger.open();
        // Read the ladder's own score either side of the settle and store the
        // difference. The card renders this, so the number a player sees is
        // the one the ledger produced - if the ladder changes its mind, the
        // card changes with it for free.
        await ladder.capture(now: now);
        await ladder.noteRoundFactor(now, arenaRoundFactor(_outcome));
        // The ledger's total now, less the total this round opened on: what
        // the round scored, including the factor the ladder applied to it.
        _roundPoints = ladder.pointsOn(now) - _pointsAtOpen;
        await store.markMatchRoundPaid(key);
      }
      // Coins ride the one balance and the one wallet history, through the
      // one coin door (MockApi.creditCoins), at the Arena's own two rates:
      // episodes finished x coins.sources.arena.coinsPerEpisode and minutes
      // watched x coinsPerWatchMinute. The Arena pays for watching, never for
      // match points: there is no games pot here and no points conversion. The
      // only limit is the app's one daily ceiling (HeroConfig.coinDailyCeiling).
      // The ledger loads only when its own coin door is the one being used.
      // An injected credit answers without it, and MockApi caches the load in
      // a Future created inside whichever zone asked first: a second test in
      // the same process then awaits a Future that never completes and the
      // settle stops halfway, so the settled card could not be asserted at
      // all. Nothing changes for a build, which passes no credit.
      final ledger = MockApi.instance;
      if (widget.credit == null) await ledger.ensureLoaded();
      // His economy, through the documented single door: coins for the
      // episodes actually finished and for the minutes actually watched, at
      // hero.coins.sources.arena. Not points converted at the games' rate -
      // that paid for a number that goes up while nobody is watching.
      final episodes = ArenaWatchClock.instance.viewsThisRound();
      final minutes = ArenaWatchClock.instance.wpThisRound();
      final credit = widget.credit ??
          ({
            required String source,
            required String sourceId,
            required int points,
            required String type,
          }) {
            final g = ledger.creditCoins(
                source: source, sourceId: sourceId, points: points, type: type);
            return (
              granted: g.granted,
              ceiling: g.ceiling,
              totalToday: g.totalToday
            );
          };
      final fromEpisodes = credit(
        source: 'arena_episode',
        sourceId: 'arena-ep:$key',
        points: episodes * HeroConfig.coinArenaCoinsPerEpisode,
        type: 'arena_episode',
      );
      final fromMinutes = credit(
        source: 'arena_minute',
        sourceId: 'arena-min:$key',
        points: minutes * HeroConfig.coinArenaCoinsPerMinute,
        type: 'arena_minute',
      );
      _coinsWon = fromEpisodes.granted + fromMinutes.granted;
      _potLeft = fromMinutes.ceiling - fromMinutes.totalToday;
      if (mounted) {
        setState(() => _settled = true);
      } else {
        _settled = true;
      }
    } catch (_) {
      // Settling is local bookkeeping; a failure must not trap the viewer.
      // _settled stays false, so the pinned CTA offers the settle again
      // instead of the round being lost silently.
    } finally {
      _settling = false;
    }
  }

  /// Set while the player is opening, so a double tap cannot open two.
  bool _opening = false;

  /// Settles the round on the server and renders what the server says.
  ///
  /// The server derives the outcome, the counted views and the minutes from its
  /// own credited-watch ledger, pays through grantCoins (so the coins land in
  /// the wallet history and survive a reinstall), and answers with `coins`,
  /// `balance`, `coinsToday` and `ceiling`. A repeat settle answers
  /// `duplicate: true` with the original numbers, so a retry can never pay
  /// twice.
  ///
  /// With no issued match this pays NOTHING rather than falling back to the
  /// local mock ledger: a local credit is coins the account never receives, and
  /// that is the defect this replaces. `_settled` stays false so the pinned CTA
  /// offers the settle again, and the retry asks for the round first.
  Future<void> _settleOnServer() async {
    final key = _serverRoundKey;
    final opp = _serverOpponentId;
    if (key == null || opp == null) {
      _serverDealTried = false;
      await _dealFromServer();
      debugPrint('ARENA settle: no issued match for this round; nothing paid');
      return;
    }
    // Read the provider BEFORE the await: a BuildContext read after one is
    // the classic use-after-dispose, and the analyzer says so.
    UserProvider? users;
    try {
      users = Provider.of<UserProvider>(context, listen: false);
    } catch (_) {
      // No provider above this screen (a bare test host).
      users = null;
    }
    final res = await DramaService.instance.settleArenaMatch(
      roundKey: key,
      opponentId: opp,
      charId: PackCharacters.activeId,
      mode: _modeId,
    );
    res.fold(
      onSuccess: (m) {
        final coins = (m['coins'] as num?)?.toInt() ?? 0;
        final balance = (m['balance'] as num?)?.toInt();
        final ceiling = (m['ceiling'] as num?)?.toInt();
        final today = (m['coinsToday'] as num?)?.toInt();
        final points = (m['ladderPoints'] as num?)?.toInt();
        _coinsWon = coins;
        if (ceiling != null && today != null) _potLeft = ceiling - today;
        if (points != null) _roundPoints = points;
        if (balance != null) {
          // The chip reads the account, so the account has to be told. This is
          // the same number the server just wrote, not a local sum.
          users?.applyCoinBalance(balance);
        }
        // The server pinned the opponent's power when it dealt the match and
        // settled against that number, and it answers with the outcome it
        // derived from its own ledger. Both replace the local ones: a bar that
        // ends on a win the payout calls a loss is the one thing this screen
        // must never show.
        final serverPower = (m['opponentPower'] as num?)?.toInt();
        final serverOutcome = (m['outcome'] as String?)?.trim().toLowerCase();
        DuelOutcome? outcome;
        switch (serverOutcome) {
          case 'win':
            outcome = DuelOutcome.win;
          case 'loss':
          case 'lose':
            outcome = DuelOutcome.loss;
          case 'draw':
            outcome = DuelOutcome.draw;
        }
        if (mounted) {
          setState(() {
            if (serverPower != null) _serverOpponentPower = serverPower;
            if (outcome != null) _outcome = outcome;
            _settled = true;
          });
        } else {
          if (serverPower != null) _serverOpponentPower = serverPower;
          if (outcome != null) _outcome = outcome;
          _settled = true;
        }
        debugPrint('ARENA settle: round $key coins=$coins balance=$balance '
            'duplicate=${m['duplicate']} opponentPower=$serverPower '
            'outcome=$serverOutcome');
        return true;
      },
      onFailure: (e) {
        // A round is settled once. A second settle for the same round answers
        // 409 ROUND_ALREADY_SETTLED, which is the round's final state and not a
        // transport failure: the card settles instead of offering a retry that
        // can never succeed.
        if (e.code == 'ROUND_ALREADY_SETTLED' ||
            (e.statusCode == 409 && e.code == null)) {
          if (mounted) {
            setState(() => _settled = true);
          } else {
            _settled = true;
          }
          debugPrint('ARENA settle: round $key was already settled '
              '(409 ${e.code}); it stays settled and is not retried');
          return true;
        }
        debugPrint('ARENA settle failed (${e.code}): nothing paid; the CTA retries');
        return false;
      },
    );
  }

  /// True while the arena bed is silenced for the episode player.
  bool _silenced = false;

  /// The power-up prompt opens the user's next episode in the real player
  /// (continue watching, else the catalogue's first episode) and re-reads the
  /// watch counters on return, so the bar shows the episode that was watched.
  Future<void> _watchNextEpisode() async {
    if (_opening) return;
    _opening = true;
    final before = ArenaWatchClock.instance.sessionWp();
    // The episode player owns the audio while it is open. This is a layer over
    // the screen ref count, so the hub and lobby refs cannot keep the bed
    // playing under the video.
    ArenaSound.instance.playerSilenceEnter();
    _silenced = true;
    try {
      final opened = await (widget.watchOpener ?? _openNextEpisode)(context);
      if (!mounted) return;
      if (opened) {
        // Armed for the FX engine: the rise in power that follows is the
        // viewer's reward for the episode, and it has to be seen.
        ArenaPowerMoment.arm();
        await _loadPower();
      }
      // The visit meter is under the caps, so the toast still fires when the
      // round is full.
      final gain = ArenaWatchClock.instance.sessionWp() - before;
      if (mounted) {
        // A counter that did not move looks broken, not disallowed. Say the
        // fact in the line that is already there, once, with no dialog.
        setState(() => _episodeUncounted = opened && gain <= 0);
      }
      if (mounted && gain > 0) {
        showAppToastInfo(
            context,
            _l10n.arenaWatchGainToast(
                gain, ArenaWatchClock.instance.sessionViews()));
      }
    } finally {
      _opening = false;
      if (_silenced) {
        _silenced = false;
        ArenaSound.instance.playerSilenceLeave();
      }
    }
  }

  /// Opens the next episode. Returns false when there is nothing to open or the
  /// catalogue cannot be reached, and then leaves the round the way the button
  /// always did, so it is never dead.
  Future<bool> _openNextEpisode(BuildContext ctx) async {
    final nav = Navigator.of(ctx);
    try {
      final history = (await DramaService.instance
              .fetchWatchHistory(limit: 5))
          .requireValue;
      final pick = arenaWatchPick(history);
      if (pick != null) {
        final episodes = (await DramaService.instance
                .fetchEpisodes(pick.series.id))
            .requireValue;
        if (!ctx.mounted) return false;
        if (episodes.isNotEmpty) {
          await DramaNav.openPlayer(ctx,
              series: pick.series,
              episodes: episodes,
              startIndex: pick.startIndex.clamp(0, episodes.length - 1));
          return true;
        }
      }
      final list =
          (await DramaService.instance.fetchForYou(limit: 1)).requireValue;
      if (!mounted) return false;
      if (list.isEmpty) {
        _popToShell(nav);
        return false;
      }
      final detail = (await DramaService.instance
              .fetchSeriesDetail(list.first.id))
          .requireValue;
      if (!ctx.mounted) return false;
      if (detail == null || detail.episodes.isEmpty) {
        _popToShell(nav);
        return false;
      }
      await DramaNav.openPlayer(ctx,
          series: detail.series, episodes: detail.episodes);
      return true;
    } catch (_) {
      if (mounted) _popToShell(nav);
      return false;
    }
  }

  void _popToShell(NavigatorState nav) {
    if (nav.canPop()) {
      nav.popUntil((r) => r.isFirst);
    } else if (mounted) {
      SmartBackButton.goHome(context);
    }
  }

  /// Leaves the match without resetting the navigation stack. Pushing a fresh
  /// '/home' remounts the tab shell, and its first-run gates then opened the
  /// interest picker over the match (D14). Popping back lands on the shell that
  /// opened the Arena, already past its gates.
  bool _leaving = false;
  void _leaveToWatch() {
    if (_leaving) return;
    _leaving = true;
    _popToShell(Navigator.of(context));
  }

  /// What one cheer is worth. Zero by design: the cheer is an emote and a
  /// stage effect, and power comes from watching only. The key exists so the
  /// number is a visible zero rather than a mystery.
  int get _cheerGain => HeroConfig.arenaCheerPower;

  void _cheer(String e) {
    if (_over || _cheersUsedUp) return;
    setState(() {
      _cheers++;
      _emote = e;
    });
    _duel.cheer(gain: _cheerGain);
    _emoteTimer?.cancel();
    _emoteTimer = Timer(const Duration(milliseconds: 1200), () {
      if (mounted) setState(() => _emote = null);
    });
  }

  /// The round's clock is an episode counter.
  String get _clock => '$_views / $_target';

  @override
  Widget build(BuildContext context) {
    // One scale for the whole screen: the bars, the stage's glow and the
    // power-up moment all measure against what this round can yield.
    final powerScale = ArenaWatchClock.instance.roundPowerMax();
    final me = _me;
    final opp = _opp;
    return Scaffold(
      key: const ValueKey('arena-match'),
      backgroundColor: _ink,
      body: Stack(fit: StackFit.expand, children: [
        // The duel floor from Muse. Centred on the stone circle so the fighters
        // stand on the clear stone, and the fire ring at the bottom stays under
        // the scrim rather than under the round bar's text.
        Image.asset(ArenaWorld.duelBackdrop,
            fit: BoxFit.cover,
            alignment: const Alignment(0, -0.15),
            errorBuilder: (_, __, ___) => const SizedBox.shrink()),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                _ink.withValues(alpha: 0.55),
                _ink.withValues(alpha: 0.05),
                _ink.withValues(alpha: 0.9),
              ],
            ),
          ),
        ),
        SafeArea(
          child: LayoutBuilder(
            builder: (context, cs) {
              // The stage takes the room the fixed rows leave instead of a hard
              // 270: on a tall phone the match ended with a dead band under the
              // "simulated" line (screen pass, 1.1.9g).
              // Ladder and Groups add a card under the bars: take its height
              // out of the stage, or the screen grows past the fold again.
              // The two constants are the MEASURED fixed heights (rendered
              // at 390x844): 465 = every in-scroll row except the stage,
              // including the 40 px bottom padding; 92 = the pinned CTA
              // block below (6 + 58 + 6 + footer line + 12). They used to be
              // 430/76 — 51 px short in total — so the stage ran long and
              // the cheer row slid under the CTA (V2 audit D11).
              final cardH = _modeId == 'challenge' ? 0.0 : 68.0;
              _stageH = (cs.maxHeight - 465 - cardH - 92).clamp(250.0, 400.0);
              return Column(children: [
              Expanded(child: LayoutBuilder(
                builder: (context, viewCs) => SingleChildScrollView(
              child: ConstrainedBox(
                // Min height = the scroll VIEWPORT's height, not the whole
                // SafeArea height: the pinned CTA below takes its share of
                // this column, and forcing the content to the full height
                // pushed the last block (the cheer row) exactly that far
                // below the fold, half-hidden behind the CTA (V2 audit D11).
                constraints: BoxConstraints(minHeight: viewCs.maxHeight),
                child: Padding(
                  // The action panel is taller above 1.3, so the last
                  // in-scroll row needs the extra room or it hides under it.
                  padding: EdgeInsets.fromLTRB(
                      14,
                      4,
                      14,
                      MediaQuery.textScalerOf(context).scale(1.0) > 1.3
                          ? 140
                          : 40),
                  child: Column(children: [
                    Row(children: [
                      const SmartBackButton(color: _text),
                      const ArenaMuteButton(),
                      Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Two nodes, no dot: a separator that survives
                              // only while the line fits fails the first time
                              // a translation is a character longer.
                              _clamp(Text(
                                  widget.modeTitle ?? _l10n.arenaModeChallenge,
                                  style: const TextStyle(
                                      color: _text,
                                      fontFamily: 'Cinzel',
                                      fontSize: 19,
                                      fontWeight: FontWeight.w700))),
                              _clamp(Text(
                                  _l10n.arenaMatchRoundOf(widget.round, HeroConfig.arenaRoundsPerDay),
                                  style: const TextStyle(
                                      color: _dim, fontSize: 11.5))),
                              _clamp(Text(
                                  _over
                                      ? _l10n.arenaMatchRoundOver
                                      : _l10n.arenaMatchEpisodesWatched(_clock),
                                  key: const ValueKey('arena-round-clock'),
                                  style: const TextStyle(
                                      color: _dim, fontSize: 11.5))),
                              _clamp(Text(
                                  _l10n.arenaEpisodesPerRound(_target),
                                  key: const ValueKey('arena-round-length'),
                                  style: const TextStyle(
                                      color: _dim, fontSize: 11.5))),
                            ]),
                      ),
                    ]),
                    const SizedBox(height: 8),
                    _versus(me, opp),
                    const SizedBox(height: 10),
                    _bars(powerScale),
                    if (_modeId == 'ladder') ...[
                      const SizedBox(height: 8),
                      _ladderCard(),
                    ],
                    if (_modeId == 'groups') ...[
                      const SizedBox(height: 8),
                      _groupCard(),
                    ],
                    // The stage takes the room the fixed rows leave instead of
                    // a hard 270: on a tall phone the match ended with a dead
                    // band under the "simulated" line (screen pass, 1.1.9g).
                    SizedBox(
                      height: _stageH,
                      child: Stack(children: [
                        ArenaDuelStage(
                            controller: _duel,
                            height: _stageH,
                            round: widget.round,
                            me: me,
                            opp: opp,
                            myPower: _watchPower,
                            opponentPower: _theirPower,
                            powerScale: powerScale),
                        if (_emote != null)
                          Positioned(
                            right: 8,
                            top: 8,
                            child: Container(
                              key: const ValueKey('arena-emote'),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                  color: _ink.withValues(alpha: 0.82),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(color: _gold)),
                              child: Text(_emote!,
                                  style: const TextStyle(
                                      color: _text,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700)),
                            ),
                          ),
                      ]),
                    ),
                    _emotes(context),
                  ]),
                ),
              ),
              ))),
              // Pinned: the watch CTA never scrolls away or sits under the system bar.
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                    // A fixed 58 was right at 100% and cut the two-line label
                    // at 200%: the pinned action has to grow with its own text
                    // and take its room out of the scroll above it.
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 58),
                      child: SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        key: const ValueKey('arena-match-watch'),
                        onPressed: _over
                            ? (_settled ? _leaveToWatch : _settle)
                            : _watchNextEpisode,
                        style: FilledButton.styleFrom(
                          backgroundColor: _crimson,
                          padding:
                              const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(26),
                              side: const BorderSide(color: _gold)),
                        ),
                        child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _clamp(Text(
                                  _over
                                      ? (_settled
                                          ? _l10n.arenaMatchSettled
                                          : _l10n.arenaMatchSettle)
                                      : _l10n.arenaMatchWatchToPower,
                                  style: const TextStyle(
                                      color: _text,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800))),
                              _clamp(Text(
                                  _settled
                                      // One number, one place: the round's
                                      // points are on the card above. This
                                      // line keeps only what the card does not
                                      // say - what the watching was worth.
                                      ? _l10n.arenaMatchWatchFactor(arenaRoundFactor(_outcome).toStringAsFixed(2))
                                      : _l10n.arenaMatchMoreWatching,
                                  style: const TextStyle(
                                      color: _text, fontSize: 10.5))),
                            ]),
                      ),
                    ),
                    ),
                    if (widget.opponentSimulated) ...[
                      const SizedBox(height: 6),
                      Text(_l10n.arenaMatchSimulatedOpponent,
                          style: const TextStyle(color: _dim, fontSize: 11)),
                    ],
                ]),
              ),
              ]);
            },
          ),
        ),
        // Last child: the result card has to paint above the duel stage.
        if (_over) _resultOverlay(),
      ]),
    );
  }

  /// The payoff. It used to be a one-row card sitting under the CTA, dismissed
  /// by the same tap that revealed it; this is a full-width overlay that holds
  /// for two seconds before it can be dismissed.
  /// Display and control type clamps at 1.3. A 34sp Cinzel title at 200% is
  /// 68sp, which broke "CHALLENGE" into "CHALLEN" and "GE"; a button label
  /// that doubles makes the pinned panel 166dp tall and eats the fighters.
  /// Clamping the label of a control is not hiding text: the control still
  /// reads, and the thing the screen exists to show keeps its room.
  Widget _clamp(Widget child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(
                MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.3))),
        child: child,
      );

  Widget _resultOverlay() {
    final mine = _watchPower;
    final theirs = _theirPower;
    final won = _outcome == DuelOutcome.win;
    final draw = _outcome == DuelOutcome.draw;
    Widget row(String label, int v, Color c) => Row(children: [
          Expanded(
              child: Text(label,
                  style: const TextStyle(color: _dim, fontSize: 12.5))),
          TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: v.toDouble()),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              builder: (context, value, _) => Text('${value.round()}',
                  style: TextStyle(
                      color: c, fontSize: 18, fontWeight: FontWeight.w900))),
        ]);
    return Positioned.fill(
      child: Stack(fit: StackFit.expand, children: [
        // The victory scene: a raised dais under golden light, the crowd up on
        // the tiers, a pit of coloured light below. The card sits on the clear
        // dais and the pinned panel sits on the dark stone at the front, so the
        // scrim is lighter in the middle than the flat 0.88 it replaces.
        Image.asset(ArenaWorld.resultBackdrop,
            fit: BoxFit.cover,
            alignment: Alignment.topCenter,
            filterQuality: FilterQuality.medium,
            errorBuilder: (_, __, ___) => ColoredBox(color: _ink)),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                _ink.withValues(alpha: 0.70),
                _ink.withValues(alpha: 0.42),
                _ink.withValues(alpha: 0.86),
              ],
            ),
          ),
        ),
        Center(
          child: Container(
            key: const ValueKey('arena-result'),
            margin: const EdgeInsets.symmetric(horizontal: 20),
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [_panel, _ink]),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: won ? _gold : _line, width: 1.5),
            ),
            // Scrolls rather than clips: at 320/2x the card's content is a
            // couple of dp taller than the screen, and a result whose CTA is
            // off the bottom is the same defect as a button below the fold.
            // When it fits, this lays out exactly as it did before.
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              // The text may scroll; the action may not. Everything above the
              // CTA scrolls inside the Flexible, and the CTA is pinned below
              // it, so a long result can never carry the way out off screen.
              Flexible(
                child: SingleChildScrollView(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
              // One word, one line, always: a title that breaks mid-word is a
              // layout deciding where a word ends ("DEFEA / T" at 320/2x).
              // The type scales down to fit instead of wrapping.
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                    draw
                        ? _l10n.arenaMatchDrawUpper
                        : (won ? _l10n.arenaMatchVictoryUpper : _l10n.arenaMatchDefeatUpper),
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(
                        fontFamily: 'Cinzel',
                        fontSize: 34,
                        letterSpacing: 2,
                        fontWeight: FontWeight.w900,
                        color: draw ? _text : (won ? _gold : _crimson))),
              ),
              // The payout, immediately under the outcome. Main's rule: the
              // outcome, the coins and the way out are visible without
              // scrolling at every cell; everything else may live below.
              if (_settled)
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 6),
                  child: Text(_l10n.arenaMatchCoinsWon(_coinsWon),
                      key: const ValueKey('arena-result-coins'),
                      style: TextStyle(
                          color: _gold,
                          fontSize: 18,
                          fontWeight: FontWeight.w800)),
                ),
              const SizedBox(height: 2),
              Text(draw
                  ? _l10n.arenaMatchDraw
                  : (won ? _l10n.arenaMatchYouWon : _l10n.arenaMatchYouLost),
                  style: const TextStyle(color: _text, fontSize: 15)),
              const SizedBox(height: 4),
              Text('${_l10n.arenaMatchVsLower} ${widget.opponentName}',
                  style: const TextStyle(color: _dim, fontSize: 13)),
              const SizedBox(height: 16),
              row(_l10n.arenaMatchMyPower, mine, _gold),
              const SizedBox(height: 6),
              row(_l10n.arenaMatchOpponentPower, theirs, _crimson),
              const SizedBox(height: 10),
              // The settlement line: what the ladder credited for this round,
              // and what is left in the shared pot. The points are the
              // ledger's number, stored at settle; the coins above are what
              // the wallet paid. Two different quantities, two different words.
              // No character may end a line whose meaning continues below it:
              // the arrow that used to join these two facts dangled at the end
              // of the first line and pointed at nothing. Two nodes, no arrow.
              if (_settled)
                Text(
                    _l10n.arenaMatchRoundPoints(_roundPoints),
                    key: const ValueKey('arena-result-points'),
                    style: const TextStyle(color: _dim, fontSize: 12.5)),
              // -1 means nobody told us the pot: the server answered without a
              // ceiling, or this is the offline bundle before it loaded one. A
              // "-1 left" on the shared-pot line is a plausible-looking number that
              // is not a number, so the line is absent instead.
              if (_settled && _potLeft >= 0)
                Text(
                    // No "today": the pot is per round and this card is the
                    // round, so the word did no work and cost the line. At
                    // 200% in Chinese the two-line sentence was cut by the
                    // card's scroll edge, behind the pinned CTA. "Shared"
                    // stays - that is the part that carries the design.
                    _l10n.arenaMatchSharedPot(_potLeft),
                    key: const ValueKey('arena-result-pot'),
                    style: const TextStyle(color: _dim, fontSize: 11.5)),
                  ]),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                // 46 is the floor; the label decides the rest (D3's shape).
                height: ctaMinHeight(context,
                    fraction: 46,
                    label: _l10n.backLabel,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                    verticalPadding: 12,
                    maxLines: null),
                child: FilledButton(
                    key: const ValueKey('arena-result-back'),
                    onPressed: _resultArmed
                        ? () => Navigator.of(context).maybePop()
                        : null,
                    style: FilledButton.styleFrom(
                        backgroundColor: _gold,
                        disabledBackgroundColor: _line),
                    child: Text(_l10n.backLabel,
                        style: TextStyle(
                            color: _ink, fontWeight: FontWeight.w800))),
              ),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _versus(PackCharacter me, PackCharacter opp) {
    Widget face(PackCharacter c) => Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: _gold, width: 2)),
          child: ClipOval(
              child: Image.asset(c.portrait,
                  fit: BoxFit.cover, alignment: Alignment.topCenter)),
        );
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        // The names take a second line above 1.3, so the banner grows by that
        // line instead of letting the names run into the face circles.
        height: MediaQuery.textScalerOf(context).scale(1.0) > 1.3 ? 168 : 120,
        child: Stack(fit: StackFit.expand, children: [
          Image.asset('assets/arena/versus_banner.webp',
              key: const ValueKey('arena-versus-banner'), fit: BoxFit.cover),
          Positioned(left: 12, top: 10, child: face(me)),
          Positioned(right: 12, top: 10, child: face(opp)),
          // Bounded widths: a long fighter name used to run under the other
          // label in the 120 px banner.
          Positioned(
              left: 10,
              bottom: 8,
              width: 150,
              child: Text('${me.name} · ${_l10n.arenaYou}',
                  // A name is never ellipsised: at large text it takes a
                  // second line instead of being cut.
                  maxLines: MediaQuery.textScalerOf(context).scale(1.0) > 1.3
                      ? 2
                      : 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: _text,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      shadows: [Shadow(blurRadius: 6, color: Colors.black)]))),
          Positioned(
              right: 10,
              bottom: 8,
              width: 120,
              child: Text(widget.opponentName,
                  maxLines: MediaQuery.textScalerOf(context).scale(1.0) > 1.3
                      ? 2
                      : 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                      color: _text,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      shadows: [Shadow(blurRadius: 6, color: Colors.black)]))),
          // Drawn, not the stamped art: the art carries the Chinese 播 and the
          // seal is the last thing in the Arena still reading Chinese.
          // Above 1.3 the two-line names need the full width of the band,
          // and a name never goes behind another element: the seal steps out
          // rather than sitting on "Thunder".
          if (MediaQuery.textScalerOf(context).scale(1.0) <= 1.3)
          Center(
              child: Container(
                  key: const ValueKey('arena-seal'),
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                      color: _crimson,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _gold, width: 2)),
                  alignment: Alignment.center,
                  // Clamped: at 200% LIVE was clipped to "LI" by the 58dp
                  // seal, which reads as a broken flag rather than a word.
                  child: _clamp(Text(_l10n.arenaMatchLive,
                      style: const TextStyle(
                          color: _text,
                          fontFamily: 'Cinzel',
                          fontSize: 15,
                          letterSpacing: 1,
                          fontWeight: FontWeight.w900))))),
        ]),
      ),
    );
  }

  Widget _bars(int powerScale) {
    // The track scales to what one round can yield. A flawless round fills
    // this track; a bad one shows its distance from it. The retired ceiling
    // was a bound on the number, not the size of the meter.
    final ceil = powerScale <= 0 ? 1 : powerScale;
    Widget bar(String label, int v, Color c, double marker) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Expanded(
                    child: Text(label,
                        style: const TextStyle(color: _dim, fontSize: 12))),
                Text('$v',
                    style: const TextStyle(
                        color: _text,
                        fontSize: 14,
                        fontWeight: FontWeight.w800)),
              ]),
              const SizedBox(height: 3),
              TweenAnimationBuilder<double>(
                  // A cheer has to be seen: the bar slides to its new value
                  // instead of snapping there.
                  tween: Tween<double>(
                      begin: 0, end: (v / ceil).clamp(0.0, 1.0)),
                  duration: const Duration(milliseconds: 450),
                  curve: Curves.easeOutCubic,
                  builder: (context, value, _) => _ArenaPowerBar(
                      value: value, color: c, marker: marker)),
            ]);
    return Container(
      key: const ValueKey('arena-power-bars'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _panel.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _line),
      ),
      child: Column(children: [
        // Each bar carries the other fighter's level as a notch, so the gap
        // between them is a thing you can see rather than two numbers to
        // subtract.
        bar(_l10n.arenaMatchMyPower, _watchPower, _gold,
            (_theirPower / ceil).clamp(0.0, 1.0)),
        const SizedBox(height: 8),
        bar(_l10n.arenaMatchOpponentPower, _theirPower, _crimson,
            (_watchPower / ceil).clamp(0.0, 1.0)),
        const SizedBox(height: 6),
        // The ceiling was an internal cap reading as a target. The space holds
        // the one number a player can act on - how far the next rung is - and
        // the cheer count beside it as its own node, no separator.
        Row(children: [
          Expanded(
            child: Text(
                _toNextRung <= 0
                    ? _l10n.arenaMatchTopOfLadder
                    : _l10n.arenaMatchToNextRung(_toNextRung),
                key: const ValueKey('arena-to-next-rung'),
                style: const TextStyle(color: _goldDeep, fontSize: 11)),
          ),
          Text(
              _l10n.arenaMatchCheers(_cheers, HeroConfig.arenaCheersPerRound),
              style: const TextStyle(color: _goldDeep, fontSize: 11)),
        ]),
        const SizedBox(height: 4),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
              _episodeUncounted
                  ? _l10n.arenaMatchEpisodeNotCounted
                  : _l10n.arenaMatchSessionPower(ArenaWatchClock.instance.sessionWp()),
              key: const ValueKey('arena-session-gain'),
              style: const TextStyle(color: _goldDeep, fontSize: 11)),
        ),
        const SizedBox(height: 4),
        // A new account starts at 0 against a 199 opponent, which looks broken
        // without saying what moves the number.
        Text(
            _l10n.arenaMatchPowerFromWatching,
            style: const TextStyle(color: _dim, fontSize: 11, height: 1.3)),
      ]),
    );
  }

  /// Ladder: the climb the round counts toward. The rung comes from the
  /// ledger, which pays for watching and never for a win, so a player who
  /// duels rarely still finds this card moving.
  Widget _ladderCard() {
    final tier = seasonTier(_seasonPoints, localeName: _l10n.localeName);
    final days = ladderDaysLeft(DateTime.now());
    return Container(
      key: const ValueKey('arena-ladder-card'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: _panel.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _line),
      ),
      child: Row(children: [
        const Icon(Icons.emoji_events_rounded, color: _gold, size: 20),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_l10n.arenaMatchRungTierPoints(_rung, tier, _seasonPoints),
                    key: const ValueKey('arena-ladder-points'),
                    style: const TextStyle(
                        color: _text,
                        fontSize: 13,
                        fontWeight: FontWeight.w700)),
                Text(
                    _toNextRung > 0
                        ? _l10n.arenaMatchToNextRungSeason(_toNextRung, days)
                        : _l10n.arenaTopRungSeasonEnd(days),
                    key: const ValueKey('arena-ladder-days'),
                    style: const TextStyle(color: _dim, fontSize: 11)),
              ]),
        ),
      ]),
    );
  }

  /// Groups: the house's weekly goal and the viewer's own progress toward it.
  /// The house has no other members yet, so nothing but this viewer's finished
  /// episodes counts - a house total would be a number about nobody.
  Widget _groupCard() {
    final house =
        teaHouses(localeName: Localizations.localeOf(context).languageCode).first;
    final mine = _episodes;
    final done = groupEpisodesTowardGoal(houseEpisodes: 0, mine: mine);
    return Container(
      key: const ValueKey('arena-group-card'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: _panel.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text('${house.emblem} ${house.name}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: _text, fontSize: 12.5, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 8),
          Text(_l10n.arenaGroupProgress(done, TeaHouse.goal),
              key: const ValueKey('arena-group-count'),
              style: const TextStyle(color: _goldDeep, fontSize: 11)),
        ]),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            key: const ValueKey('arena-group-bar'),
            value: groupGoalFraction(done),
            minHeight: 7,
            backgroundColor: _line,
            valueColor: const AlwaysStoppedAnimation<Color>(_gold),
          ),
        ),
        const SizedBox(height: 4),
        Text(
            _l10n.arenaMatchGroupGoal(TeaHouse.goal, mine),
            style: const TextStyle(color: _dim, fontSize: 11)),
      ]),
    );
  }

  Widget _emotes(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: _panel.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _line),
      ),
      child: Column(children: [
        Row(children: [
          Expanded(
            child: Opacity(
              // Three a round: at the limit the buttons went flat but still
              // looked live, and a fourth tap did nothing silently.
              opacity: _cheersUsedUp || _over ? 0.4 : 1,
              child: Wrap(spacing: 8, runSpacing: 6, children: [
                for (final e in HeroConfig.arenaEmotes(
                    localeName:
                        Localizations.localeOf(context).languageCode))
                  OutlinedButton(
                    key: ValueKey('arena-cheer-$e'),
                    // A cheer is power: +3 for my fighter, three a round, and
                    // the opponent sees the emote land.
                    onPressed: _over || _cheersUsedUp ? null : () => _cheer(e),
                    style: OutlinedButton.styleFrom(
                        foregroundColor: _gold,
                        disabledForegroundColor: _dim,
                        side: BorderSide(
                            color: _cheersUsedUp || _over ? _line : _goldDeep),
                        visualDensity: VisualDensity.compact),
                    child: Text(e),
                  ),
              ]),
            ),
          ),
          Image.asset('assets/arena/icon_cheer.png',
              key: const ValueKey('arena-icon-cheer'), width: 30, height: 30),
        ]),
        if (_cheersUsedUp || _over)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                  _over
                      ? _l10n.arenaMatchRoundIsOver
                      : _l10n.arenaMatchCheerLimit,
                  key: const ValueKey('arena-cheer-limit'),
                  style: const TextStyle(color: _dim, fontSize: 11)),
            ),
          ),
      ]),
    );
  }
}

/// A power bar drawn rather than a stock LinearProgressIndicator: bevel, inner
/// glow, segments, a gloss sweep and a notch for the other fighter's level.
class _ArenaPowerBar extends StatelessWidget {
  const _ArenaPowerBar(
      {required this.value, required this.color, required this.marker});
  final double value;
  final Color color;
  final double marker;

  @override
  Widget build(BuildContext context) => SizedBox(
      height: 12,
      child: CustomPaint(painter: _PowerBarPainter(value, color, marker)));
}

class _PowerBarPainter extends CustomPainter {
  _PowerBarPainter(this.value, this.color, this.marker);
  final double value;
  final Color color;
  final double marker;

  @override
  void paint(Canvas canvas, Size size) {
    // A bar laid out at zero width (first frame, or a test at a tiny size) has
    // no notch to draw and clamp(1.0, width - 1) would throw.
    if (size.width <= 4 || size.height <= 1) return;
    final r =
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(6));
    canvas.drawRRect(r, Paint()..color = const Color(0xFF161018));
    canvas.save();
    canvas.clipRRect(r);
    final w = (size.width * value).clamp(0.0, size.width);
    if (w > 0) {
      final fill = Rect.fromLTWH(0, 0, w, size.height);
      canvas.drawRect(
          fill,
          Paint()
            ..shader = LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  color.withValues(alpha: 0.95),
                  color.withValues(alpha: 0.5),
                ]).createShader(fill));
      // Inner glow on the upper edge: the bar reads as lit, not flat.
      canvas.drawRect(Rect.fromLTWH(0, 0, w, size.height * 0.4),
          Paint()..color = Colors.white.withValues(alpha: 0.18));
    }
    final tick = Paint()
      ..color = const Color(0x59000000)
      ..strokeWidth = 1;
    for (var i = 1; i < 5; i++) {
      final x = size.width * i / 5;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), tick);
    }
    // Gloss sweep.
    canvas.drawRect(
        Rect.fromLTWH(size.width * 0.1, -size.height, size.width * 0.16,
            size.height * 2),
        Paint()..color = Colors.white.withValues(alpha: 0.09));
    canvas.restore();
    // Notch: where the other fighter stands.
    final mx = (size.width * marker).clamp(1.0, size.width - 1);
    canvas.drawLine(Offset(mx, 0), Offset(mx, size.height),
        Paint()
          ..color = Colors.black
          ..strokeWidth = 3);
    canvas.drawLine(Offset(mx, 0), Offset(mx, size.height),
        Paint()
          ..color = const Color(0xFFF5C451)
          ..strokeWidth = 1.4);
    canvas.drawRRect(
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = Colors.white.withValues(alpha: 0.16));
  }

  @override
  bool shouldRepaint(_PowerBarPainter old) =>
      old.value != value || old.marker != marker || old.color != color;
}
