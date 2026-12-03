import '../../core/hero_config.dart';
import '../drama/drama_navigation.dart';
import '../../core/zt.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'arena_motion.dart';
import 'hof_frame.dart';
import '../../widgets/character_peek.dart';
import 'package:provider/provider.dart';

import '../../services/arena/arena_repository.dart';
import '../../services/character_service.dart';
import '../../services/pack_characters.dart';
import '../../services/level_service.dart';
import '../../widgets/weather_layer.dart';
import '../../widgets/hero_logo_safe_zone.dart';
import 'arena_lobby_screen.dart';
import 'arena_social_screen.dart';
import '../../theme/app_theme.dart';
import '../../theme/world_theme.dart';
import '../../services/arena/arena_sound.dart';
import 'arena_mute_button.dart';
import '../../widgets/music_mute_button.dart';

const _dim = Color(0xFFC4AC94);
Color get _acc => AppTheme.accentBlue;

Color _cw(Color classic, Color world) =>
    WorldTheme.accent == null ? classic : world;

// Dark Arena room (design sheet palette): text is cream, rewards gold.
const _ink = Color(0xFFF6EEE2);
const _gold = Color(0xFFF5C451);
Color get _paper => _cw(const Color(0xFF0B0205), AppTheme.backgroundDarkBlue);
Color get _panel => _cw(const Color(0xFF1E0A0F), AppTheme.backgroundDarkBlueSecondary);
Color get _line => _cw(const Color(0xFF785428), AppTheme.accentBlueDark.withValues(alpha: 0.7));

/// Arena: ink-wash parchment leaderboard. Logo alone top-left, title on its
/// own row below it. Local seeded data until the backend phase.
class ArenaScreen extends StatefulWidget {
  const ArenaScreen({super.key, this.repository});
  final ArenaRepository? repository;

  @override
  State<ArenaScreen> createState() => _ArenaScreenState();
}

