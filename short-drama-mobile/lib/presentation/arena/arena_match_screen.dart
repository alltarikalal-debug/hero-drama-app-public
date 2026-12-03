import 'package:flutter/material.dart';

import '../../core/hero_config.dart';
import '../../core/zt.dart';
import '../../services/pack_characters.dart';
import '../../widgets/character_peek.dart';
import '../../widgets/pack_character.dart';

const _ink = Color(0xFF0B0205);
const _panel = Color(0xFF1E0A0F);
const _gold = Color(0xFFF5C451);
const _goldDeep = Color(0xFFD4902A);
const _line = Color(0xFF785428);
const _crimson = Color(0xFFC1121F);
const _text = Color(0xFFF6EEE2);
const _dim = Color(0xFFC4AC94);

/// The round screen: versus banner, the two fighters on the duel stage, both
/// power bars and the way out (go watch to earn power). Every number comes
/// from the dashboard's `arena` block; the opponent is the seeded one the
/// lobby shows, and your power starts at zero because it is earned by watching.
class ArenaMatchScreen extends StatelessWidget {
  const ArenaMatchScreen({
    super.key,
    required this.opponentName,
    required this.opponentPower,
    this.round = 1,
    this.modeTitle,
  });

  final String opponentName;
  final int opponentPower;
  final int round;

  /// The mode the lobby started (Challenge / Ladder / Groups). The header has
  /// to name the mode that actually started, not a fixed one.
  final String? modeTitle;

  PackCharacter get _me => PackCharacters.byId(PackCharacters.activeId);
  PackCharacter get _opp =>
      PackCharacters.byIdOrNull(opponentName.toLowerCase()) ??
      PackCharacters.all.firstWhere((c) => c.id != _me.id);

  @override
  Widget build(BuildContext context) {
    final ceiling = HeroConfig.arenaPowerCeiling;
    final rounds = HeroConfig.arenaRoundsPerDay;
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
            builder: (context, cs) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: cs.maxHeight),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 16),
                  child: Column(children: [
                    Row(children: [
                      const SmartBackButton(color: _text),
                      Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                  '${modeTitle ?? zt('挑战赛', 'Challenge')}'
                                  ' · '
                                  '${zt('第 $round 轮', 'Round $round of $rounds')}',
                                  style: const TextStyle(
                                      color: _text,
                                      fontFamily: 'serif',
                                      fontSize: 19,
                                      fontWeight: FontWeight.w700)),
                              Text(
                                  zt('每轮 ${HeroConfig.arenaRoundMinutes} 分钟',
                                      '${HeroConfig.arenaRoundMinutes} minutes a round'),
                                  style: const TextStyle(
                                      color: _dim, fontSize: 11.5)),
                            ]),
                      ),
                    ]),
                    const SizedBox(height: 8),
                    _versus(me, opp),
                    const SizedBox(height: 10),
                    _bars(ceiling),
                    SizedBox(
                      height: 250,
                      child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: PackCharacterView(
                                  key: ValueKey('match-me-${me.id}'),
                                  characterId: me.id,
                                  moment: PackMoment.guide,
                                  height: 240),
                            ),
                            Expanded(
                              child: PackCharacterView(
                                  key: ValueKey('match-opp-${opp.id}'),
                                  characterId: opp.id,
                                  moment: PackMoment.idle,
                                  height: 240),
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
                        onPressed: () => SmartBackButton.goHome(context),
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
                              Text(zt('去看剧蓄力', 'Watch to power up'),
                                  style: const TextStyle(
                                      color: _text,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800)),
                              Text(
                                  zt('看得越多，战力越高', 'More watching, more power'),
                                  style: const TextStyle(
                                      color: _text, fontSize: 10.5)),
                            ]),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                        zt('对手为模拟对手，非真人。', 'The opponent is simulated, not a live player.'),
                        style: const TextStyle(color: _dim, fontSize: 11)),
                  ]),
                ),
              ),
            ),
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
        height: 120,
        child: Stack(fit: StackFit.expand, children: [
          Image.asset('assets/arena/versus_banner.webp',
              key: const ValueKey('arena-versus-banner'), fit: BoxFit.cover),
          Positioned(left: 12, top: 10, child: face(me)),
          Positioned(right: 12, top: 10, child: face(opp)),
          Positioned(
              left: 10,
              bottom: 8,
              child: Text('${me.name} · ${zt('我', 'You')}',
                  style: const TextStyle(
                      color: _text,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      shadows: [Shadow(blurRadius: 6, color: Colors.black)]))),
          Positioned(
              right: 10,
              bottom: 8,
              child: Text(opp.name,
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
                child: LinearProgressIndicator(
                    value: (v / ceiling).clamp(0.0, 1.0),
                    minHeight: 9,
                    color: c,
                    backgroundColor: Colors.white12),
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
        bar(zt('我的战力', 'My power'), 0, _gold),
        const SizedBox(height: 8),
        bar(zt('对手战力', 'Opponent power'), opponentPower, _crimson),
        const SizedBox(height: 6),
        Align(
            alignment: Alignment.centerRight,
            child: Text(zt('上限 $ceiling', 'Ceiling $ceiling'),
                style: const TextStyle(color: _goldDeep, fontSize: 11))),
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
      child: Row(children: [
        Expanded(
          child: Wrap(spacing: 8, runSpacing: 6, children: [
            for (final e in HeroConfig.arenaEmotes)
              OutlinedButton(
                onPressed: () => ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(SnackBar(
                      duration: const Duration(seconds: 1),
                      content: Text(e))),
                style: OutlinedButton.styleFrom(
                    foregroundColor: _gold,
                    side: const BorderSide(color: _goldDeep),
                    visualDensity: VisualDensity.compact),
                child: Text(e),
              ),
          ]),
        ),
        Image.asset('assets/arena/icon_cheer.png',
            key: const ValueKey('arena-icon-cheer'), width: 30, height: 30),
      ]),
    );
  }
}
