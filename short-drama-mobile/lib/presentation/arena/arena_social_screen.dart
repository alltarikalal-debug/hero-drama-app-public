import 'dart:math' as math;

import '../../core/zt.dart';
import '../../core/hero_config.dart';
import '../character/widgets/character_peek.dart';
import '../../l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../../services/arena/arena_social.dart';
import '../../services/arena/arena_ladder.dart';
import '../../services/character/character_expression.dart';
import '../../services/character/character_service.dart';
import '../../services/level_service.dart';
import 'arena_motion.dart';
import 'hof_frame.dart';
import '../../theme/app_theme.dart';
import '../../theme/world_theme.dart';
import '../weather/widgets/weather_layer.dart';
import '../../services/arena/arena_sound.dart';
import '../../services/character/pack_characters.dart';
import 'arena_mute_button.dart';
import '../../theme/typography.dart';
import '../../widgets/app_bar_title.dart';
import '../../services/character/avatar_resolver.dart';

Color _cw(Color classic, Color world) =>
    WorldTheme.accent == null ? classic : world;

// Dark Arena room (design sheet palette).
const _ink = Color(0xFFF6EEE2);
const _gold = Color(0xFFF5C451);
Color get _paper => _cw(const Color(0xFF0B0205), AppTheme.backgroundDarkBlue);
Color get _panel => _cw(const Color(0xFF1E0A0F), AppTheme.backgroundDarkBlueSecondary);
Color get _line => _cw(const Color(0xFF785428), AppTheme.accentBlueDark.withValues(alpha: 0.7));
const _dim = Color(0xFFC4AC94);
Color get _red => _cw(const Color(0xFFC1121F), AppTheme.accentBlueDark);

Widget _art(String file, {double size = 22, Key? key}) => Image.asset(
    'assets/arena/$file',
    key: key,
    width: size,
    height: size,
    errorBuilder: (_, __, ___) => SizedBox(width: size, height: size));

String _medalFor(int points) => points >= 1500
    ? 'medal_jade.png'
    : points >= 800
        ? 'medal_gold.png'
        : points >= 300
            ? 'medal_silver.png'
            : 'medal_bronze.png';

ThemeData _arenaTheme(BuildContext c) => Theme.of(c).copyWith(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: _paper,
      textTheme: Theme.of(c).textTheme.apply(bodyColor: _ink, displayColor: _ink),
      listTileTheme: const ListTileThemeData(
          textColor: _ink, iconColor: _gold, subtitleTextStyle: TextStyle(color: _dim)),
      cardTheme: CardThemeData(
          color: _panel,
          elevation: 0,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: _line))),
      textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
              foregroundColor: _gold, disabledForegroundColor: _dim)),
    );

Color _accent(String charId) {
  for (final c in CharacterService.all) {
    if (c.id == charId) return c.accent;
  }
  return _gold;
}

String _charName(String charId) => charName(charId);

/// Every row names a character, so the row shows that character's portrait;
/// the letter is only the fallback when the art is missing.
Widget _avatar(SocialPlayer p, {double size = 44}) => Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: _accent(p.charId).withValues(alpha: 0.85),
          border: Border.all(color: _gold, width: 2)),
      child: Image.asset(
          AvatarResolver.portraitFor(p.charId)!,
          fit: BoxFit.cover,
          alignment: Alignment.topCenter,
          errorBuilder: (_, __, ___) => Text(p.name.characters.first,
              style: const TextStyle(
                  color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700))),
    );

/// Friends, challenge rounds, tea houses and hall of fame. Offline demo data,
/// preset-only interactions, no free text.
/// Muse's preset group emblems for the tea houses that have one.
String? _emblemAsset(String id) => switch (id) {
      't1' => 'assets/arena/group_emblem_lantern.png',
      't2' => 'assets/arena/group_emblem_moon.png',
      't3' => 'assets/arena/group_emblem_bamboo.png',
      't4' => 'assets/arena/group_emblem_cloud.png',
      _ => null,
    };

