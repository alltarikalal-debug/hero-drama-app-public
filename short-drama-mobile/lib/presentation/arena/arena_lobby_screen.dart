import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/cta_height.dart';
import '../../core/hero_config.dart';
import '../character/widgets/character_peek.dart';
import '../../services/character/pack_characters.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/hero_logo_safe_zone.dart';
import '../weather/widgets/weather_layer.dart';
import 'arena_match_screen.dart';
import 'arena_world.dart';
import 'arena_motion.dart';
import '../../theme/app_theme.dart';
import '../../theme/world_theme.dart';
import '../../services/arena/arena_sound.dart';
import '../../services/arena/arena_duel.dart';
import '../../services/arena/arena_social.dart';
import '../../services/arena/arena_ladder.dart';
import '../../services/arena/arena_modes.dart';
import '../../services/level_service.dart';
import '../../services/arena/arena_round.dart';
import '../../services/arena/arena_watch_clock.dart';
import '../../services/drama/drama_service.dart';
import '../../services/firebase/remote_config_service.dart';
import 'arena_mute_button.dart';
import '../../widgets/music_mute_button.dart';
import '../../services/character/avatar_resolver.dart';

Color _cw(Color classic, Color world) =>
    WorldTheme.accent == null ? classic : world;

// Dark Arena room from the design sheet: near-black ground, gold for rewards,
// crimson for the action.
Color get _bg => _cw(AppTheme.wineBlack, AppTheme.backgroundDarkBlue);
Color get _bg2 => _cw(AppTheme.wineDeep, AppTheme.surfaceDarkBlue);
Color get _panel => _cw(AppTheme.winePanel, AppTheme.backgroundDarkBlueSecondary);
const _ink = AppTheme.cream; // primary text
const _dim = AppTheme.bronzeDim;
const _gold = AppTheme.goldBright;
const _goldDeep = Color(0xFFD4902A); // the value on a bar, one step down from _gold
Color get _line => _cw(AppTheme.bronze, AppTheme.accentBlueDark.withValues(alpha: 0.7));
Color get _red => _cw(AppTheme.crimson, AppTheme.accentBlueDark);
Color get _paper => _bg;

/// Arena lobby (phase 2): today's round allowance, the peak window and the
/// three modes, all read from the dashboard's `arena` block so every number
/// on this page has a control behind it. Opponents are seeded locally and the
/// copy says so; nothing here implies live player-versus-player.
class ArenaLobbyScreen extends StatefulWidget {
  const ArenaLobbyScreen({super.key, this.now});

  /// Injected clock for tests; defaults to the real one.
  final DateTime Function()? now;

  @override
  State<ArenaLobbyScreen> createState() => _ArenaLobbyScreenState();
}