class _ArenaScreenState extends State<ArenaScreen>
    with ArenaSoundState<ArenaScreen> {
  @override
  String? get soundCharId => PackCharacters.activeId;

  bool _musicHeld = false;

  ArenaTab _tab = ArenaTab.weekly;
  String _char = CharacterService.all.first.id;
  String? _myCharId;
  Future<ArenaStanding>? _f;
  ArenaRepository? _repo;

  // The sticky My Rank card reserves space at the end of the list keyed to
  // its MEASURED height, not a guess: on a short viewport a hardcoded 200 was
  // not always enough and the card covered the podium rows (tester D6).
  final GlobalKey _rankCardKey = GlobalKey();
  double _rankCardHeight = 200;

  void _measureRankCard() {
    final ctx = _rankCardKey.currentContext;
    if (ctx == null) return;
    final h = ctx.size?.height;
    if (h != null && h > 0 && (h - _rankCardHeight).abs() > 0.5) {
      setState(() => _rankCardHeight = h);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    String? cid;
    try {
      cid = context.read<CharacterService>().current?.id;
    } catch (_) {}
    _myCharId = cid;
    _repo = widget.repository ??
        ApiArenaRepository(levels: LevelService(), characterId: cid);
    _f ??= _repo!.standing(_tab, charId: _char);
  }

  @override
  void initState() {
    super.initState();
    // The room wants a clean surface: weather over the rank rows and the
    // buttons made them hard to read.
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
  }

  @override
  void dispose() {
    WeatherLayer.release();
    CharacterPeek.release();
    if (_musicHeld) MusicMuteButton.releaseForScreen();
    super.dispose();
  }

  /// The viewer's own row can arrive without a character (an older cached
  /// standing). In Worlds mode the app knows which companion the viewer has,
  /// so the row shows her portrait and title instead of a bare letter and
  /// "Viewer" while the other tabs show the portrait.
  ArenaPlayer _withMyChar(ArenaPlayer p) {
    if (!p.isMe || p.charId != null || _myCharId == null) return p;
    return ArenaPlayer(
        id: p.id,
        name: p.name,
        charId: _myCharId,
        level: p.level,
        bond: p.bond,
        country: p.country,
        weeklyPoints: p.weeklyPoints,
        isMe: true);
  }

  void _reload() => setState(() => _f = _repo!.standing(_tab, charId: _char));

  @override
  Widget build(BuildContext context) {
    // One read point for the whole feature: `arena.enabled` (dashboard, default
    // on). Off means no Arena screen at all, whatever route brought the viewer
    // here.
    if (!HeroConfig.arenaEnabled) {
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(zt('擂台暂未开放', 'The arena is not open yet'),
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                const Text('The arena is not open right now.',
                    textAlign: TextAlign.center),
                const SizedBox(height: 16),
                TextButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    child: const Text('返回 / Back')),
              ]),
            ),
          ),
        ),
      );
    }
    final pad = logoSafePadding(context);
    return Scaffold(
      backgroundColor: _paper,
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_cw(const Color(0xFF0B0205), AppTheme.backgroundDarkBlue), _cw(const Color(0xFF2A060B), AppTheme.surfaceDarkBlue)],
          ),
        ),
        child: SafeArea(
          child: Stack(children: [
            Positioned.fill(
                child: Opacity(
                    opacity: 0.28,
                    child: Image.asset('assets/arena/duel_stage.webp',
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const SizedBox.shrink()))),
            FutureBuilder<ArenaStanding>(
              future: _f,
              builder: (context, snap) {
                final s = snap.data;
                return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const HeroLogoSafeZone(height: 44),
                    // The title used to share the free width with a Spacer, so
                    // it was cut to "Friends · Ar..." at 360 px. It takes the
                    // whole band now, and the label is short enough to fit.
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () => DramaNav.pushOnce(context,
                              key: 'arena-social',
                              builder: (_) => const ArenaSocialScreen()),
                          child: Text(
                              zt('好友 · 擂台', 'Friends · Arena'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: _ink, fontSize: 12.5)),
                        ),
                      ),
                    ),
                    const ArenaMuteButton(color: _ink),
                    const SmartBackButton(color: _ink),
                  ]),
                  _tabs(pad),
                  if (_tab == ArenaTab.character) _charChips(pad),
                  Expanded(
                    child: s == null
                        ? const Center(child: CircularProgressIndicator(color: _gold))
                        : _body(s, pad),
                  ),
                ]);
              },
            ),
          ]),
        ),
      ),
    );
  }

  Widget _tabs(double pad) {
    Widget t(ArenaTab tab, String label) {
      final on = _tab == tab;
      return Expanded(
        child: GestureDetector(
          onTap: () {
            ArenaSound.instance.tab();
            _tab = tab;
            _reload();
          },
          child: Container(
            // Equal fixed height, label on one line: the underline sits at
            // the row bottom for all three tabs, even at 360 dp.
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                border: Border(
                    bottom: BorderSide(
                        color: on ? _acc : _line,
                        width: on ? 2.5 : 1))),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label,
                  maxLines: 1,
                  softWrap: false,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontFamily: 'Cinzel',
                      fontSize: 15,
                      color: on ? _ink : const Color(0xFF8C7660),
                      fontWeight: on ? FontWeight.w700 : FontWeight.w400)),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: pad + 8),
      child: Row(children: [
        t(ArenaTab.weekly, 'Weekly'),
        t(ArenaTab.overall, 'Overall'),
        // Short enough to paint at the base size: the FittedBox used to
        // scale this one label down, so the three tabs disagreed in size.
        t(ArenaTab.character, 'Character'),
      ]),
    );
  }

  Widget _charChips(double pad) => SizedBox(
        height: 46,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: pad + 8, vertical: 6),
          children: [
            for (final c in CharacterService.all)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(c.name),
                  selected: _char == c.id,
                  selectedColor: c.accent.withValues(alpha: 0.85),
                  labelStyle: TextStyle(
                      color: _char == c.id ? Colors.white : _ink, fontSize: 12),
                  onSelected: (_) {
                    _char = c.id;
                    _reload();
                  },
                ),
              ),
          ],
        ),
      );

  String _m1(ArenaPlayer p) =>
      _tab == ArenaTab.weekly ? '${p.weeklyPoints} pts' : 'Lv. ${p.level}';
  String _m2(ArenaPlayer p) =>
      _tab == ArenaTab.weekly ? 'Lv. ${p.level}' : 'Bond ${p.bond}';

  Widget _header(double pad) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 4),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text('Arena',
                          style: TextStyle(
                              fontFamily: 'Cinzel',
                              fontSize: 34,
                              color: _ink,
                              fontWeight: FontWeight.w700)),
                      const SizedBox(width: 8),
                      Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                            color: _cw(const Color(0xFFC1121F), AppTheme.accentBlueDark),
                            borderRadius: BorderRadius.circular(4)),
                        child: Text(zt('竞技', 'Compete'),
                            style: TextStyle(color: Colors.white, fontSize: 11)),
                      ),
                    ]),
                  ),
                  if (HeroConfig.arenaEnabled)
                  Padding(
                    padding: EdgeInsets.fromLTRB(4, 10, 4, 2),
                    child: SizedBox(
                      height: 38,
                      width: double.infinity,
                      child: FilledButton(
                        key: const ValueKey('arena-enter-lobby'),
                        onPressed: () {
                          ArenaSound.instance.confirm();
                          DramaNav.pushOnce(context,
                              key: 'arena-lobby',
                              builder: (_) => const ArenaLobbyScreen());
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: _cw(const Color(0xFFC1121F), AppTheme.accentBlueDark),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(11),
                              side: const BorderSide(color: _gold)),
                        ),
                        child: Text(zt('进入擂台', 'Enter the arena'),
                            style: const TextStyle(
                                fontSize: 14, fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ),
                  if (_tab == ArenaTab.overall)
                    Padding(
                      padding: EdgeInsets.fromLTRB(4, 6, 4, 6),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: SizedBox(
                          key: const ValueKey('country-banner'),
                          height: 84,
                          child: Stack(fit: StackFit.expand, children: [
                            Image.asset('assets/art/country_war.webp',
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) =>
                                    ColoredBox(color: _cw(const Color(0xFF8A1C14), AppTheme.accentBlueDark))),
                            // Dark scrim: the gold text sat on the gold/tan
                            // banner with too little contrast.
                            DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.centerLeft,
                                  end: Alignment.centerRight,
                                  colors: [
                                    Colors.black.withValues(alpha: 0.62),
                                    Colors.black.withValues(alpha: 0.38),
                                    Colors.black.withValues(alpha: 0.62),
                                  ],
                                ),
                              ),
                            ),
                            Center(
                              child: Text(zt('各国排行', 'Rankings by country'),
                                  style: TextStyle(
                                      color: Color(0xFFFFE7A8),
                                      fontSize: 20,
                                      fontFamily: 'Cinzel',
                                      fontWeight: FontWeight.w800,
                                      shadows: [Shadow(blurRadius: 8, color: Colors.black)])),
                            ),
                          ]),
                        ),
                      ),
                    ),

    ]);
  }

  Widget _body(ArenaStanding s, double pad) {
    final top = s.top;
    final podium = top.take(3).toList();
    final rest = top.skip(3).toList();
    final sk = '${_tab.name}-$_char';
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureRankCard());
    final caption = _tab == ArenaTab.weekly
        ? 'Ranked by points earned this week'
        : 'Ranked by level, then bond';
    return Stack(children: [
      ListView(
        key: ValueKey('arena-list-$sk'),
        // The sticky My Rank card sits over the end of the list: the last rows
        // came out from under it with no fade (pixel pass, 1.1.9g). Bottom
        // padding tracks the measured card height plus its bottom offset (12)
        // and clearance, so even a short viewport scrolls the podium and the
        // last rows fully clear of the card (tester D6).
        padding: EdgeInsets.fromLTRB(pad + 4, 0, pad + 4, _rankCardHeight + 44),
        children: [
          _header(pad),
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 6, 6, 8),
            child: Text(caption,
                key: const ValueKey('arena-rank-caption'),
                style: const TextStyle(color: _dim, fontSize: 11.5)),
          ),
          if (podium.length == 3)
            HofFrame(
              key: const ValueKey('arena-hof-frame'),
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Expanded(
                    child: ArenaReveal(
                        key: ValueKey('$sk-pod2'),
                        delay: const Duration(milliseconds: 160),
                        dy: 70,
                        child: _podium(podium[1], 2, 130))),
                Expanded(
                    child: ArenaReveal(
                        key: ValueKey('$sk-pod1'),
                        delay: const Duration(milliseconds: 340),
                        dy: 90,
                        scaleFrom: 0.86,
                        child: _podium(podium[0], 1, 170))),
                Expanded(
                    child: ArenaReveal(
                        key: ValueKey('$sk-pod3'),
                        delay: Duration.zero,
                        dy: 60,
                        child: _podium(podium[2], 3, 115))),
              ]),
            ),
          const SizedBox(height: 10),
          for (var i = 0; i < rest.length; i++)
            ArenaReveal(
              key: ValueKey('$sk-row-${rest[i].id}'),
              delay: Duration(milliseconds: 560 + math.min(i, 10) * 45),
              dy: 18,
              child: _row(rest[i], i + 4),
            ),
        ],
      ),
      Positioned(
          left: pad + 4,
          right: pad + 4,
          bottom: 12,
          child: ArenaReveal(
              key: ValueKey('$sk-me'),
              delay: const Duration(milliseconds: 420),
              dy: 46,
              child: Container(key: _rankCardKey, child: _myRank(s, pad)))),
    ]);
  }

  Widget _avatar(ArenaPlayer p, double size) {
    final id = p.charId ?? (p.isMe ? PackCharacters.activeId : null);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: _gold, width: 2),
        color: _panel,
      ),
      clipBehavior: Clip.antiAlias,
      child: id == null
          ? Center(
              child: Text(p.name.isEmpty ? '?' : p.name[0],
                  style: TextStyle(fontSize: size * 0.4, color: _ink)))
          : Image.asset(
              PackCharacters.avatarOf(id) ??
                  'assets/characters/$id/avatar.webp',
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
              errorBuilder: (_, __, ___) => Center(
                  child: Text(p.name.isEmpty ? '?' : p.name[0],
                      style: TextStyle(fontSize: size * 0.4, color: _ink)))),
    );
  }

  Widget _podium(ArenaPlayer p, int rank, double h) => GestureDetector(
        onTap: () => _profile(p, rank),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          rank == 1 ? ArenaGoldPulse(gold: _gold, accent: _acc, child: _avatar(p, 76)) : _avatar(p, 62),
          const SizedBox(height: 6),
          Container(
            height: h * 0.55,
            width: double.infinity,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(40)),
              gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color.lerp(_cw(const Color(0xFF341210), AppTheme.cardDarkBlue), _acc, 0.22)!,
                    _panel
                  ]),
            ),
            alignment: Alignment.topCenter,
            padding: const EdgeInsets.only(top: 8),
            child: rank >= 1 && rank <= 3
                ? Image.asset(
                    'assets/arena/medal_${const ['gold', 'silver', 'bronze'][rank - 1]}.png',
                    key: ValueKey('podium-medal-$rank'),
                    width: 44,
                    height: 44,
                    errorBuilder: (_, __, ___) => Text('$rank',
                        style: const TextStyle(
                            fontFamily: 'Cinzel',
                            fontSize: 34,
                            color: Color(0xFFE8C77B),
                            fontWeight: FontWeight.w700)))
                : Text('$rank',
                    style: const TextStyle(
                        fontFamily: 'Cinzel',
                        fontSize: 34,
                        color: Color(0xFFE8C77B),
                        fontWeight: FontWeight.w700)),
          ),
          const SizedBox(height: 6),
          Text(p.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  color: _ink, fontWeight: FontWeight.w800, fontSize: 15)),
          Text(p.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: _dim, fontSize: 11)),
          Text(_m1(p),
              style: const TextStyle(
                  color: _gold, fontSize: 12.5, fontWeight: FontWeight.w800)),
          Text(_m2(p), style: const TextStyle(color: _dim, fontSize: 11)),
          Text('${p.flag} ${p.countryName}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: _ink, fontSize: 11)),
        ]),
      );

  Widget _row(ArenaPlayer p, int rank) => GestureDetector(
        onTap: () => _profile(p, rank),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: _line))),
          child: Row(children: [
            SizedBox(
                width: 36,
                child: Text('$rank',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontFamily: 'Cinzel', fontSize: 20, color: _ink))),
            _avatar(p, 46),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.name,
                    style: const TextStyle(
                        color: _ink, fontWeight: FontWeight.w800, fontSize: 15)),
                Text('${p.flag} ${p.countryName}',
                    style: const TextStyle(color: _dim, fontSize: 11)),
              ]),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(p.title,
                  style: const TextStyle(color: _dim, fontSize: 11)),
              Text(_m1(p),
                  style: const TextStyle(
                      color: _ink, fontWeight: FontWeight.w700, fontSize: 13)),
              Text(_m2(p),
                  style: const TextStyle(color: _gold, fontSize: 10.5)),
            ]),
          ]),
        ),
      );

  Widget _myRank(ArenaStanding s, double pad) {
    final me = _withMyChar(s.me);
    return Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(
          color: _panel,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _gold, width: 1.5),
          boxShadow: [
            BoxShadow(color: _acc.withValues(alpha: 0.45), blurRadius: 14)
          ],
        ),
        child: Row(children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('My Rank',
                style: TextStyle(color: _gold, fontSize: 11, fontWeight: FontWeight.w700)),
            // Counts up the board from the bottom to the player's place.
            TweenAnimationBuilder<double>(
              key: ValueKey('myrank-${_tab.name}-$_char'),
              tween: Tween<double>(
                  begin: s.total.toDouble(), end: s.myRank.toDouble()),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              builder: (_, v, __) => Text('${v.round()}',
                  style: const TextStyle(
                      fontFamily: 'Cinzel', fontSize: 28, color: _ink)),
            ),
          ]),
          const SizedBox(width: 14),
          _avatar(me, 50),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(me.name,
                  style: const TextStyle(
                      color: _ink, fontWeight: FontWeight.w800, fontSize: 15)),
              Text('${me.flag} ${me.countryName}',
                  style: const TextStyle(color: _dim, fontSize: 11)),
            ]),
          ),
          // Loose fit + ellipsis: a long title/points string overflowed the
          // card by 26px on the right at 360dp (rank probe, D6).
          Flexible(
            fit: FlexFit.loose,
            child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(me.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: _dim, fontSize: 11)),
              Text(_m1(me),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: _ink, fontWeight: FontWeight.w700, fontSize: 13)),
              Text(_m2(me),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: _gold, fontSize: 10.5)),
            ]),
          ),
        ]),
    );
  }

  void _profile(ArenaPlayer p, int rank) {
    ArenaSound.instance.select();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        decoration: BoxDecoration(
            color: _panel,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Align(
            alignment: Alignment.centerRight,
            child: IconButton(
              key: const Key('arena_sheet_close'),
              tooltip: 'Close',
              icon: const Icon(Icons.close_rounded, color: _ink),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
          _avatar(p, 92),
          const SizedBox(height: 10),
          Text(p.name,
              style: const TextStyle(
                  fontFamily: 'Cinzel', fontSize: 24, color: _ink, fontWeight: FontWeight.w700)),
          Text(p.title, style: TextStyle(color: const Color(0xFFC4AC94))),
          const SizedBox(height: 10),
          Text('${p.flag} ${p.countryName}', style: const TextStyle(color: _ink)),
          const SizedBox(height: 12),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            _stat('Rank', '$rank'),
            _stat('Level', '${p.level}'),
            _stat('Bond', '${p.bond}'),
          ]),
        ]),
      ),
    );
  }

  Widget _stat(String l, String v) => Column(children: [
        Text(v,
            style: const TextStyle(
                fontFamily: 'Cinzel', fontSize: 24, color: _ink, fontWeight: FontWeight.w700)),
        Text(l, style: TextStyle(color: const Color(0xFFC4AC94), fontSize: 11)),
      ]);
}