class ArenaSocialScreen extends StatefulWidget {
  const ArenaSocialScreen({super.key, this.now});
  final DateTime? now;
  @override
  State<ArenaSocialScreen> createState() => _ArenaSocialScreenState();
}

class _ArenaSocialScreenState extends State<ArenaSocialScreen>
    with ArenaSoundState<ArenaSocialScreen> {
  @override
  String? get soundCharId => PackCharacters.activeId;

  ArenaSocialStore? _s;
  List<SocialPlayer> _players = const [];
  String? _playersLocale;
  int _myPower = 0;
  int _epsToday = 0;

  /// The ladder's season score, from the ledger: it pays for watching.
  int _season = 0;
  int _streak = 0;
  String? _note;

  AppLocalizations get _l10n =>
      AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'));

  DateTime get _now => widget.now ?? DateTime.now();

  /// The tree's language, for the names this screen draws.
  String get _locale => Localizations.localeOf(context).languageCode;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The friend names are drawn, so they follow the tree's locale, not the
    // process-wide default: seeded once per locale, and again if it changes.
    final locale = Localizations.localeOf(context).languageCode;
    if (_playersLocale != locale) {
      _playersLocale = locale;
      _players = seedSocialPlayers(localeName: locale);
    }
  }

  @override
  void initState() {
    super.initState();
    WeatherLayer.hold();
    CharacterPeek.hold();
    _load();
  }

  @override
  void dispose() {
    WeatherLayer.release();
    CharacterPeek.release();
    super.dispose();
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
    var season = 0;
    try {
      final ledger = await ArenaLadderLedger.open();
      await ledger.capture();
      season = ledger.seasonPoints;
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _s = s;
      _streak = streak;
      _epsToday = eps;
      _season = season;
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
    return Theme(
      data: _arenaTheme(context),
      child: DefaultTabController(
      length: 4,
      child: Scaffold(
        backgroundColor: _paper,
        appBar: AppBar(
            toolbarHeight: appBarTitleHeight(context),
          backgroundColor: _paper,
          foregroundColor: _ink,
          elevation: 0,
          // The one family here is Cinzel, which has no CJK glyph, and a style
          // that names one family carries no chain for the engine to reach a
          // CJK face with. AppType.display is Cinzel plus AppType.fallback.
          title: appBarTitle(context, Text(_l10n.arenaSocialTitle,
              style: AppType.display(
                  // Sized down above 1.5 so the two-line bar still holds
                  // this title at 320 in the display face.
                  fontSize: appBarTitleSize(context, 20),
                  fontWeight: FontWeight.w600))),
          actions: const [ArenaMuteButton()],
          bottom: TabBar(
            // Four labels do not fit a 360 px phone, so the row scrolls. The
            // fourth label is "Fame", not "Hall of fame": a tab cut mid-word at
            // the shipped scale reads as broken rather than as a peek.
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: _ink,
            indicatorColor: _gold,
            tabs: [Tab(text: _l10n.arenaSocialFriends), Tab(text: _l10n.arenaSocialArena), Tab(text: _l10n.arenaSocialTeaHouse), Tab(text: _l10n.arenaSocialFame)],
          ),
        ),
        body: s == null
            ? const Center(child: CircularProgressIndicator(color: _gold))
            : TabBarView(children: [_friends(s), _challenge(s), _houses(s), _fame(s)]),
      ),
    ));
  }

  Widget _friends(ArenaSocialStore s) {
    final now = _now;
    return ListView(padding: const EdgeInsets.all(12), children: [
      if (_note != null)
        Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(_note!, style: TextStyle(color: _red))),
      ArenaReveal(dy: 20, child: _duoCard(s, now)),
      for (final p in _players)
        ArenaReveal(
          key: ValueKey('friend-reveal-${p.id}'),
          delay: Duration(milliseconds: 100 + math.min(_players.indexOf(p), 8) * 60),
          dy: 20,
          child: Card(
          color: _panel,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                _avatar(p),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(p.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _ink)),
                    Text(_l10n.arenaSocialFriendLine(_charName(p.charId), p.streak, p.power),
                        style: TextStyle(fontSize: 12, color: _dim)),
                  ]),
                ),
                if (s.isFriend(p))
                  Text(_l10n.arenaSocialFriends, style: TextStyle(color: _red, fontWeight: FontWeight.w700)),
              ]),
              Wrap(spacing: 6, children: [
                TextButton.icon(
                  onPressed: () => _do(() => s.toggleFollow(p.id)),
                  icon: _art('icon_follow.png'),
                  label: Text(s.follows.contains(p.id) ? _l10n.arenaSocialFollowing : _l10n.arenaSocialFollow),
                ),
                TextButton.icon(
                  onPressed: s.likes.contains(p.id) ? null : () => _do(() => s.like(p.id)),
                  icon: _art('icon_like.png'),
                  label: Text(s.likes.contains(p.id) ? _l10n.arenaSocialLiked : _l10n.arenaSocialLike),
                ),
                if (s.isFriend(p)) ...[
                  TextButton.icon(
                    onPressed: s.canEmote(p.id, now)
                        ? () => _do(() => s.sendEmote(p.id, now), _l10n.arenaSocialEmoteSent(emotes(localeName: _locale).first))
                        : null,
                    icon: _art('icon_cheer.png'),
                    label: Text(s.canEmote(p.id, now)
                        ? emotes(localeName: _locale).first
                        : _l10n.arenaSocialEmoteUsed),
                  ),
                  for (final g in gifts(localeName: _locale))
                    TextButton.icon(
                      onPressed: s.canGift(p.id, now)
                          ? () => _do(() => s.sendGift(p.id, now), _l10n.arenaSocialGiftSent(g.$2))
                          : null,
                      icon: _art(g.$1 == 'star' ? 'icon_gift_star.png' : 'icon_gift_lantern.png'),
                      label: Text(s.canGift(p.id, now) ? _l10n.arenaSocialSendGift(g.$2) : _l10n.arenaSocialGiftUsed),
                    ),
                ],
              ]),
            ]),
          ),
        )),
    ]);
  }

  Widget _duoCard(ArenaSocialStore s, DateTime now) {
    final f = duoPartner(now);
    final ready = duoReady(myEpisodesToday: _epsToday, now: now);
    final claimed = s.duoClaimed(now);
    return Card(
      key: const Key('duo_card'),
      color: _cw(const Color(0xFF341210), AppTheme.cardDarkBlue),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Builder(builder: (context) {
          // At large text the button beside the sentence leaves it about 110
          // dp, and "watched" broke in the middle (survey word check, run
          // 48281539418). From 1.3 up the button goes under the sentence, so
          // the sentence keeps the row's width and every word stays whole.
          final stacked = MediaQuery.textScalerOf(context).scale(1.0) > 1.3;
          final button = TextButton(
            key: const Key('duo_claim'),
            onPressed: (ready && !claimed)
                ? () async {
                    await s.claimDuo(now);
                    final g = await LevelService().recordBonusXp(kDuoXp, dailyCap: 60);
                    if (mounted) setState(() => _note = _l10n.arenaSocialDuoDone(g));
                  }
                : null,
            child: Text(claimed ? _l10n.arenaSocialClaimed : _l10n.arenaSocialClaim),
          );
          final sentence = Text(
              _l10n.arenaSocialDuoQuest(f.name, _epsToday),
              style: const TextStyle(color: _ink));
          if (stacked) {
            return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(children: [
                    _avatar(f),
                    const SizedBox(width: 10),
                    Expanded(child: sentence),
                  ]),
                  Align(alignment: AlignmentDirectional.centerEnd, child: button),
                ]);
          }
          return Row(children: [
            _avatar(f),
            const SizedBox(width: 10),
            Expanded(child: sentence),
            button,
          ]);
        }),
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
      ArenaReveal(
        dy: 24,
        scaleFrom: 0.94,
        child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          key: const ValueKey('duel-stage'),
          height: 170,
          child: Stack(fit: StackFit.expand, children: [
            Image.asset('assets/arena/duel_stage.webp',
                fit: BoxFit.cover,
                alignment: const Alignment(0, 0.15),
                errorBuilder: (_, __, ___) => ColoredBox(color: _cw(const Color(0xFF1B2238), AppTheme.surfaceDarkBlue))),
            Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: EdgeInsets.only(bottom: 10),
                child: Text(_l10n.arenaSocialArena,
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontFamily: 'Cinzel',
                        fontWeight: FontWeight.w800,
                        shadows: [Shadow(blurRadius: 8, color: Colors.black)])),
              ),
            ),
          ]),
        ),
      )),
      const SizedBox(height: 10),
      ArenaReveal(
        delay: const Duration(milliseconds: 160),
        dy: 24,
        child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          height: 96,
          child: Stack(fit: StackFit.expand, children: [
            Image.asset('assets/arena/versus_banner.webp',
                key: const ValueKey('arena-versus-banner'),
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox.shrink()),
            // Drawn, not the stamped art: seal_stamp.png is a Chinese
            // character, and the match screen already replaced it with a drawn
            // LIVE pill. Same treatment here.
            Center(
                child: Container(
                    key: const ValueKey('arena-seal'),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                        color: _ink,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: _gold, width: 1.5)),
                    child: Text(_l10n.arenaLiveLabel,
                        style: TextStyle(
                            color: _gold,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.5,
                            fontFamily: 'Cinzel')))),
          ]),
        ),
      )),
      const SizedBox(height: 10),
      Row(children: [
        _art('faction_emblem.png', size: 30, key: const ValueKey('arena-faction-emblem')),
        const SizedBox(width: 8),
        Expanded(
          child: Text(_l10n.arenaSocialRoundLine(roundIndex(now) + 1, HeroConfig.arenaRoundsPerDay), style: const TextStyle(fontSize: 18, color: _ink, fontFamily: 'Cinzel')),
        ),
      ]),
      const SizedBox(height: 8),
      Text(_l10n.arenaSocialPowerExplainer(_streak),
          style: TextStyle(color: _dim)),
      const SizedBox(height: 16),
      Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        _power(_l10n.arenaYou, _myPower),
        Text(_l10n.arenaSocialVs, style: TextStyle(fontSize: 22, color: _red, fontWeight: FontWeight.w800)),
        _power(_l10n.arenaSocialOpponent, joined ? opp : null),
      ]),
      const SizedBox(height: 16),
      if (!joined)
        FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _red),
            onPressed: () => _do(() => s.joinRound(key)),
            child: Text(_l10n.arenaSocialJoinRound))
      else if (!s.roundPaid(key))
        FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _gold),
            onPressed: () async {
              await s.markRoundPaid(key);
              if (win) {
                // XP only. The Arena score is the ladder ledger's, and it
                // pays for watching: a tap must not add to it.
                await LevelService().recordBonusXp(20, dailyCap: 60);
                CharacterExpression.instance.trigger(CharacterMood.surprised);
              }
              if (mounted) setState(() => _note = win ? _l10n.arenaSocialWinXp : _l10n.arenaSocialKeepGoing);
            },
            child: Text(_l10n.arenaSocialSettleRound))
      else
        ArenaReveal(
          key: const ValueKey('arena-result-reveal'),
          dy: 30,
          scaleFrom: 0.8,
          child: Container(
          key: const ValueKey('arena-result'),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
              color: _panel,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: win ? _gold : _line)),
          child: Row(children: [
            // Drawn mark: the stamped art carries Chinese characters.
            Icon(win ? Icons.emoji_events_rounded : Icons.shield_outlined,
                size: 44, color: win ? _gold : _dim),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(win ? _l10n.arenaSocialVictory : _l10n.arenaSocialDefeat,
                    style: TextStyle(
                        color: win ? _gold : _dim,
                        fontFamily: 'Cinzel',
                        fontSize: 26,
                        fontWeight: FontWeight.w800)),
                Text(win ? _l10n.arenaSocialWonRound : _l10n.arenaSocialLostRound,
                    style: const TextStyle(color: _ink, fontSize: 14)),
                Text(_l10n.arenaSocialPowerScore(_myPower, opp),
                    style: const TextStyle(color: _dim, fontSize: 12)),
              ]),
            ),
          ]),
        )),
      const SizedBox(height: 16),
      Row(children: [
        _art(_medalFor(_season), size: 34, key: const ValueKey('arena-season-medal')),
        const SizedBox(width: 8),
        Expanded(
          child: Text(_l10n.arenaSocialSeasonRank(seasonTier(_season, localeName: _l10n.localeName), _season), style: const TextStyle(color: _ink)),
        ),
      ]),
      if (_note != null) Text(_note!, style: TextStyle(color: _red)),
    ]);
  }

  Widget _power(String label, int? v) => Column(children: [
        Text(label, style: const TextStyle(color: _ink)),
        Text(v == null ? '?' : '$v', style: const TextStyle(fontSize: 32, color: _ink, fontWeight: FontWeight.w800)),
      ]);

  Widget _houses(ArenaSocialStore s) {
    final mine = s.house;
    // One snapshot: teaHouses() builds a fresh list, so indexOf(h) on a
    // second call would not find h.
    final houses = teaHouses(localeName: _locale);
    return ListView(padding: const EdgeInsets.all(12), children: [
      for (final h in houses)
        Builder(builder: (_) {
          final joined = mine == h.id;
          final eps = h.weeklyEpisodes + (joined ? _myPower ~/ 30 : 0);
          final members = h.members + (joined ? 1 : 0);
          final full = members >= TeaHouse.maxMembers && !joined;
          return ArenaReveal(
            key: ValueKey('house-reveal-${h.id}'),
            delay: Duration(milliseconds: 60 + houses.indexOf(h) * 90),
            dy: 24,
            child: Card(
            color: _panel,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  SizedBox(
                      width: 36,
                      height: 36,
                      child: _emblemAsset(h.id) == null
                          ? Text(h.emblem, style: const TextStyle(fontSize: 28))
                          : Image.asset(_emblemAsset(h.id)!,
                              errorBuilder: (_, __, ___) => Text(h.emblem,
                                  style: const TextStyle(fontSize: 28)))),
                  const SizedBox(width: 10),
                  Expanded(
                      child: Text('${h.name}  $members/${TeaHouse.maxMembers}',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _ink))),
                  TextButton(
                    onPressed: full ? null : () => _do(() => s.joinHouse(joined ? null : h.id)),
                    child: Text(joined ? _l10n.arenaSocialLeave : (full ? _l10n.arenaSocialFull : _l10n.arenaSocialJoin)),
                  ),
                ]),
                const SizedBox(height: 6),
                TweenAnimationBuilder<double>(
                    tween: Tween<double>(
                        begin: 0, end: (eps / TeaHouse.goal).clamp(0.0, 1.0)),
                    duration: const Duration(milliseconds: 900),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, __) => LinearProgressIndicator(
                        value: v, color: _gold, backgroundColor: Colors.white12)),
                const SizedBox(height: 4),
                Text(_l10n.arenaSocialTeaWeek(eps, TeaHouse.goal, houseMilestone(eps, localeName: _l10n.localeName)),
                    style: TextStyle(fontSize: 12, color: _dim)),
                if (joined) Text(_l10n.arenaSocialTeaLantern, style: TextStyle(fontSize: 12, color: _dim)),
              ]),
            ),
          ));
        }),
    ]);
  }

  Widget _fame(ArenaSocialStore s) {
    final top = [..._players]..sort((a, b) => b.power.compareTo(a.power));
    const medals = ['medal_champion.png', 'medal_gold.png', 'medal_silver.png', 'medal_bronze.png', 'medal_bronze.png'];
    return ListView(padding: const EdgeInsets.all(12), children: [
      Row(children: [
        _art('title_badge.png', size: 34, key: const ValueKey('arena-title-badge')),
        const SizedBox(width: 8),
        Expanded(
          child: Text(_l10n.arenaSocialFameNote, style: const TextStyle(color: _ink, fontFamily: 'Cinzel', fontSize: 16)),
        ),
      ]),
      const SizedBox(height: 8),
      HofFrame(
        key: const ValueKey('arena-hof-frame'),
        child: Column(children: [
          for (var i = 0; i < 5 && i < top.length; i++)
            ArenaReveal(
              key: ValueKey('fame-reveal-$i'),
              delay: Duration(milliseconds: 80 + (4 - i) * 110),
              dy: 26,
              scaleFrom: i == 0 ? 0.88 : 1.0,
              child: ListTile(
              leading: i == 0
                  ? ArenaGoldPulse(
                      gold: _gold,
                      accent: AppTheme.accentBlue,
                      child: _art(medals[i], size: 44))
                  : _art(medals[i], size: 34),
              title: Text(top[i].name, style: TextStyle(color: _gold, fontWeight: i == 0 ? FontWeight.w800 : FontWeight.w600, fontSize: i == 0 ? 18 : 15)),
              subtitle: Text('${_charName(top[i].charId)} · ${seasonTier(top[i].power * 6, localeName: _l10n.localeName)}'),
              trailing: Text('${i + 1}', style: const TextStyle(fontSize: 20, color: _dim, fontWeight: FontWeight.w800)),
            )),
        ]),
      ),
      const SizedBox(height: 6),
      // Rows 1-5 sit in the gold frame; 6-10 are plain rows, and without this
      // the frame reads as the list running on rather than a second tier.
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 12, 4, 2),
        child: Text(
          _l10n.arenaSocialRanksSixToTen,
          key: const ValueKey('arena-fame-rest'),
          style: const TextStyle(
              color: _dim,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6),
        ),
      ),
      for (var i = 5; i < 10 && i < top.length; i++)
        ArenaReveal(
          key: ValueKey('fame-reveal-$i'),
          delay: Duration(milliseconds: 520 + (i - 5) * 60),
          dy: 18,
          child: ListTile(
          leading: SizedBox(
            width: 34,
            child: Row(children: [
              Container(
                width: 30,
                height: 30,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _accent(top[i].charId).withValues(alpha: 0.85),
                    border: Border.all(color: _line, width: 1.2)),
                child: Image.asset(
                    AvatarResolver.portraitFor(top[i].charId)!,
                    fit: BoxFit.cover,
                    alignment: Alignment.topCenter,
                    errorBuilder: (_, __, ___) => const Icon(Icons.person,
                        size: 16, color: Colors.white70)),
              ),
            ]),
          ),
          title: Text(top[i].name, style: const TextStyle(color: _ink)),
          subtitle: Text('${_charName(top[i].charId)} · ${seasonTier(top[i].power * 6, localeName: _l10n.localeName)}'),
          // Same slot and style as ranks 1-5 (right-aligned, 20 pt).
          trailing: Text('${i + 1}', style: const TextStyle(fontSize: 20, color: _dim, fontWeight: FontWeight.w800)),
        )),
      Center(
        child: Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(_l10n.arenaSocialFameFooter,
              style: const TextStyle(color: _dim, fontSize: 11.5)),
        ),
      ),
    ]);
  }
}

