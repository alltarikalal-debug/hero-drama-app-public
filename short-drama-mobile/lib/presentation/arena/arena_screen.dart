import '../../core/hero_config.dart';
import '../../core/zt.dart';
import 'package:flutter/material.dart';
import 'hof_frame.dart';
import '../../widgets/character_peek.dart';
import 'package:provider/provider.dart';

import '../../services/arena/arena_repository.dart';
import '../../services/character_service.dart';
import '../../services/pack_characters.dart';
import '../../services/level_service.dart';
import '../../widgets/hero_logo_safe_zone.dart';
import 'arena_lobby_screen.dart';
import 'arena_social_screen.dart';

const _ink = Color(0xFF2B2118);
const _gold = Color(0xFFB8893A);
const _paper = Color(0xFFF4EBDD);

/// Arena: ink-wash parchment leaderboard. Logo alone top-left, title on its
/// own row below it. Local seeded data until the backend phase.
class ArenaScreen extends StatefulWidget {
  const ArenaScreen({super.key, this.repository});
  final ArenaRepository? repository;

  @override
  State<ArenaScreen> createState() => _ArenaScreenState();
}

class _ArenaScreenState extends State<ArenaScreen> {
  ArenaTab _tab = ArenaTab.weekly;
  String _char = CharacterService.all.first.id;
  Future<ArenaStanding>? _f;
  ArenaRepository? _repo;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    String? cid;
    try {
      cid = context.read<CharacterService>().current?.id;
    } catch (_) {}
    _repo = widget.repository ??
        ApiArenaRepository(levels: LevelService(), characterId: cid);
    _f ??= _repo!.standing(_tab, charId: _char);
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
                const Text('擂台暂未开放',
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
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFE9DCC6), _paper, Color(0xFFE6D8BF)],
          ),
        ),
        child: SafeArea(
          child: Stack(children: [
            const Positioned.fill(child: _InkWash()),
            FutureBuilder<ArenaStanding>(
              future: _f,
              builder: (context, snap) {
                final s = snap.data;
                return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const HeroLogoSafeZone(height: 44),
                    const Spacer(),
                    TextButton(
                      onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const ArenaSocialScreen())),
                      child: Text(zt(zt('好友 · 擂台 · 茶馆', 'Friends · Arena · Tea house'), 'Friends · Arena · Tea house'), style: TextStyle(color: _ink)),
                    ),
                    const SmartBackButton(color: _ink),
                  ]),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: pad + 8),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text('Arena',
                          style: TextStyle(
                              fontFamily: 'serif',
                              fontSize: 40,
                              color: _ink,
                              fontWeight: FontWeight.w700)),
                      const SizedBox(width: 8),
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                            color: const Color(0xFFB3261E),
                            borderRadius: BorderRadius.circular(4)),
                        child: Text(zt(zt('竞技', 'Compete'), 'Compete'),
                            style: TextStyle(color: Colors.white, fontSize: 11)),
                      ),
                    ]),
                  ),
                  if (HeroConfig.arenaEnabled)
                  Padding(
                    padding: EdgeInsets.fromLTRB(pad + 8, 10, pad + 8, 2),
                    child: SizedBox(
                      height: 42,
                      width: double.infinity,
                      child: FilledButton(
                        key: const ValueKey('arena-enter-lobby'),
                        onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                                builder: (_) => const ArenaLobbyScreen())),
                        style: FilledButton.styleFrom(
                          backgroundColor: _ink,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(11)),
                        ),
                        child: Text(zt(zt('进入擂台', 'Enter the arena'), 'Enter the arena'),
                            style: const TextStyle(
                                fontSize: 14, fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ),
                  _tabs(pad),
                  if (_tab == ArenaTab.character) _charChips(pad),
                  if (_tab == ArenaTab.overall)
                    Padding(
                      padding: EdgeInsets.fromLTRB(pad + 8, 6, pad + 8, 6),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: SizedBox(
                          key: const ValueKey('country-banner'),
                          height: 84,
                          child: Stack(fit: StackFit.expand, children: [
                            Image.asset('assets/art/country_war.webp',
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) =>
                                    const ColoredBox(color: Color(0xFF8A1C14))),
                            Center(
                              child: Text(zt(zt('各国排行', 'Rankings by country'), 'Rankings by country'),
                                  style: TextStyle(
                                      color: Color(0xFFFFE7A8),
                                      fontSize: 20,
                                      fontFamily: 'serif',
                                      fontWeight: FontWeight.w800,
                                      shadows: [Shadow(blurRadius: 8, color: Colors.black)])),
                            ),
                          ]),
                        ),
                      ),
                    ),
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
            _tab = tab;
            _reload();
          },
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
                border: Border(
                    bottom: BorderSide(
                        color: on ? _gold : _ink.withValues(alpha: 0.2),
                        width: on ? 2.5 : 1))),
            child: Text(label,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontFamily: 'serif',
                    fontSize: 15,
                    color: on ? _ink : _ink.withValues(alpha: 0.55),
                    fontWeight: on ? FontWeight.w700 : FontWeight.w400)),
          ),
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: pad + 8),
      child: Row(children: [
        t(ArenaTab.weekly, 'Weekly'),
        t(ArenaTab.overall, 'Overall'),
        t(ArenaTab.character, 'By Character'),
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

  Widget _body(ArenaStanding s, double pad) {
    final top = s.top;
    final podium = top.take(3).toList();
    final rest = top.skip(3).toList();
    return Stack(children: [
      ListView(
        padding: EdgeInsets.fromLTRB(pad + 4, 8, pad + 4, 150),
        children: [
          if (podium.length == 3)
            HofFrame(
              key: const ValueKey('arena-hof-frame'),
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Expanded(child: _podium(podium[1], 2, 130)),
                Expanded(child: _podium(podium[0], 1, 170)),
                Expanded(child: _podium(podium[2], 3, 115)),
              ]),
            ),
          const SizedBox(height: 10),
          for (var i = 0; i < rest.length; i++) _row(rest[i], i + 4),
        ],
      ),
      Positioned(
          left: pad + 4, right: pad + 4, bottom: 12, child: _myRank(s, pad)),
    ]);
  }

  Widget _avatar(ArenaPlayer p, double size) {
    final id = p.charId;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: _gold, width: 2),
        color: const Color(0xFFE9DCC6),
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
              errorBuilder: (_, __, ___) => Center(
                  child: Text(p.name[0],
                      style: TextStyle(fontSize: size * 0.4, color: _ink)))),
    );
  }

  Widget _podium(ArenaPlayer p, int rank, double h) => GestureDetector(
        onTap: () => _profile(p, rank),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          _avatar(p, rank == 1 ? 76 : 62),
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
                  colors: [_ink.withValues(alpha: 0.78), _ink.withValues(alpha: 0.3)]),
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
                            fontFamily: 'serif',
                            fontSize: 34,
                            color: Color(0xFFE8C77B),
                            fontWeight: FontWeight.w700)))
                : Text('$rank',
                    style: const TextStyle(
                        fontFamily: 'serif',
                        fontSize: 34,
                        color: Color(0xFFE8C77B),
                        fontWeight: FontWeight.w700)),
          ),
          const SizedBox(height: 6),
          Text(p.name,
              style: const TextStyle(
                  color: _ink, fontWeight: FontWeight.w800, fontSize: 15)),
          Text(p.title,
              style: TextStyle(color: _ink.withValues(alpha: 0.65), fontSize: 11)),
          Text('Lv. ${p.level}',
              style: TextStyle(color: _ink.withValues(alpha: 0.65), fontSize: 11)),
          Text('${p.flag} ${p.countryName}',
              style: const TextStyle(color: _ink, fontSize: 11)),
          Text('Bond ${p.bond}',
              style: const TextStyle(color: _gold, fontSize: 11)),
        ]),
      );

  Widget _row(ArenaPlayer p, int rank) => GestureDetector(
        onTap: () => _profile(p, rank),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: _ink.withValues(alpha: 0.18)))),
          child: Row(children: [
            SizedBox(
                width: 36,
                child: Text('$rank',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontFamily: 'serif', fontSize: 20, color: _ink))),
            _avatar(p, 46),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.name,
                    style: const TextStyle(
                        color: _ink, fontWeight: FontWeight.w800, fontSize: 15)),
                Text('${p.flag} ${p.countryName}',
                    style: TextStyle(color: _ink.withValues(alpha: 0.65), fontSize: 11)),
              ]),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(p.title,
                  style: TextStyle(color: _ink.withValues(alpha: 0.65), fontSize: 11)),
              Text('Lv. ${p.level}',
                  style: const TextStyle(
                      color: _ink, fontWeight: FontWeight.w700, fontSize: 13)),
              Text('Bond ${p.bond}',
                  style: const TextStyle(color: _gold, fontSize: 10.5)),
            ]),
          ]),
        ),
      );

  Widget _myRank(ArenaStanding s, double pad) => Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(
          color: _paper,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _gold, width: 1.5),
          boxShadow: [BoxShadow(color: _ink.withValues(alpha: 0.2), blurRadius: 12)],
        ),
        child: Row(children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('My Rank',
                style: TextStyle(color: _gold, fontSize: 11, fontWeight: FontWeight.w700)),
            Text('${s.myRank}',
                style: const TextStyle(fontFamily: 'serif', fontSize: 28, color: _ink)),
          ]),
          const SizedBox(width: 14),
          _avatar(s.me, 50),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.me.name,
                  style: const TextStyle(
                      color: _ink, fontWeight: FontWeight.w800, fontSize: 15)),
              Text('${s.me.flag} ${s.me.countryName}',
                  style: TextStyle(color: _ink.withValues(alpha: 0.65), fontSize: 11)),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(s.me.title,
                style: TextStyle(color: _ink.withValues(alpha: 0.65), fontSize: 11)),
            Text('Lv. ${s.me.level}',
                style: const TextStyle(
                    color: _ink, fontWeight: FontWeight.w700, fontSize: 13)),
            Text('Bond ${s.me.bond}',
                style: const TextStyle(color: _gold, fontSize: 10.5)),
          ]),
        ]),
      );

  void _profile(ArenaPlayer p, int rank) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        decoration: const BoxDecoration(
            color: _paper,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          _avatar(p, 92),
          const SizedBox(height: 10),
          Text(p.name,
              style: const TextStyle(
                  fontFamily: 'serif', fontSize: 24, color: _ink, fontWeight: FontWeight.w700)),
          Text(p.title, style: TextStyle(color: _ink.withValues(alpha: 0.65))),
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
                fontFamily: 'serif', fontSize: 24, color: _ink, fontWeight: FontWeight.w700)),
        Text(l, style: TextStyle(color: _ink.withValues(alpha: 0.6), fontSize: 11)),
      ]);
}

