import 'dart:async';
import '../../core/cta_height.dart';

import 'package:flutter/material.dart';

import '../../core/hero_config.dart';
import '../../core/zt.dart';
import '../../l10n/app_localizations.dart';
import '../../services/arena/arena_social.dart';
import '../../services/api/mock_api.dart';
import '../../services/arena/arena_watch.dart';
import '../../services/drama/drama_service.dart';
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

  /// What "Watch to power up" does. Null opens the user's next episode in the
  /// real player; tests inject their own so no network is needed.
  final Future<bool> Function(BuildContext context)? watchOpener;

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

  late Duration _left;
  Timer? _tick;
  bool _over = false;
  /// False for the first two seconds of the result overlay.
  bool _resultArmed = false;
  Timer? _armTimer;
  bool _settled = false;
  bool _settling = false;

  /// What the settlement actually paid, once it has run: coins granted by
  /// the shared games pot, and coins left in that pot today afterwards.
  int _coinsWon = 0;
  int _potLeft = -1;
  int _points = 0;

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

  int get _myPower =>
      _watchPower.clamp(0, HeroConfig.arenaPowerCeiling);

  /// The round's length in seconds, and how much of it has gone.
  int get _roundSec => HeroConfig.arenaRoundSeconds;
  int get _elapsedSec => (_roundSec - _left.inSeconds).clamp(0, _roundSec);

  /// The opponent's power right now: the figure the lobby showed, walked up
  /// across the round so both bars move for the whole round.
  int get _theirPower => opponentPowerAt(
        finalPower: widget.opponentPower,
        elapsedSec: _elapsedSec,
        roundSec: _roundSec,
      );

  bool get _cheersUsedUp => _cheers >= HeroConfig.arenaCheersPerRound;

  @override
  void initState() {
    super.initState();
    WeatherLayer.hold();
    CharacterPeek.hold();
    // The visit's own meter, so a gain shows after every episode even on a
    // day whose round and daily caps are already full.
    ArenaWatchClock.instance.beginSession();
    _left = Duration(seconds: HeroConfig.arenaRoundSeconds);
    // A round that was started and left keeps running in real time: coming
    // back finds less of it, never a fresh 30 minutes. Read after the clock
    // has hydrated, so the stored start is not overwritten by an empty one.
    ArenaWatchClock.instance.ensureLoaded().then((_) {
      if (!mounted) return;
      final startedAt = ArenaWatchClock.instance.roundStartedAt();
      if (startedAt == null) {
        ArenaWatchClock.instance.markRoundStart(DateTime.now());
        return;
      }
      final roundSec = HeroConfig.arenaRoundSeconds;
      final left = roundSec - DateTime.now().difference(startedAt).inSeconds;
      setState(() => _left = Duration(seconds: left.clamp(0, roundSec)));
    });
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _over) return;
      if (_left.inSeconds <= 1) {
        setState(() => _left = Duration.zero);
        _finish();
        return;
      }
      setState(() => _left = _left - const Duration(seconds: 1));
      // Silent while the player is opening: the round clock is not on screen.
      if (_left.inSeconds <= 5 && !_opening) ArenaSound.instance.tick();
    });
    _loadPower();
    _loadSeason();
    ArenaSound.instance.warm(PackCharacters.activeId, match: true);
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
    final mine = _myPower;
    final theirs = _theirPower;
    final outcome = duelOutcome(mine: mine, theirs: theirs);
    setState(() {
      _over = true;
      _outcome = outcome;
      // Points ride the dashboard's own values, plus the views this round
      // actually counted. A round that watched nothing pays nothing.
      _points = pointsForOutcome(outcome) +
          HeroConfig.arenaPointsPerView *
              ArenaWatchClock.instance.viewsThisRound();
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
      final store = await ArenaSocialStore.open();
      final now = DateTime.now();
      final key = roundKey(now);
      if (!store.matchRoundPaid(key)) {
        // The ladder pays for watching, not for a win. A settled round
        // multiplies the day's watching at read; it never writes points.
        // The marker is the match's own: the social challenge's marker
        // settles a different flow and must never consume this one.
        final ladder = await ArenaLadderLedger.open();
        await ladder.capture(now: now);
        await ladder.noteRoundFactor(now, arenaRoundFactor(_outcome));
        await store.markMatchRoundPaid(key);
      }
      // Coins ride the one balance and the one wallet history, through the
      // one shared games pot: the round's points — the result's points plus
      // the counted views — convert at HeroConfig.gamePointsPerCoin under
      // the pot's daily cap, shared with Snake and Match-3
      // (docs/HERO_SETTINGS.md). A win pays more than a loss because the
      // points say so; no Arena coin may pass any other door.
      final ledger = MockApi.instance;
      await ledger.ensureLoaded();
      final grant = ledger.creditGamePotPoints(
        sourceId: 'arena-round:$key',
        points: _points,
        type: 'arena_round',
      );
      _coinsWon = grant.coins;
      _potLeft = grant.cap - grant.earnedToday;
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

  /// True while the arena bed is silenced for the episode player.
  bool _silenced = false;

  /// "Watch to power up" opens the user's next episode in the real player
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
      if (mounted && gain > 0) {
        showAppToastInfo(
            context,
            (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).arenaWatchGainToast(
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

  String get _clock {
    final m = _left.inMinutes;
    final s = _left.inSeconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final ceiling = HeroConfig.arenaPowerCeiling;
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
                              _clamp(Text(
                                  '${widget.modeTitle ?? zt('挑战赛', 'Challenge')}'
                                  ' · '
                                  '${zt('第 ${widget.round} 轮', 'Round ${widget.round} of ${HeroConfig.arenaRoundsPerDay}')}',
                                  style: const TextStyle(
                                      color: _text,
                                      fontFamily: 'Cinzel',
                                      fontSize: 19,
                                      fontWeight: FontWeight.w700))),
                              _clamp(Text(
                                  _over
                                      ? zt('回合结束', 'Round over')
                                      : zt('剩余 $_clock · 每轮 ${HeroConfig.arenaRoundMinutes} 分钟',
                                          '$_clock left · ${HeroConfig.arenaRoundMinutes} minutes a round'),
                                  key: const ValueKey('arena-round-clock'),
                                  style: const TextStyle(
                                      color: _dim, fontSize: 11.5))),
                            ]),
                      ),
                    ]),
                    const SizedBox(height: 8),
                    _versus(me, opp),
                    const SizedBox(height: 10),
                    _bars(ceiling),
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
                            myPower: _myPower,
                            opponentPower: _theirPower,
                            ceiling: ceiling),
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
                                          ? zt('已结算', 'Settled')
                                          : zt('结算本回合', 'Settle this round'))
                                      : zt('去看剧蓄力', 'Watch to power up'),
                                  style: const TextStyle(
                                      color: _text,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800))),
                              _clamp(Text(
                                  _over
                                      ? zt('本回合 $_points 分 · 观看加成 ×${arenaRoundFactor(_outcome).toStringAsFixed(2)}',
                                      'Round $_points · watching ×${arenaRoundFactor(_outcome).toStringAsFixed(2)} today')
                                      : zt('看得越多，战力越高',
                                          'More watching, more power'),
                                  style: const TextStyle(
                                      color: _text, fontSize: 10.5))),
                            ]),
                      ),
                    ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                        zt('对手为模拟对手，非真人。', 'The opponent is simulated, not a live player.'),
                        style: const TextStyle(color: _dim, fontSize: 11)),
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
    final mine = _myPower;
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
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(
                  draw
                      ? zt('平局', 'DRAW')
                      : (won ? zt('胜利', 'VICTORY') : zt('失败', 'DEFEAT')),
                  style: TextStyle(
                      fontFamily: 'Cinzel',
                      fontSize: 34,
                      letterSpacing: 2,
                      fontWeight: FontWeight.w900,
                      color: draw ? _text : (won ? _gold : _crimson))),
              const SizedBox(height: 2),
              Text(draw
                  ? zt('平局', 'Draw')
                  : (won ? zt('你赢了', 'You won') : zt('你输了', 'You lost')),
                  style: const TextStyle(color: _text, fontSize: 15)),
              const SizedBox(height: 4),
              Text('${zt('对', 'vs')} ${widget.opponentName}',
                  style: const TextStyle(color: _dim, fontSize: 13)),
              const SizedBox(height: 16),
              row(zt('我的战力', 'My power'), mine, _gold),
              const SizedBox(height: 6),
              row(zt('对手战力', 'Opponent power'), theirs, _crimson),
              const SizedBox(height: 10),
              // The settlement line: what the round's points became in the
              // shared pot, and what is left in that pot today. Before the
              // settle lands it shows the points alone.
              Text(
                  _settled
                      ? zt('本回合 $_points 分 → +$_coinsWon 金币 · 今日共享奖池还剩 $_potLeft 枚',
                          'Round $_points points → +$_coinsWon coins · $_potLeft left in today\'s shared pot')
                      : zt('本回合 $_points 分', 'Round $_points points'),
                  style: const TextStyle(color: _dim, fontSize: 12.5)),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                // 46 is the floor; the label decides the rest (D3's shape).
                height: ctaMinHeight(context,
                    fraction: 46,
                    label: zt('返回', 'Back'),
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
                    child: Text(zt('返回', 'Back'),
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
              child: Text('${me.name} · ${zt('我', 'You')}',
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
                  child: _clamp(Text(zt('进行中', 'LIVE'),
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

  Widget _bars(int ceiling) {
    final ceil = ceiling <= 0 ? 1 : ceiling;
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
        bar(zt('我的战力', 'My power'), _myPower, _gold,
            (_theirPower / ceil).clamp(0.0, 1.0)),
        const SizedBox(height: 8),
        bar(zt('对手战力', 'Opponent power'), _theirPower, _crimson,
            (_myPower / ceil).clamp(0.0, 1.0)),
        const SizedBox(height: 6),
        Align(
            alignment: Alignment.centerRight,
            child: Text(
                zt('上限 $ceiling · 助威 $_cheers/${HeroConfig.arenaCheersPerRound}',
                    'Ceiling $ceiling · cheers $_cheers/${HeroConfig.arenaCheersPerRound}'),
                style: const TextStyle(color: _goldDeep, fontSize: 11))),
        const SizedBox(height: 4),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
              zt('本次 +${ArenaWatchClock.instance.sessionWp()} 战力',
                  '+${ArenaWatchClock.instance.sessionWp()} power this visit'),
              key: const ValueKey('arena-session-gain'),
              style: const TextStyle(color: _goldDeep, fontSize: 11)),
        ),
        const SizedBox(height: 4),
        // A new account starts at 0 against a 199 opponent, which looks broken
        // without saying what moves the number.
        Text(
            zt('战力只来自观看：每分钟和每看完一集都会让它上涨',
                'Power comes from watching: every minute and every finished '
                'episode raise it'),
            style: const TextStyle(color: _dim, fontSize: 11, height: 1.3)),
      ]),
    );
  }

  /// Ladder: the climb the round counts toward. The rung comes from the
  /// ledger, which pays for watching and never for a win, so a player who
  /// duels rarely still finds this card moving.
  Widget _ladderCard() {
    final tier = seasonTier(_seasonPoints);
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
                Text(zt('第 $_rung 级 · $tier · $_seasonPoints 分',
                        'Rung $_rung · $tier · $_seasonPoints pts'),
                    key: const ValueKey('arena-ladder-points'),
                    style: const TextStyle(
                        color: _text,
                        fontSize: 13,
                        fontWeight: FontWeight.w700)),
                Text(
                    _toNextRung > 0
                        ? zt('还差 $_toNextRung 集升级 · 赛季还剩 $days 天',
                            '$_toNextRung episodes to the next rung · season ends in $days days')
                        : zt('最高级 · 赛季还剩 $days 天', 'Top rung · season ends in $days days'),
                    key: const ValueKey('arena-ladder-days'),
                    style: const TextStyle(color: _dim, fontSize: 11)),
              ]),
        ),
      ]),
    );
  }

  /// Groups: the group's weekly episode goal and how far it has come. The
  /// viewer's own finished episodes count toward it.
  Widget _groupCard() {
    final house = kTeaHouses.first;
    final mine = _episodes;
    final done = groupEpisodesTowardGoal(
        houseEpisodes: house.weeklyEpisodes, mine: mine);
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
          Text(zt('$done/${TeaHouse.goal} 集', '$done/${TeaHouse.goal} episodes'),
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
            zt('群目标 ${TeaHouse.goal} 集 · 你贡献了 $mine 集',
                'Group goal ${TeaHouse.goal} episodes · you added $mine'),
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
                for (final e in HeroConfig.arenaEmotes)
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
                      ? zt('本回合已结束', 'This round is over')
                      : zt('本回合助威已用完', 'Cheer limit reached'),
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
