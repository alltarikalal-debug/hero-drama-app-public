import 'package:flutter/material.dart';

import '../../services/arena/arena_social.dart';
import '../../services/character_expression.dart';
import '../../services/character_service.dart';
import '../../services/level_service.dart';

const _ink = Color(0xFF2B2118);
const _gold = Color(0xFFB8893A);
const _paper = Color(0xFFF4EBDD);
const _red = Color(0xFFB3261E);

Color _accent(String charId) {
  for (final c in CharacterService.all) {
    if (c.id == charId) return c.accent;
  }
  return _gold;
}

const _cn = {'huoling': '火铃', 'shenyue': '沈月', 'fengyu': '风羽', 'xuelian': '雪寒', 'jinlei': '金蕾'};
String _charName(String charId) => _cn[charId] ?? '';

Widget _avatar(SocialPlayer p, {double size = 44}) => Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: _accent(p.charId).withValues(alpha: 0.85),
          border: Border.all(color: _gold, width: 2)),
      child: Text(p.name.characters.first,
          style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
    );

/// Friends, challenge rounds, tea houses and hall of fame. Offline demo data,
/// preset-only interactions, no free text.
class ArenaSocialScreen extends StatefulWidget {
  const ArenaSocialScreen({super.key, this.now});
  final DateTime? now;
  @override
  State<ArenaSocialScreen> createState() => _ArenaSocialScreenState();
}

class _ArenaSocialScreenState extends State<ArenaSocialScreen> {
  ArenaSocialStore? _s;
  final _players = seedSocialPlayers();
  int _myPower = 0;
  int _epsToday = 0;
  int _streak = 0;
  String? _note;