/// Painted ink-wash mountains and mist drawn with gradients and shapes only.
class _InkWash extends StatelessWidget {
  const _InkWash();
  @override
  Widget build(BuildContext context) => IgnorePointer(child: CustomPaint(painter: _InkPainter()));
}

class _InkPainter extends CustomPainter {
  const _InkPainter();
  @override
  void paint(Canvas c, Size s) {
    Path mount(double base, double h, double seed) {
      final p = Path()..moveTo(0, base);
      for (var i = 0; i <= 8; i++) {
        final x = s.width * i / 8;
        final y = base - h * (0.4 + 0.6 * ((i * seed) % 1.0));
        p.lineTo(x, y);
      }
      p.lineTo(s.width, base);
      p.close();
      return p;
    }

    c.drawPath(mount(s.height * 0.12, 70, 0.37),
        Paint()..color = const Color(0xFF2B2118).withValues(alpha: 0.10));
    c.drawPath(mount(s.height * 0.10, 50, 0.61),
        Paint()..color = const Color(0xFF2B2118).withValues(alpha: 0.07));
    c.drawPath(mount(s.height, 90, 0.43),
        Paint()..color = const Color(0xFF2B2118).withValues(alpha: 0.09));
    final blossom = Paint()..color = const Color(0xFFB3261E).withValues(alpha: 0.5);
    for (var i = 0; i < 9; i++) {
      c.drawCircle(Offset(s.width * (0.62 + 0.04 * (i % 5)), 20.0 + 14 * (i ~/ 3)), 3.5, blossom);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