class _ArenaLobbyScreenState extends State<ArenaLobbyScreen>
    with ArenaSoundState<ArenaLobbyScreen> {
  /// The screen's own language, from the tree rather than the process-wide
  /// ZT.code: a widget and the test that mounts it then agree on it.
  AppLocalizations get _l10n =>
      AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'));

  @override
  String? get soundCharId => PackCharacters.activeId;

  bool _musicHeld = false;

  /// The lobby list's own position, so the edge fade can tell whether there is
  /// anything below the fold. A fade over content that already fits would dim
  /// the last row to say "more below" when there is nothing below.
  final ScrollController _listScroll = ScrollController();
  bool _listScrolls = false;

  void _syncListScroll() {
    if (!mounted) return;
    final scrolls =
        _listScroll.hasClients && _listScroll.position.maxScrollExtent > 0.5;
    if (scrolls != _listScrolls) setState(() => _listScrolls = scrolls);
  }

  ArenaMode? _mode;

  // The ladder's standing, computed by the ledger from verified watching.
  int _seasonPoints = 0;
  int _rung = 1;
  int _toNextRung = 0;
  int _bestRung = 0;
  bool _promotedToday = false;
  int _roundsLeft = 0;
  int _mineToday = 0;

  /// The house the player belongs to. Assigned from the active character, so
  /// there is never an empty group and never a join flow.
  TeaHouse _houseFor(String locale) {
    final houses = teaHouses(localeName: locale);
    return houses.isEmpty
        ? const TeaHouse('t0', '🏮', 'House', 0, 0)
        : houses[PackCharacters.activeId.hashCode.abs() % houses.length];
  }
  _Opponent? _pick;

  /// The round the server dealt, once it has answered.
  ///
  /// The rows on screen come from here when it has: GET /arena/opponents both
  /// deals the opponent and ISSUES the match, and the settle accepts only the
  /// opponent it issued. A locally picked fighter could never be settled, which
  /// is why every round used to pay nothing.
  ArenaRound? _round;
  bool _roundAsked = false;

  DateTime get _now => (widget.now ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    _listScroll.addListener(_syncListScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncListScroll());
    WeatherLayer.hold();
    CharacterPeek.hold();
    // The Arena screens carry their own sound switch, so the floating music
    // button stays out of the Arena.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // A screen can unmount before this runs; releasing only what we took
      // keeps the hold count honest, or the button stays hidden app-wide.
      if (!mounted) return;
      MusicMuteButton.holdForScreen();
      _musicHeld = true;
    });
    // Today's opponents are paced from the player's own watch history, which
    // has to be read before the rows can show a fair number.
    ArenaWatchClock.instance.ensureLoaded().then((_) {
      if (mounted) setState(() {});
    });
    // Nothing was pre-selected, so the round button sat dead with no obvious
    // reason. Today's first opponent and the first open mode are the default;
    // the viewer can still change either.
    final ops = _opponents;
    if (ops.isNotEmpty) _pick = ops.first;
    // Only the mode itself is needed here, not its label: resolving a
    // localisation in initState throws (dependOnInheritedWidgetOfExactType
    // before initState completed), and a locale change has to re-label the
    // tiles anyway, which only a build-time read can do.
    final enabled = _enabledModes();
    if (enabled.isNotEmpty) _mode = enabled.first;
    _loadRound();
    _loadStandings();
  }

  /// True when this build talks to a real server, the only case where a round
  /// can be issued at all.
  bool get _serverBuild {
    try {
      return !RemoteConfigService.instance.isOfflineBundle &&
          RemoteConfigService.instance.apiBaseUrl.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Asks the server for this round, which also issues the match.
  ///
  /// One ask per screen: the endpoint is idempotent per round, and asking again
  /// on every rebuild would issue nothing new but would churn the queue.
  Future<void> _loadRound() async {
    if (_roundAsked) return;
    // Only a build that names a server has a round to ask for. The offline
    // build keeps its local cast: the mock feed has no match to issue, and a
    // row it invented could never be settled.
    if (!_serverBuild) return;
    _roundAsked = true;
    final res = await DramaService.instance
        .fetchArenaRound(charId: PackCharacters.activeId);
    res.fold(onSuccess: (round) {
      if (!mounted) return;
      setState(() {
        _round = round;
        final ops = _opponents;
        _pick = ops.isEmpty ? null : ops.first;
      });
    }, onFailure: (e) {
      // The local cast still fills the screen so the lobby works offline; the
      // round it starts cannot be settled, and the match screen says so.
      debugPrint('ARENA lobby: no round from the server (${e.code}); showing '
          'the local cast, and this round will pay nothing');
    });
  }

  /// Reads the ladder ledger and the round count for the mode tiles. Nothing
  /// here writes a score: the ledger computes points at read, and the tile
  /// only shows what it finds.
  Future<void> _loadStandings() async {
    try {
      ArenaLadderLedger.attach();
      final ledger = await ArenaLadderLedger.open();
      await ledger.capture();
      final now = DateTime.now();
      await ledger.markVisit(now: now);
      final store = await ArenaSocialStore.open();
      var left = 0;
      for (var i = 0; i < HeroConfig.arenaRoundsPerDay; i++) {
        final slot = DateTime(now.year, now.month, now.day, (i * 8) % 24);
        // A slot is spent by the main match's settlement, counted on the
        // match's own marker: the social challenge settling its round must
        // not eat one of the day's match rounds.
        if (!store.matchRoundPaid(roundKey(slot))) left += 1;
      }
      final mine = await LevelService().episodesToday(now);
      if (!mounted) return;
      setState(() {
        _seasonPoints = ledger.seasonPoints;
        _rung = ledger.rung;
        _toNextRung = ledger.episodesToNextRung;
        _bestRung = ledger.bestRung;
        _promotedToday = ledger.promotedOn(now);
        _roundsLeft = left;
        _mineToday = mine;
      });
    } catch (_) {
      // The tiles still work with their defaults; a read failure must not
      // block the lobby.
    }
  }

  @override
  void dispose() {
    _listScroll.removeListener(_syncListScroll);
    _listScroll.dispose();
    WeatherLayer.release();
    CharacterPeek.release();
    if (_musicHeld) MusicMuteButton.releaseForScreen();
    super.dispose();
  }

  List<_Opponent> get _opponents {
    // The server's round is the round. It deals a real player when one is
    // waiting in this round and band, and its own cast when nobody is; the
    // settle accepts only the opponent it issued, so these are the rows.
    final round = _round;
    if (round != null && round.opponents.isNotEmpty) {
      final rnd = math.Random(20261202);
      final key = round.roundKey.isEmpty ? roundKey(_now) : round.roundKey;
      final myPace = ArenaWatchClock.instance.pace7();
      return [
        for (final o in round.opponents)
          _Opponent(
            id: o.id,
            name: o.name,
            simulated: o.simulated,
            weeklyPoints: o.weeklyPoints,
            power: o.finalPower ??
                opponentFinalPower(
                  k: opponentFraction(
                      pace7: myPace, roundKey: key, opponentId: o.id),
                  episodeYieldPower: HeroConfig.arenaEpisodeYieldPower,
                ),
            wins: rnd.nextInt(30),
            losses: rnd.nextInt(20),
          ),
      ];
    }
    final all = HeroConfig.arenaFighterNames.values.toList();
    // Never offer the player's own fighter as the opponent (two identical
    // figures facing each other). Falls back to the full list only if that
    // would leave nobody.
    final others = all
        .where((n) => _charIdFor(n) != PackCharacters.activeId)
        .toList();
    final names = others.isEmpty ? all : others;
    final rnd = math.Random(20261202);
    final out = <_Opponent>[];
    // One row per fighter name: with 6 rows and 5 names, #1 and #6 shared a
    // name, a ValueKey and the selection highlight.
    final count = names.isEmpty ? 6 : names.length;
    final key = roundKey(_now);
    final myPace = ArenaWatchClock.instance.pace7();
    for (var i = 0; i < count; i++) {
      final name = names.isEmpty
          ? _l10n.arenaRival(i + 1)
          : names[i % names.length];
      // The row's power is the figure the round walks up to: derived from the
      // player's own watching pace, so it is winnable on a new account and
      // still reachable for a heavy viewer, and stable within the slot.
      final power = opponentFinalPower(
        k: opponentFraction(
            pace7: myPace, roundKey: key, opponentId: name),
        episodeYieldPower: HeroConfig.arenaEpisodeYieldPower,
      );
      out.add(_Opponent(
        id: name,
        name: name,
        power: power,
        wins: rnd.nextInt(30),
        losses: rnd.nextInt(20),
      ));
    }
    // No ceiling filter. Opponent power is derived as a fraction of the round's
    // own yield, so a filter against arenaPowerCeiling (205) could never remove
    // a row - it never has. The derivation already decides who is too strong,
    // and a second mechanism that has never dropped anyone is a second opinion
    // nobody asked for.
    return out;
  }

  bool get _peakNow {
    final h = _now.hour;
    final a = HeroConfig.arenaPeakHourStart;
    final b = HeroConfig.arenaPeakHourEnd;
    return HeroConfig.arenaPeakMultiplier > 1 && h >= a && h < b;
  }

  String _hm(int hour) => '${hour.toString().padLeft(2, '0')}:00';

  @override
  Widget build(BuildContext context) {
    // Same one key as the Arena screen: `arena.enabled`, default on.
    if (!HeroConfig.arenaEnabled) {
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(_l10n.arenaClosed,
                    style:
                        const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).arenaNotOpenMessage,
                    textAlign: TextAlign.center),
                const SizedBox(height: 16),
                TextButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    child: Text(_l10n.backLabel)),
              ]),
            ),
          ),
        ),
      );
    }
    final pad = logoSafePadding(context);
    // Edge to edge: the system nav bar is painted over the app, so the list
    // has to end above it. 56 of its own room was not enough on a three-button
    // bar (the Start round button's bottom border was clipped, screen pass).
    return Scaffold(
      backgroundColor: _paper,
      body: Stack(children: [
        // The court behind the list. The lobby was a flat gradient while the
        // match already sat in the courtyard.
        const Positioned.fill(
            child: ArenaCourtBackdrop(opacity: 0.5, scrim: Color(0xFF0A0509))),
        Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              _bg.withValues(alpha: 0.74),
              _bg2.withValues(alpha: 0.84),
            ],
          ),
        ),
        child: SafeArea(
          child: Column(children: [
            Expanded(child: _ListEdgeFade(
            // Every scale, not only above 1.5x: the pinned rounds card ends
            // the list's viewport at any text size, so at 1.0x a row was cut
            // flat at the fold with nothing to say the list continued.
            show: _listScrolls,
            child: ListView(
            controller: _listScroll,
            // The CTA and the rounds card are pinned below this list, so the
            // list's own bottom padding only has to keep the last row off the
            // pinned block's edge. The 44 that kept the scrolling button clear
            // of the system bar went with the button.
            //
            // The fade dims the last dp above the fold, so the list reserves
            // its height below the last row: without that the final row ends
            // inside the dimmed band and reads as cut. The pinned card is a
            // Column sibling, not an overlay, so the viewport already ends at
            // its top edge and padding equal to the card would only add a
            // blank strip of the card's height at the end of the scroll.
            padding: EdgeInsets.fromLTRB(pad + 12, 8, pad + 12,
                12 + (_listScrolls ? arenaListFadeHeight(context) : 0)),
            children: [
              Row(children: [
                const HeroLogoSafeZone(height: 44),
                const Spacer(),
                const ArenaMuteButton(color: _ink),
                const SmartBackButton(color: _ink),
              ]),
              const SizedBox(height: 6),
              if (_l10n.localeName == 'zh')
              Image.asset('assets/arena/arena_mark.png',
                  key: const ValueKey('arena-mark'),
                  height: 56,
                  alignment: Alignment.centerLeft,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink()),
              // D8: the title and the badge were in one row, and the badge is a
              // fixed-size sibling that does not yield. At 320/200% it took the
              // row and left the title 88.5 dp wide and 178 tall, so the screen
              // read "AR / E..." in Cinzel. Two lines and an ellipsis were a
              // backstop that had already been fought over at 100%.
              //
              // The badge now sits below the title at every scale, so the title
              // owns its row and reads whole. Structural, not a special case at
              // a scale: a title that shares a row with a fixed badge is one
              // locale away from being cut again.
              Text(_l10n.arenaLobbyTitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontFamily: 'Cinzel',
                      fontSize: 32,
                      color: _ink,
                      fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  decoration: BoxDecoration(
                      color: _red, borderRadius: BorderRadius.circular(4)),
                  child: Text(_l10n.arenaSimulatedRivals,
                      style:
                          const TextStyle(color: Colors.white, fontSize: 10.5)),
                ),
              ),
              const SizedBox(height: 12),
              ArenaReveal(delay: const Duration(milliseconds: 0), dy: 22, child: _playerCard()),
              const SizedBox(height: 10),
              if (HeroConfig.arenaPeakMultiplier > 1)
                ArenaReveal(delay: const Duration(milliseconds: 160), dy: 22, child: _peakCard()),
              if (HeroConfig.arenaPeakMultiplier > 1) const SizedBox(height: 10),
              _modeRow(),
              const SizedBox(height: 10),
              ArenaReveal(
                  delay: const Duration(milliseconds: 300),
                  dy: 26,
                  child: _modePanel()),
              const SizedBox(height: 14),
              const SizedBox(height: 10),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Image.asset('assets/images/coin.png',
                    key: const ValueKey('arena-icon-coin'), width: 20, height: 20),
                const SizedBox(width: 8),
                Expanded(
                  // Coins and season points are two different currencies and the
                  // one line said only the second. Both are read from config, so
                  // a tuned rate can never leave the copy behind.
                  child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _l10n.arenaCoinsLine(HeroConfig.coinArenaEpisodeCoins,
                              HeroConfig.coinArenaCoinsPerMinute),
                          style: TextStyle(color: _dim, fontSize: 11.5),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _l10n.arenaSeasonPointsLine(
                              HeroConfig.arenaPointsPerEpisode * 3,
                              HeroConfig.arenaPointsPerEpisode,
                              HeroConfig.arenaPointsPerStreakDay),
                          style: TextStyle(color: _dim, fontSize: 11.5),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _l10n.arenaDailyCapLine(HeroConfig.coinDailyCeiling),
                          style: TextStyle(color: _dim, fontSize: 11.5),
                        ),
                      ]),
                ),
              ]),

            ],
          ))),
            // Pinned: the rounds card and the CTA are one block, outside the
            // scrolling clip. They are the same decision - how long a round is,
            // and starting one - and inside the list the card was sliced
            // mid-line at the fold, six dp above a red button. A line cut in
            // half reads as broken however it was clipped, so the block that
            // must always be whole sits where nothing can cut it.
            Padding(
              padding: EdgeInsets.fromLTRB(pad + 12, 6, pad + 12, 12),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                ArenaReveal(
                    delay: const Duration(milliseconds: 90),
                    dy: 22,
                    child: _roundsCard()),
                const SizedBox(height: 10),
                _startButton(),
              ]),
            ),
          ]),
        ),
        ),
      ]),
    );
  }

  Widget _playerCard() {
    final c = PackCharacters.byId(PackCharacters.activeId);
    return Container(
      key: const ValueKey('arena-player-card'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _line),
      ),
      child: Row(children: [
        Container(
          width: 58,
          height: 58,
          decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: _gold, width: 2)),
          child: ClipOval(
              child: Image.asset(c.portrait,
                  fit: BoxFit.cover, alignment: Alignment.topCenter)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_l10n.arenaYouWith(c.name),
                style: const TextStyle(
                    color: _ink, fontSize: 16, fontWeight: FontWeight.w800)),
            Text(c.tagline, style: const TextStyle(color: _dim, fontSize: 12)),
          ]),
        ),
        Image.asset('assets/arena/faction_emblem.png',
            key: const ValueKey('arena-faction-emblem'), width: 48, height: 48),
      ]),
    );
  }

  Widget _roundsCard() {
    final rounds = HeroConfig.arenaRoundsPerDay;
    final episodes = HeroConfig.arenaEpisodesPerRound;
    return Container(
      key: const ValueKey('arena-rounds-card'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _line),
      ),
      child: Row(children: [
        // height: 1 gave a 68 dp line box at 200% for Cinzel ink that measures
        // 91.7: the number was cut top and bottom. 1.35 is the box the face
        // needs.
        Text('$rounds', style: const TextStyle(
            fontFamily: 'Cinzel', fontSize: 34, color: _ink, height: 1.35)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_l10n.arenaRoundsToday,
                style: const TextStyle(
                    color: _ink, fontSize: 13, fontWeight: FontWeight.w700)),
            // Two nodes, no separator, and no ceiling: the cap was an
            // internal number a player reads as a target they can reach.
            Text(_l10n.arenaEpisodesPerRound(episodes),
                style: TextStyle(
                    color: _dim, fontSize: 11.5)),
          ]),
        ),
      ]),
    );
  }

  Widget _peakCard() {
    return Container(
      key: const ValueKey('arena-peak-card'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: _peakNow ? _cw(const Color(0xFF341210), AppTheme.cardDarkBlue) : _panel,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: _peakNow ? _gold : _line),
      ),
      child: Row(children: [
        Icon(_peakNow ? Icons.local_fire_department : Icons.schedule,
            size: 18, color: _peakNow ? _gold : _dim),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            _peakNow
                ? _l10n.arenaPeakNow(
                    _hm(HeroConfig.arenaPeakHourStart),
                    _hm(HeroConfig.arenaPeakHourEnd),
                    '${HeroConfig.arenaPeakMultiplier}')
                : _l10n.arenaPeak(
                    _hm(HeroConfig.arenaPeakHourStart),
                    _hm(HeroConfig.arenaPeakHourEnd),
                    '${HeroConfig.arenaPeakMultiplier}'),
            style: TextStyle(
                color: _ink,
                fontSize: 12,
                fontWeight: _peakNow ? FontWeight.w700 : FontWeight.w500),
          ),
        ),
      ]),
    );
  }

  /// The modes that are switched on, without their labels.
  ///
  /// initState needs this and must not touch localisations; the labelled list
  /// below is for drawing.
  List<ArenaMode> _enabledModes() => [
        if (HeroConfig.arenaChallengeEnabled) ArenaMode.challenge,
        if (HeroConfig.arenaLadderEnabled) ArenaMode.ladder,
        if (HeroConfig.arenaGroupsEnabled) ArenaMode.groups,
      ];

  List<_ModeInfo> _modes() {
    final all = <_ModeInfo>[
      _ModeInfo(
        ArenaMode.challenge,
        _l10n.arenaModeChallenge,
        Icons.sports_kabaddi,
        HeroConfig.arenaChallengeEnabled,
      ),
      _ModeInfo(
        ArenaMode.ladder,
        _l10n.arenaModeLadder,
        Icons.stairs,
        HeroConfig.arenaLadderEnabled,
      ),
      _ModeInfo(
        ArenaMode.groups,
        _l10n.arenaModeGroups,
        Icons.groups,
        HeroConfig.arenaGroupsEnabled,
      ),
    ];
    return all.where((m) => m.enabled).toList();
  }

  /// Three tiles in one row, one line of status each: the entry screen stays
  /// one screen, and the detail lives in the panel below.
  Widget _modeRow() {
    final modes = _modes();
    if (modes.isEmpty) return const SizedBox.shrink();
    // Three across is a 1x layout: 320 dp less the list's padding leaves each
    // tile 88, and at 200% "Challenge" needs more than 88 even on two lines.
    // Above the threshold the tiles stack, one per row - the same move as
    // separating the title and the badge instead of letting them fight over a
    // shared row. Below it nothing changes for the people not using large text.
    //
    // The 1.5 threshold alone was not enough. At 100% text on a 320 wide phone
    // the label box is 49 dp and "Challenge" needs about 60, so the tile broke
    // the word ("Chall/enge") while every 200% pass stayed clean, because the
    // tiles had already stacked by then. So the row is decided by whether the
    // longest title actually fits the box a third of the row gives it, measured
    // in the tile's own style at the current scale; the 1.5 threshold stays as
    // the floor for the cases the measurement cannot see (a font that arrives
    // late, a locale whose glyphs are wider than measured).
    return LayoutBuilder(builder: (context, box) {
      final big = MediaQuery.textScalerOf(context).scale(1.0) > 1.5 ||
          !_titlesFitRow(modes, box.maxWidth);
      if (big) {
        return Column(children: [
          for (var i = 0; i < modes.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            Row(children: [_modeTile(modes[i])]),
          ],
        ]);
      }
      return Row(children: [
        for (var i = 0; i < modes.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          _modeTile(modes[i]),
        ],
      ]);
    });
  }

  /// Whether every mode title fits one line in the box a three-across tile
  /// gives it, in the tile's own style at the current text scale.
  bool _titlesFitRow(List<_ModeInfo> modes, double rowWidth) {
    const tilePadding = 8.0 * 2;
    const iconAndGap = 15.0 + 5.0;
    final gaps = 8.0 * (modes.length - 1);
    final label = (rowWidth - gaps) / modes.length - tilePadding - iconAndGap;
    if (label <= 0) return false;
    final base = DefaultTextStyle.of(context).style;
    final style = base.merge(const TextStyle(
        fontSize: 12.5, fontWeight: FontWeight.w700));
    final scaler = MediaQuery.textScalerOf(context);
    for (final m in modes) {
      final painter = TextPainter(
        text: TextSpan(text: m.title, style: style),
        textDirection: Directionality.of(context),
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      if (painter.width > label) return false;
    }
    return true;
  }

  Widget _modeTile(_ModeInfo m) {
    final on = _mode == m.mode;
    return Expanded(
      child: InkWell(
        key: ValueKey('arena-mode-${m.mode.name}'),
        onTap: () {
          ArenaSound.instance.select();
          setState(() => _mode = m.mode);
        },
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
          decoration: BoxDecoration(
            color: on ? _cw(const Color(0xFF341210), AppTheme.cardDarkBlue) : _panel,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: on ? _gold : _line, width: on ? 1.5 : 1),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(m.icon, size: 15, color: on ? _gold : _dim),
              const SizedBox(width: 5),
              Flexible(
                // Two lines for the mode name and its status line: two tiles
                // share 320 minus padding, and one line each cut "Challenge"
                // and "Rung 1 - 2 eps" mid-word.
                child: Text(m.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: _ink,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700)),
              ),
            ]),
            const SizedBox(height: 3),
            Text(_statusLine(m),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: on ? _gold : _dim,
                    fontSize: 10.5,
                    fontWeight: on ? FontWeight.w700 : FontWeight.w500)),
          ]),
        ),
      ),
    );
  }

  /// The one line that makes a tile worth tapping: what the mode would give
  /// the player today.
  String _statusLine(_ModeInfo m) {
    switch (m.mode) {
      case ArenaMode.challenge:
        return _roundsLeft > 0
            ? _l10n.arenaRoundsLeft(_roundsLeft)
            : _l10n.arenaNoRoundsLeft;
      case ArenaMode.ladder:
        if (_promotedToday) return _l10n.arenaRungPromoted(_rung);
        return _toNextRung > 0
            ? '${_l10n.arenaRung(_rung)} · ${_l10n.arenaEpsBehind(_toNextRung)}'
            : _l10n.arenaRungTop(_rung);
      case ArenaMode.groups:
        // The house has no other members yet, so its week is this viewer's
        // week. Reporting a house total would report people who do not exist.
        final done = groupEpisodesTowardGoal(houseEpisodes: 0, mine: _mineToday);
        return _l10n.arenaGroupProgress(done, TeaHouse.goal);
    }
  }

  /// One panel, the selected mode's detail. Only one is ever on screen.
  Widget _modePanel() {
    if (_mode == ArenaMode.ladder) return _ladderPanel();
    if (_mode == ArenaMode.groups) return _groupPanel();
    return _opponentPanel();
  }

  Widget _opponentPanel() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(_l10n.arenaOpponentsToday,
          style: const TextStyle(
              color: _ink,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6)),
      const SizedBox(height: 6),
      for (final oe in _opponents.asMap().entries)
        ArenaReveal(
            key: ValueKey('arena-opp-reveal-${oe.value.name}'),
            delay: Duration(milliseconds: math.min(oe.key, 8) * 60),
            dy: 20,
            child: _opponentRow(oe.value)),
    ]);
  }

  /// The climb, in episodes. The number that matters is always the next rung,
  /// never the total: a rung is 2 to 15 episodes away by construction.
  Widget _ladderPanel() {
    final days = ladderDaysLeft(DateTime.now());
    final tier = seasonTier(_seasonPoints);
    final cur = ArenaLadder.rungStart(_rung);
    final next = _rung >= ArenaLadder.rungs ? cur : ArenaLadder.rungStart(_rung + 1);
    final frac = next > cur
        ? ((_seasonPoints - cur) / (next - cur)).clamp(0.0, 1.0)
        : 1.0;
    return Container(
      key: const ValueKey('arena-ladder-card'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.stairs, color: _gold, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(_l10n.arenaRungTier(_rung, tier),
                key: const ValueKey('arena-ladder-points'),
                style: const TextStyle(
                    color: _ink, fontSize: 14, fontWeight: FontWeight.w800)),
          ),
          Text(_l10n.arenaSeasonPointsShort(_seasonPoints),
              style: TextStyle(color: _goldDeep, fontSize: 12)),
        ]),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            key: const ValueKey('arena-ladder-bar'),
            value: frac,
            minHeight: 7,
            backgroundColor: _line,
            valueColor: const AlwaysStoppedAnimation<Color>(_gold),
          ),
        ),
        const SizedBox(height: 6),
        Text(
            _toNextRung > 0
                ? _l10n.arenaToNextRung(_toNextRung, _rung + 1, days)
                : _l10n.arenaTopRungSeasonEnd(days),
            key: const ValueKey('arena-ladder-days'),
            style: TextStyle(color: _dim, fontSize: 11.5)),
        if (_bestRung > _rung) ...[
          const SizedBox(height: 2),
          Text(_l10n.arenaBestRung(_bestRung),
              style: TextStyle(color: _dim, fontSize: 11)),
        ],
      ]),
    );
  }

  /// The house is a room and a theme. Its week is the viewer's own week: there
  /// are no other members yet, so any total that included them would be a
  /// number about people who do not exist. The cast disclosure stays.
  Widget _groupPanel() {
    final house = _houseFor(Localizations.localeOf(context).languageCode);
    final done = groupEpisodesTowardGoal(houseEpisodes: 0, mine: _mineToday);
    return Container(
      key: const ValueKey('arena-group-card'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _panel,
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
                    color: _ink, fontSize: 14, fontWeight: FontWeight.w800)),
          ),
          Text(_l10n.arenaGroupProgress(done, TeaHouse.goal),
              key: const ValueKey('arena-group-count'),
              style: TextStyle(color: _goldDeep, fontSize: 12)),
        ]),
        const SizedBox(height: 8),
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
        const SizedBox(height: 6),
        Text(_l10n.arenaYouWatchedThisWeek(_mineToday),
            style: TextStyle(color: _dim, fontSize: 11.5)),
        const SizedBox(height: 2),
        Text(_l10n.arenaHouseCastNote,
            style: TextStyle(color: _dim, fontSize: 10.5)),
      ]),
    );
  }

  Widget _opponentRow(_Opponent o) {
    final on = _pick?.name == o.name;
    return InkWell(
      key: ValueKey('arena-opponent-${o.name}'),
      onTap: () => setState(() {
        ArenaSound.instance.select();
        _pick = o;
        _mode ??= _modes().isEmpty ? null : _modes().first.mode;
      }),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: on ? _gold.withValues(alpha: 0.16) : _panel,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
              color: on ? _gold : _line),
        ),
        child: Row(children: [
          Builder(builder: (_) {
            final cid = _charIdFor(o.name);
            return Container(
              width: 30,
              height: 30,
              alignment: Alignment.center,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: on ? _gold : _line, width: 1.2),
                  color: _gold.withValues(alpha: 0.18)),
              child: Image.asset(
                  AvatarResolver.portraitFor(cid)!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Text(o.name.substring(0, 1),
                      style: const TextStyle(
                          color: _ink,
                          fontSize: 13,
                          fontWeight: FontWeight.w700))),
            );
          }),
          const SizedBox(width: 9),
          Expanded(
            child: Text(o.name,
                style: const TextStyle(
                    color: _ink, fontSize: 13, fontWeight: FontWeight.w600)),
          ),
          Text(_l10n.arenaPower(o.power),
              style: TextStyle(color: _dim, fontSize: 11.5)),
          const SizedBox(width: 8),
          // A real player has no win/loss record here: the server sends their
          // weekly points, and a made-up record beside a real person's name
          // would be a number about nobody.
          Text(
              o.simulated
                  ? '${o.wins}W · ${o.losses}L'
                  : _l10n.arenaPointsValue(o.weeklyPoints),
              style: TextStyle(color: _dim, fontSize: 11)),
        ]),
      ),
    );
  }

  Widget _startButton() {
    final ready = _mode != null && _pick != null;
    final label = ready
        ? _l10n.arenaStartRoundVs(_pick!.name)
        : _l10n.arenaPickModeAndOpponent;
    const labelStyle = TextStyle(fontSize: 14, fontWeight: FontWeight.w700);
    // D3: a fixed 46 dp box around a 14 sp label. At 200% the label is 74 dp of
    // ink, so it spilled out of the button, reached ink bottom 586.9 on a 568
    // screen and painted over the rounds card on the way down. 46 is the floor
    // and the label decides the rest, measured with the style and the scaler
    // the button actually paints with. maxLines null: the label carries an
    // opponent name, so it is data, not a phrase with a known length.
    // A floor, not a height. ctaMinHeight measures the label at the screen
    // width, and the button gives its label less than that: the 280 dp button
    // has its own horizontal padding, so at 320/200% the zh label wraps to two
    // lines and paints 76 dp of ink inside a 68 dp box - the ink ran below the
    // button's own bottom edge (label 32.6,490.0 181.1x76.0 in a box
    // 20.0,488.0 280.0x68.0). A ConstrainedBox keeps the design's floor and
    // lets the button take the height its label actually needs, which is the
    // same rule the floor was added for.
    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: ctaMinHeight(context,
            fraction: 46,
            label: label,
            style: labelStyle,
            // 12: ctaMinHeight now measures the label's glyph boxes, so the ink
            // is inside the height instead of being padded around.
            verticalPadding: 12,
            maxLines: null),
      ),
      child: FilledButton(
        key: const ValueKey('arena-start-round'),
        onPressed: ready
            ? _start
            : () => ArenaSound.instance.error(),
        style: FilledButton.styleFrom(
          backgroundColor: _red,
          disabledBackgroundColor: _panel,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: _gold)),
        ),
        child: Text(label, style: labelStyle),
      ),
    );
  }

  /// The fighter behind an opponent name: the name itself when it is a
  /// character, otherwise a stable pick for that name.
  String _charIdFor(String name) {
    final byName = PackCharacters.byIdOrNull(name.toLowerCase());
    if (byName != null) return byName.id;
    final others = PackCharacters.all.toList();
    if (others.isEmpty) return name;
    return others[name.hashCode.abs() % others.length].id;
  }

  void _start() {
    ArenaSound.instance.confirm();
    ArenaSound.instance.versus();
    final modes = _modes();
    final info = modes.firstWhere((m) => m.mode == _mode,
        orElse: () => modes.first);
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ArenaMatchScreen(
            opponentName: _pick!.name,
            opponentPower: _pick!.power,
            modeTitle: info.title,
            modeId: info.mode.name,
            // The figure the lobby picked for this opponent, so the match
            // cannot show a different fighter under the same name.
            opponentCharId: _charIdFor(_pick!.name),
            // The round the server issued, so the match settles that one
            // instead of looking the opponent up by name.
            issuedRoundKey: _round?.roundKey,
            issuedOpponentId: _pick!.id,
            opponentSimulated: _pick!.simulated)));
  }
}