  DateTime get _now => widget.now ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final s = await ArenaSocialStore.open();
    int watching = 0, streak = 0, eps = 0;
    try {
      final lv = await LevelService().current();
      watching = lv.watching;
      streak = await LevelService().streak();
      eps = await LevelService().episodesToday(_now);
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _s = s;
      _streak = streak;
      _epsToday = eps;
      _myPower = challengePower(minutes: watching ~/ 2, episodes: watching ~/ 10, streak: streak);
    });
  }

  Future<void> _do(Future<void> Function() f, [String? note]) async {
    await f();
    if (!mounted) return;
    setState(() => _note = note);
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        backgroundColor: _paper,
        appBar: AppBar(
          backgroundColor: _paper,
          foregroundColor: _ink,
          elevation: 0,
          title: const Text('擂台 · Social', style: TextStyle(fontFamily: 'serif')),
          bottom: const TabBar(
            labelColor: _ink,
            indicatorColor: _gold,
            tabs: [Tab(text: '好友'), Tab(text: '擂台赛'), Tab(text: '茶馆'), Tab(text: '名人堂')],
          ),
        ),
        body: s == null
            ? const Center(child: CircularProgressIndicator(color: _gold))
            : TabBarView(children: [_friends(s), _challenge(s), _houses(s), _fame(s)]),
      ),
    );
  }

  Widget _friends(ArenaSocialStore s) {
    final now = _now;
    return ListView(padding: const EdgeInsets.all(12), children: [
      if (_note != null)
        Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(_note!, style: const TextStyle(color: _red))),
      _duoCard(s, now),
      for (final p in _players)
        Card(
          color: Colors.white.withValues(alpha: 0.7),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                _avatar(p),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(p.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _ink)),
                    Text('${_charName(p.charId)} · 连续 ${p.streak} 天 · 战力 ${p.power}',
                        style: TextStyle(fontSize: 12, color: _ink.withValues(alpha: 0.6))),
                  ]),
                ),
                if (s.isFriend(p))
                  const Text('好友', style: TextStyle(color: _red, fontWeight: FontWeight.w700)),
              ]),
              Wrap(spacing: 6, children: [
                TextButton(
                  onPressed: () => _do(() => s.toggleFollow(p.id)),
                  child: Text(s.follows.contains(p.id) ? '已关注' : '关注'),
                ),
                TextButton(
                  onPressed: s.likes.contains(p.id) ? null : () => _do(() => s.like(p.id)),
                  child: Text(s.likes.contains(p.id) ? '已赞' : '点赞'),
                ),
                if (s.isFriend(p)) ...[
                  TextButton(
                    onPressed: s.canEmote(p.id, now)
                        ? () => _do(() => s.sendEmote(p.id, now), '已发送：${kEmotes.first}')
                        : null,
                    child: Text(s.canEmote(p.id, now) ? kEmotes.first : '今日已发'),
                  ),
                  for (final g in kGifts)
                    TextButton(
                      onPressed: s.canGift(p.id, now)
                          ? () => _do(() => s.sendGift(p.id, now), '已送出${g.$2}')
                          : null,
                      child: Text(s.canGift(p.id, now) ? '送${g.$2}' : '今日已送'),
                    ),
                ],
              ]),
            ]),
          ),
        ),
    ]);
  }

  Widget _duoCard(ArenaSocialStore s, DateTime now) {
    final f = duoPartner(now);
    final ready = duoReady(myEpisodesToday: _epsToday, now: now);
    final claimed = s.duoClaimed(now);
    return Card(
      key: const Key('duo_card'),
      color: const Color(0xFFFBE9C6),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          _avatar(f),
          const SizedBox(width: 10),
          Expanded(
            child: Text('今日双人任务：和${f.name}各看完 1 集（今日已看 $_epsToday 集）',
                style: const TextStyle(color: _ink)),
          ),
          TextButton(
            key: const Key('duo_claim'),
            onPressed: (ready && !claimed)
                ? () async {
                    await s.claimDuo(now);
                    final g = await LevelService().recordBonusXp(kDuoXp, dailyCap: 60);
                    if (mounted) setState(() => _note = '双人任务完成，经验 +$g');
                  }
                : null,
            child: Text(claimed ? '已领取' : '领取'),
          ),
        ]),
      ),
    );
  }

  Widget _challenge(ArenaSocialStore s) {
    final now = _now;
    final key = roundKey(now);
    final joined = s.joinedRound() == key;
    final opp = opponentPower(key);
    final win = _myPower >= opp;
    return ListView(padding: const EdgeInsets.all(16), children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          key: const ValueKey('duel-stage'),
          height: 170,
          child: Stack(fit: StackFit.expand, children: [
            Image.asset('assets/art/duel_stage.webp',
                fit: BoxFit.cover,
                alignment: const Alignment(0, 0.15),
                errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFF1B2238))),
            const Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: EdgeInsets.only(bottom: 10),
                child: Text('擂台赛',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontFamily: 'serif',
                        fontWeight: FontWeight.w800,
                        shadows: [Shadow(blurRadius: 8, color: Colors.black)])),
              ),
            ),
          ]),
        ),
      ),
      const SizedBox(height: 10),
      Text('第 ${roundIndex(now) + 1} 轮 / 每日 3 轮', style: const TextStyle(fontSize: 18, color: _ink, fontFamily: 'serif')),
      const SizedBox(height: 8),
      Text('战力 = 观看分钟 + 完成集数 + 连续天数加成，每日有上限。当前连续 $_streak 天。',
          style: TextStyle(color: _ink.withValues(alpha: 0.7))),
      const SizedBox(height: 16),
      Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        _power('你', _myPower),
        const Text('VS', style: TextStyle(fontSize: 22, color: _red, fontWeight: FontWeight.w800)),
        _power('对手', joined ? opp : null),
      ]),
      const SizedBox(height: 16),
      if (!joined)
        FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _red),
            onPressed: () => _do(() => s.joinRound(key)),
            child: const Text('参加本轮'))
      else if (!s.roundPaid(key))
        FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _gold),
            onPressed: () async {
              await s.markRoundPaid(key);
              if (win) {
                await LevelService().recordBonusXp(20, dailyCap: 60);
                await s.addSeason(20);
                CharacterExpression.instance.trigger(CharacterMood.surprised);
              }
              if (mounted) setState(() => _note = win ? '获胜！经验 +20' : '再接再厉');
            },
            child: const Text('结算本轮'))
      else
        Text(win ? '本轮获胜' : '本轮告负，下一轮再来', style: const TextStyle(color: _red, fontSize: 16)),
      const SizedBox(height: 16),
      Text('赛季段位：${seasonTier(s.seasonPoints)}（${s.seasonPoints} 分）', style: const TextStyle(color: _ink)),
      if (_note != null) Text(_note!, style: const TextStyle(color: _red)),
    ]);
  }

  Widget _power(String label, int? v) => Column(children: [
        Text(label, style: const TextStyle(color: _ink)),
        Text(v == null ? '?' : '$v', style: const TextStyle(fontSize: 32, color: _ink, fontWeight: FontWeight.w800)),
      ]);

  Widget _houses(ArenaSocialStore s) {
    final mine = s.house;
    return ListView(padding: const EdgeInsets.all(12), children: [
      for (final h in kTeaHouses)
        Builder(builder: (_) {
          final joined = mine == h.id;
          final eps = h.weeklyEpisodes + (joined ? _myPower ~/ 30 : 0);
          final members = h.members + (joined ? 1 : 0);
          final full = members >= TeaHouse.maxMembers && !joined;
          return Card(
            color: Colors.white.withValues(alpha: 0.7),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Text(h.emblem, style: const TextStyle(fontSize: 28)),
                  const SizedBox(width: 10),
                  Expanded(
                      child: Text('${h.name}  $members/${TeaHouse.maxMembers}',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _ink))),
                  TextButton(
                    onPressed: full ? null : () => _do(() => s.joinHouse(joined ? null : h.id)),
                    child: Text(joined ? '退出' : (full ? '已满' : '加入')),
                  ),
                ]),
                const SizedBox(height: 6),
                LinearProgressIndicator(
                    value: (eps / TeaHouse.goal).clamp(0.0, 1.0),
                    color: _gold,
                    backgroundColor: _ink.withValues(alpha: 0.1)),
                const SizedBox(height: 4),
                Text('本周 $eps / ${TeaHouse.goal} 集 · ${houseMilestone(eps)}',
                    style: TextStyle(fontSize: 12, color: _ink.withValues(alpha: 0.6))),
                if (joined) Text('每看一集，点亮一盏灯笼 🏮', style: TextStyle(fontSize: 12, color: _ink.withValues(alpha: 0.6))),
              ]),
            ),
          );
        }),
    ]);
  }

  Widget _fame(ArenaSocialStore s) {
    final top = [..._players]..sort((a, b) => b.power.compareTo(a.power));
    return ListView(padding: const EdgeInsets.all(12), children: [
      const Text('名人堂 · 仅显示名字，奖励为外观', style: TextStyle(color: _ink, fontFamily: 'serif', fontSize: 16)),
      const SizedBox(height: 8),
      for (var i = 0; i < 10 && i < top.length; i++)
        ListTile(
          leading: Text('${i + 1}', style: const TextStyle(fontSize: 20, color: _red, fontWeight: FontWeight.w800)),
          title: Text(top[i].name, style: const TextStyle(color: _ink)),
          subtitle: Text('${_charName(top[i].charId)} · ${seasonTier(top[i].power * 6)}'),
          trailing: i < 3 ? const Text('🏆') : null,
        ),
    ]);
  }
}
