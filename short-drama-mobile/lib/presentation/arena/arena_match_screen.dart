import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/hero_config.dart';
import '../../core/zt.dart';
import '../../services/arena/arena_social.dart';
import '../../services/arena/arena_watch.dart';
import '../../services/drama/drama_service.dart';
import '../../services/level_service.dart';
import '../../services/pack_characters.dart';
import '../../widgets/character_peek.dart';
import '../../widgets/weather_layer.dart';
import '../../services/arena/arena_modes.dart';
import '../../services/arena/arena_sound.dart';
import '../drama/drama_navigation.dart';
import 'arena_duel_stage.dart';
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
/// power earned by watching (episodes watched and the visit streak, see
/// [challengePower]) plus whatever the cheers added in this round; the
/// opponent is the seeded one the lobby showed.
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

  /// Power earned by watching. Starts at 0 and fills in from the level counters.
  int _watchPower = 0;

  /// What the cheers added this round, and how many were used.
  int _cheerPower = 0;
  int _cheers = 0;

  /// The emote last sent, shown over the opponent for a moment.
  String? _emote;
  Timer? _emoteTimer;

  /// Height the duel stage gets on this screen: the room the fixed rows
  /// leave. Set in build from the viewport, so a tall phone is not left with a
  /// dead band and a short one keeps a usable stage.
  double _stageH = 270;

  /// Episodes the viewer has finished, for the group goal.
  int _episodes = 0;

  /// Ladder season points, read from the offline store.
  int _seasonPoints = 0;

  /// Which mode this round belongs to: 'challenge', 'ladder' or 'groups'.
  late final String _modeId = widget.modeId;

  /// Drives the duel stage effects (cheers, end of round).
  final ArenaDuelController _duel = ArenaDuelController();

  late Duration _left;
  Timer? _tick;
  bool _over = false;
  bool _settled = false;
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

  int get _myPower {
    final ceiling = HeroConfig.arenaPowerCeiling;
    return (_watchPower + _cheerPower).clamp(0, ceiling);
  }

  @override
  void initState() {
    super.initState();
    WeatherLayer.hold();
    CharacterPeek.hold();
    _left = Duration(minutes: HeroConfig.arenaRoundMinutes);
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

  Future<void> _loadPower() async {
    try {
      final level = LevelService();
      final c = await level.counters();
      final streak = await level.streak();
      if (!mounted) return;
      setState(() => _episodes = c.episodes);
      setState(() => _watchPower = challengePower(
          minutes: 0,
          episodes: c.episodes,
          streak: streak,
          cap: HeroConfig.arenaPowerCeiling));
    } catch (_) {
      // No counters on this device yet: the bar stays at what the cheers add.
    }
  }

  Future<void> _loadSeason() async {
    try {
      final store = await ArenaSocialStore.open();
      if (!mounted) return;
      setState(() => _seasonPoints = store.seasonPoints);
    } catch (_) {}
  }

  @override
  void dispose() {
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
    final theirs = widget.opponentPower;
    final won = mine > theirs;
    final draw = mine == theirs;
    setState(() {
      _over = true;
      // Points ride the dashboard's own values: a win is worth three
      // episodes, a draw one, a loss a streak day.
      _points = won
          ? HeroConfig.arenaPointsPerEpisode * 3
          : (draw
              ? HeroConfig.arenaPointsPerEpisode
              : HeroConfig.arenaPointsPerStreakDay);
    });
    // A round that ends while the player is open stays silent.
    _duel.finish(won: won, draw: draw, sound: !_opening);
    _tick?.cancel();
  }

  Future<void> _settle() async {
    if (_settled) return;
    ArenaSound.instance.confirm();
    setState(() => _settled = true);
    try {
      final store = await ArenaSocialStore.open();
      final now = DateTime.now();
      final key = roundKey(now);
      if (!store.roundPaid(key)) {
        await store.addSeason(_points);
        await store.markRoundPaid(key);
      }
    } catch (_) {
      // Settling is local bookkeeping; a failure must not trap the viewer.
    }
    if (mounted) _leaveToWatch();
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
    // The episode player owns the audio while it is open. This is a layer over
    // the screen ref count, so the hub and lobby refs cannot keep the bed
    // playing under the video.
    ArenaSound.instance.playerSilenceEnter();
    _silenced = true;
    try {
      final opened = await (widget.watchOpener ?? _openNextEpisode)(context);
      if (!mounted) return;
      if (opened) await _loadPower();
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
      final history = await DramaService.instance.fetchWatchHistory(limit: 5);
      final pick = arenaWatchPick(history);
      if (pick != null) {
        final episodes =
            await DramaService.instance.fetchEpisodes(pick.series.id);
        if (!mounted) return false;
        if (episodes.isNotEmpty) {
          await DramaNav.openPlayer(ctx,
              series: pick.series,
              episodes: episodes,
              startIndex: pick.startIndex.clamp(0, episodes.length - 1));
          return true;
        }
      }
      final list = await DramaService.instance.fetchForYou(limit: 1);
      if (!mounted) return false;
      if (list.isEmpty) {
        _popToShell(nav);
        return false;
      }
      final detail =
          await DramaService.instance.fetchSeriesDetail(list.first.id);
      if (!mounted) return false;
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

  /// What one cheer is worth: a twentieth of the ceiling, so a cheer is a
  /// visible slice of the bar rather than 3 points out of 205.
  int get _cheerGain => (HeroConfig.arenaPowerCeiling ~/ 20).clamp(3, 999);

  void _cheer(String e) {
    if (_over || _cheers >= 3) return;
    final gain = _cheerGain;
    setState(() {
      _cheers++;
      _cheerPower += gain;
      _emote = e;
    });
    _duel.cheer(gain: gain);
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
        Image.asset('assets/arena/duel_stage.webp',
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const SizedBox.shrink()),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                _ink.withValues(alpha: 0.55),
                _ink.withValues(alpha: 0.05),
                _ink.withValues(alpha: 0.75),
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
              final cardH = _modeId == 'challenge' ? 0.0 : 68.0;
              _stageH = (cs.maxHeight - 430 - cardH).clamp(250.0, 400.0);
              return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: cs.maxHeight),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 16),
                  child: Column(children: [
                    Row(children: [
                      const SmartBackButton(color: _text),
                      const ArenaMuteButton(),
                      Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                  '${widget.modeTitle ?? zt('挑战赛', 'Challenge')}'
                                  ' · '
                                  '${zt('第 ${widget.round} 轮', 'Round ${widget.round} of ${HeroConfig.arenaRoundsPerDay}')}',
                                  style: const TextStyle(
                                      color: _text,
                                      fontFamily: 'serif',
                                      fontSize: 19,
                                      fontWeight: FontWeight.w700)),
                              Text(
                                  _over
                                      ? zt('回合结束', 'Round over')
                                      : zt('剩余 $_clock · 每轮 ${HeroConfig.arenaRoundMinutes} 分钟',
                                          '$_clock left · ${HeroConfig.arenaRoundMinutes} minutes a round'),
                                  key: const ValueKey('arena-round-clock'),
                                  style: const TextStyle(
                                      color: _dim, fontSize: 11.5)),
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
                            me: me,
                            opp: opp,
                            myPower: _myPower,
                            opponentPower: widget.opponentPower,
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
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      height: 58,
                      child: FilledButton(
                        key: const ValueKey('arena-match-watch'),
                        onPressed: _over ? _settle : _watchNextEpisode,
                        style: FilledButton.styleFrom(
                          backgroundColor: _crimson,
                          padding: EdgeInsets.zero,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(26),
                              side: const BorderSide(color: _gold)),
                        ),
                        child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                  _over
                                      ? (_settled
                                          ? zt('已结算', 'Settled')
                                          : zt('结算本回合', 'Settle this round'))
                                      : zt('去看剧蓄力', 'Watch to power up'),
                                  style: const TextStyle(
                                      color: _text,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800)),
                              Text(
                                  _over
                                      ? zt('+$_points 赛季积分', '+$_points season points')
                                      : zt('看得越多，战力越高',
                                          'More watching, more power'),
                                  style: const TextStyle(
                                      color: _text, fontSize: 10.5)),
                            ]),
                      ),
                    ),
                    if (_over) ...[
                      const SizedBox(height: 8),
                      _resultCard(),
                    ],
                    const SizedBox(height: 6),
                    Text(
                        zt('对手为模拟对手，非真人。', 'The opponent is simulated, not a live player.'),
                        style: const TextStyle(color: _dim, fontSize: 11)),
                  ]),
                ),
              ),
            );
            },
          ),
        ),
      ]),
    );
  }

  Widget _resultCard() {
    final mine = _myPower;
    final theirs = widget.opponentPower;
    final won = mine > theirs;
    final draw = mine == theirs;
    final title = draw
        ? zt('平局', 'Draw')
        : (won ? zt('你赢了', 'You won') : zt('你输了', 'You lost'));
    return Container(
      key: const ValueKey('arena-result'),
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _panel.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: won ? _gold : _line),
      ),
      child: Row(children: [
        Icon(won ? Icons.emoji_events_rounded : Icons.shield_outlined,
            color: won ? _gold : _dim),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title,
                style: const TextStyle(
                    color: _text,
                    fontSize: 15,
                    fontWeight: FontWeight.w800)),
            Text(zt('$mine 对 $theirs', '$mine to $theirs'),
                style: const TextStyle(color: _dim, fontSize: 11.5)),
          ]),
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
        height: 120,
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
                  maxLines: 1,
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
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                      color: _text,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      shadows: [Shadow(blurRadius: 6, color: Colors.black)]))),
          // Drawn, not the stamped art: the art carries the Chinese 播 and the
          // seal is the last thing in the Arena still reading Chinese.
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
                  child: Text(zt('播', 'LIVE'),
                      style: const TextStyle(
                          color: _text,
                          fontFamily: 'serif',
                          fontSize: 15,
                          letterSpacing: 1,
                          fontWeight: FontWeight.w900)))),
        ]),
      ),
    );
  }

  Widget _bars(int ceiling) {
    Widget bar(String label, int v, Color c) => Column(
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
              ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: TweenAnimationBuilder<double>(
                    // A cheer has to be seen: the bar slides to its new value
                    // instead of snapping there.
                    tween: Tween<double>(
                        begin: 0, end: (v / (ceiling <= 0 ? 1 : ceiling)).clamp(0.0, 1.0)),
                    duration: const Duration(milliseconds: 450),
                    curve: Curves.easeOutCubic,
                    builder: (context, value, _) => LinearProgressIndicator(
                        value: value,
                        minHeight: 9,
                        color: c,
                        backgroundColor: Colors.white12)),
              ),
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
        bar(zt('我的战力', 'My power'), _myPower, _gold),
        const SizedBox(height: 8),
        bar(zt('对手战力', 'Opponent power'), widget.opponentPower, _crimson),
        const SizedBox(height: 6),
        Align(
            alignment: Alignment.centerRight,
            child: Text(
                zt('上限 $ceiling · 助威 $_cheers/3', 'Ceiling $ceiling · cheers $_cheers/3'),
                style: const TextStyle(color: _goldDeep, fontSize: 11))),
        const SizedBox(height: 4),
        // A new account starts at 0 against a 199 opponent, which looks broken
        // without saying what moves the number.
        Text(
            zt('观看剧集积攒战力，助威和看完一集都会让它上涨',
                'Watch to power up, cheer and finish episodes to raise it'),
            style: const TextStyle(color: _dim, fontSize: 11, height: 1.3)),
      ]),
    );
  }

  /// Ladder: the season the round counts toward. Points are added on settle
  /// (see [_settle]), so this card is the standing the player can see.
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
                Text(zt('赛季 $tier · $_seasonPoints 分', 'Season $tier · $_seasonPoints pts'),
                    key: const ValueKey('arena-ladder-points'),
                    style: const TextStyle(
                        color: _text,
                        fontSize: 13,
                        fontWeight: FontWeight.w700)),
                Text(zt('赛季还剩 $days 天', 'Season ends in $days days'),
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
              opacity: _cheers >= 3 || _over ? 0.4 : 1,
              child: Wrap(spacing: 8, runSpacing: 6, children: [
                for (final e in HeroConfig.arenaEmotes)
                  OutlinedButton(
                    key: ValueKey('arena-cheer-$e'),
                    // A cheer is power: +3 for my fighter, three a round, and
                    // the opponent sees the emote land.
                    onPressed: _over || _cheers >= 3 ? null : () => _cheer(e),
                    style: OutlinedButton.styleFrom(
                        foregroundColor: _gold,
                        disabledForegroundColor: _dim,
                        side: BorderSide(
                            color: _cheers >= 3 || _over ? _line : _goldDeep),
                        visualDensity: VisualDensity.compact),
                    child: Text(e),
                  ),
              ]),
            ),
          ),
          Image.asset('assets/arena/icon_cheer.png',
              key: const ValueKey('arena-icon-cheer'), width: 30, height: 30),
        ]),
        if (_cheers >= 3 || _over)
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