enum ArenaMode { challenge, ladder, groups }

class _ModeInfo {
  const _ModeInfo(this.mode, this.title, this.icon, this.enabled);
  final ArenaMode mode;
  final String title;
  final IconData icon;
  final bool enabled;
}

class _Opponent {
  const _Opponent(
      {required this.id,
      required this.name,
      required this.power,
      required this.wins,
      required this.losses,
      this.simulated = true,
      this.weeklyPoints = 0});

  /// The id the server issued for this opponent, or the name for a row the
  /// lobby built itself.
  final String id;
  final String name;
  final int power;
  final int wins;
  final int losses;

  /// True for a simulated fighter. A real player is shown without the invented
  /// win/loss record, and the match screen carries no "simulated" line.
  final bool simulated;
  final int weeklyPoints;
}


/// How tall the lobby list's bottom fade is.
///
/// Proportional to the text so it never covers a whole line: a fade taller than
/// a line reads as a row that is switched off, not as "more below". At 1.0x it
/// is 14 dp against an 18.5 dp line; at 2.0x 28 dp against 37.
double arenaListFadeHeight(BuildContext context) =>
    (14.0 * MediaQuery.textScalerOf(context).scale(1.0)).clamp(12.0, 32.0);

/// A fade at the bottom edge of the scrolling list, drawn inside the list's own
/// clip so it dims the line the clip cuts instead of hiding a row. Nothing is
/// drawn when [show] is false, which is whenever the content fits and there is
/// nothing below the fold to point at. It runs at every text scale: the fold
/// cuts a row at 1.0x exactly as it does at 2.0x.
class _ListEdgeFade extends StatelessWidget {
  const _ListEdgeFade({required this.show, required this.child});

  final bool show;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!show) return child;
    final height = arenaListFadeHeight(context);
    return ShaderMask(
      // Named so a test can tell the list's own fade from the header chips'
      // masks, which live in the same tree.
      key: const ValueKey('arena_list_edge_fade'),
      blendMode: BlendMode.dstIn,
      shaderCallback: (rect) => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: const [Colors.white, Colors.white, Colors.transparent],
        stops: [0.0, (1.0 - height / rect.height).clamp(0.0, 1.0), 1.0],
      ).createShader(rect),
      child: child,
    );
  }
}
