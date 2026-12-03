import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/hero_config.dart';
import '../../core/zt.dart';
import '../../widgets/character_peek.dart';
import '../../services/pack_characters.dart';
import '../../widgets/hero_logo_safe_zone.dart';
import '../../widgets/weather_layer.dart';
import 'arena_match_screen.dart';
import 'arena_world.dart';
import 'arena_motion.dart';
import '../../theme/app_theme.dart';
import '../../theme/world_theme.dart';
import '../../services/arena/arena_sound.dart';
import '../../services/arena/arena_duel.dart';
import '../../services/arena/arena_social.dart';
import '../../services/arena/arena_watch_clock.dart';
import 'arena_mute_button.dart';
import '../../widgets/music_mute_button.dart';

Color _cw(Color classic, Color world) =>
    WorldTheme.accent == null ? classic : world;

// Dark Arena room from the design sheet: near-black ground, gold for rewards,
// crimson for the action.
Color get _bg => _cw(const Color(0xFF0B0205), AppTheme.backgroundDarkBlue);
Color get _bg2 => _cw(const Color(0xFF2A060B), AppTheme.surfaceDarkBlue);
Color get _panel => _cw(const Color(0xFF1E0A0F), AppTheme.backgroundDarkBlueSecondary);
const _ink = Color(0xFFF6EEE2); // primary text
const _dim = Color(0xFFC4AC94);
const _gold = Color(0xFFF5C451);
Color get _line => _cw(const Color(0xFF785428), AppTheme.accentBlueDark.withValues(alpha: 0.7));
Color get _red => _cw(const Color(0xFFC1121F), AppTheme.accentBlueDark);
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
  @override
  String? get soundCharId => PackCharacters.activeId;

  bool _musicHeld = false;

  ArenaMode? _mode;
  _Opponent? _pick;

  DateTime get _now => (widget.now ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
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
    final modes = _modes();
    if (modes.isNotEmpty) _mode = modes.first.mode;
  }

  @override
  void dispose() {
    WeatherLayer.release();
    CharacterPeek.release();
    if (_musicHeld) MusicMuteButton.releaseForScreen();
    super.dispose();
  }

  List<_Opponent> get _opponents {
    final names = HeroConfig.arenaFighterNames.values.toList();
    final rnd = math.Random(20261202);
    final out = <_Opponent>[];
    // One row per fighter name: with 6 rows and 5 names, #1 and #6 shared a
    // name, a ValueKey and the selection highlight.
    final count = names.isEmpty ? 6 : names.length;
    final key = roundKey(_now);
    final myPace = ArenaWatchClock.instance.pace7();
    for (var i = 0; i < count; i++) {
      final name = names.isEmpty
          ? zt('对手 ${i + 1}', 'Rival ${i + 1}')
          : names[i % names.length];
      // The row's power is the figure the round walks up to: derived from the
      // player's own watching pace, so it is winnable on a new account and
      // still reachable for a heavy viewer, and stable within the slot.
      final power = opponentFinalPower(
        pace: opponentPace(
            myPace7: myPace, roundKey: key, opponentId: name),
        roundMinutes: HeroConfig.arenaRoundMinutes,
        peakNow: _peakNow,
      );
      out.add(_Opponent(
        name: name,
        power: power,
        wins: rnd.nextInt(30),
        losses: rnd.nextInt(20),
      ));
    }
    final allowed =
        out.where((o) => o.power <= HeroConfig.arenaPowerCeiling).toList();
    return allowed.isEmpty ? out : allowed;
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
                Text(zt('擂台暂未开放', 'Arena closed'),
                    style:
                        const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                const Text('The arena is not open right now.',
                    textAlign: TextAlign.center),
                const SizedBox(height: 16),
                TextButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    child: Text(zt('返回', 'Back'))),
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
    final navBottom = MediaQuery.viewPaddingOf(context).bottom;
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
          child: ListView(
            // 28 left the Start round button flush against the system bar on
            // 1080x2400, its lower edge clipped (screen pass, 1.1.9g). The
            // extra room keeps the button and its hint line clear of the bar.
            padding: EdgeInsets.fromLTRB(pad + 12, 8, pad + 12, 56 + navBottom),
            children: [
              Row(children: [
                const HeroLogoSafeZone(height: 44),
                const Spacer(),
                const ArenaMuteButton(color: _ink),
                const SmartBackButton(color: _ink),
              ]),
              const SizedBox(height: 6),
              if (ZT.code == 'zh')
              Image.asset('assets/arena/arena_mark.png',
                  key: const ValueKey('arena-mark'),
                  height: 56,
                  alignment: Alignment.centerLeft,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink()),
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Flexible(
                  child: Text(zt('擂台大厅', 'Arena lobby'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontFamily: 'Cinzel',
                          fontSize: 32,
                          color: _ink,
                          fontWeight: FontWeight.w700)),
                ),
                const SizedBox(width: 8),
                Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  decoration: BoxDecoration(
                      color: _red, borderRadius: BorderRadius.circular(4)),
                  child: Text(zt('模拟对手', 'Simulated'),
                      style:
                          const TextStyle(color: Colors.white, fontSize: 10.5)),
                ),
              ]),
              const SizedBox(height: 12),
              ArenaReveal(delay: const Duration(milliseconds: 0), dy: 22, child: _playerCard()),
              const SizedBox(height: 10),
              ArenaReveal(delay: const Duration(milliseconds: 90), dy: 22, child: _roundsCard()),
              const SizedBox(height: 10),
              if (HeroConfig.arenaPeakMultiplier > 1)
                ArenaReveal(delay: const Duration(milliseconds: 160), dy: 22, child: _peakCard()),
              if (HeroConfig.arenaPeakMultiplier > 1) const SizedBox(height: 10),
              Text(zt('选择模式', 'Pick a mode'),
                  style: const TextStyle(
                      color: _ink,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6)),
              const SizedBox(height: 6),
              for (final mi in _modes().asMap().entries) ...[
                ArenaReveal(
                    delay: Duration(milliseconds: 240 + mi.key * 80),
                    dy: 26,
                    child: _modeCard(mi.value)),
                const SizedBox(height: 8),
              ],
              const SizedBox(height: 6),
              Text(zt('今日对手', 'Opponents today'),
                  style: const TextStyle(
                      color: _ink,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6)),
              const SizedBox(height: 6),
              for (final oe in _opponents.asMap().entries)
                ArenaReveal(
                    key: ValueKey('arena-opp-reveal-${oe.value.name}'),
                    delay: Duration(milliseconds: 520 + math.min(oe.key, 8) * 60),
                    dy: 20,
                    child: _opponentRow(oe.value)),
              const SizedBox(height: 16),
              ArenaReveal(delay: const Duration(milliseconds: 1000), dy: 30, child: _startButton()),
              const SizedBox(height: 10),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Image.asset('assets/arena/icon_coin.png',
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
                          zt(
                              '金币：每集 ${HeroConfig.coinArenaEpisodeCoins} 枚 · '
                                  '每分钟 ${HeroConfig.coinArenaCoinsPerMinute} 枚',
                              'Coins: ${HeroConfig.coinArenaEpisodeCoins} an episode · '
                                  '${HeroConfig.coinArenaCoinsPerMinute} a minute'),
                          style: TextStyle(color: _dim, fontSize: 11.5),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          zt(
                              '赛季积分：胜 ${HeroConfig.arenaPointsPerEpisode * 3} · '
                                  '平 ${HeroConfig.arenaPointsPerEpisode} · '
                                  '负 ${HeroConfig.arenaPointsPerStreakDay}',
                              'Season points: ${HeroConfig.arenaPointsPerEpisode * 3} a win · '
                                  '${HeroConfig.arenaPointsPerEpisode} a draw · '
                                  '${HeroConfig.arenaPointsPerStreakDay} a loss'),
                          style: TextStyle(color: _dim, fontSize: 11.5),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          zt(
                              '每日金币上限 ${HeroConfig.coinDailyCeiling}，每日重置',
                              'Daily coin cap ${HeroConfig.coinDailyCeiling}, '
                                  'resets each day'),
                          style: TextStyle(color: _dim, fontSize: 11.5),
                        ),
                      ]),
                ),
              ]),

            ],
          ),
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
            Text(zt('我 · ${c.name}', 'You · ${c.name}'),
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
    final minutes = HeroConfig.arenaRoundMinutes;
    return Container(
      key: const ValueKey('arena-rounds-card'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _line),
      ),
      child: Row(children: [
        Text('$rounds', style: const TextStyle(
            fontFamily: 'Cinzel', fontSize: 34, color: _ink, height: 1)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(zt('今日回合', 'Rounds today'),
                style: const TextStyle(
                    color: _ink, fontSize: 13, fontWeight: FontWeight.w700)),
            Text(zt('每回合 $minutes 分钟 · 天花板 ${HeroConfig.arenaPowerCeiling}',
                '$minutes min each · power ceiling ${HeroConfig.arenaPowerCeiling}'),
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
                ? zt('高峰时段 ${_hm(HeroConfig.arenaPeakHourStart)}-${_hm(HeroConfig.arenaPeakHourEnd)}'
                    ' · ×${HeroConfig.arenaPeakMultiplier}',
                    'Peak now ${_hm(HeroConfig.arenaPeakHourStart)}-${_hm(HeroConfig.arenaPeakHourEnd)}'
                        ' · ×${HeroConfig.arenaPeakMultiplier}')
                : zt('高峰时段 ${_hm(HeroConfig.arenaPeakHourStart)}-${_hm(HeroConfig.arenaPeakHourEnd)}'
                    ' · ×${HeroConfig.arenaPeakMultiplier}',
                    'Peak ${_hm(HeroConfig.arenaPeakHourStart)}-${_hm(HeroConfig.arenaPeakHourEnd)}'
                        ' · ×${HeroConfig.arenaPeakMultiplier}'),
            style: TextStyle(
                color: _ink,
                fontSize: 12,
                fontWeight: _peakNow ? FontWeight.w700 : FontWeight.w500),
          ),
        ),
      ]),
    );
  }

  List<_ModeInfo> _modes() {
    final all = <_ModeInfo>[
      _ModeInfo(
        ArenaMode.challenge,
        zt('挑战赛', 'Challenge'),
        zt('挑一个对手，一回合定胜负', 'Pick one opponent, one round decides it'),
        Icons.sports_kabaddi,
        HeroConfig.arenaChallengeEnabled,
      ),
      _ModeInfo(
        ArenaMode.ladder,
        zt('天梯', 'Ladder'),
        zt('按分数升段，赛季 ${HeroConfig.arenaSeasonWeeks} 周',
            'Climb by points, ${HeroConfig.arenaSeasonWeeks}-week season'),
        Icons.stairs,
        HeroConfig.arenaLadderEnabled,
      ),
      _ModeInfo(
        ArenaMode.groups,
        zt('小组赛', 'Groups'),
        zt('小组目标 ${HeroConfig.arenaGroupGoalEpisodes} 集',
            'Group goal ${HeroConfig.arenaGroupGoalEpisodes} episodes'),
        Icons.groups,
        HeroConfig.arenaGroupsEnabled,
      ),
    ];
    return all.where((m) => m.enabled).toList();
  }

  Widget _modeCard(_ModeInfo m) {
    final on = _mode == m.mode;
    return InkWell(
      key: ValueKey('arena-mode-${m.mode.name}'),
      onTap: () => setState(() {
        _mode = m.mode;
        _pick = null;
      }),
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: on ? _cw(const Color(0xFF341210), AppTheme.cardDarkBlue) : _panel,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
              color: on ? _gold : _line, width: on ? 1.6 : 1),
        ),
        child: Row(children: [
          Icon(m.icon, size: 20, color: on ? _gold : _dim),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(m.title,
                  style: TextStyle(
                      color: _ink,
                      fontSize: 14,
                      fontWeight: FontWeight.w700)),
              const SizedBox(height: 1),
              Text(m.sub,
                  style: TextStyle(
                      color: _dim,
                      fontSize: 11.5)),
            ]),
          ),
          if (on) const Icon(Icons.check_circle, size: 18, color: _gold),
        ]),
      ),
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
                  PackCharacters.avatarOf(cid) ??
                      'assets/characters/$cid/avatar.webp',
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
          Text(zt('战力 ${o.power}', 'power ${o.power}'),
              style: TextStyle(color: _dim, fontSize: 11.5)),
          const SizedBox(width: 8),
          Text('${o.wins}W · ${o.losses}L',
              style: TextStyle(color: _dim, fontSize: 11)),
        ]),
      ),
    );
  }

  Widget _startButton() {
    final ready = _mode != null && _pick != null;
    return SizedBox(
      height: 46,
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
        child: Text(
          ready
              ? zt('开始回合 · 对 ${_pick!.name}', 'Start round · vs ${_pick!.name}')
              : zt('选模式和对手', 'Pick a mode and an opponent'),
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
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
            opponentCharId: _charIdFor(_pick!.name))));
  }
}

enum ArenaMode { challenge, ladder, groups }

class _ModeInfo {
  const _ModeInfo(this.mode, this.title, this.sub, this.icon, this.enabled);
  final ArenaMode mode;
  final String title;
  final String sub;
  final IconData icon;
  final bool enabled;
}

class _Opponent {
  const _Opponent(
      {required this.name,
      required this.power,
      required this.wins,
      required this.losses});
  final String name;
  final int power;
  final int wins;
  final int losses;
}

