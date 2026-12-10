import '../../core/hero_config.dart';
import '../../core/cta_height.dart';
import '../drama/drama_navigation.dart';
import '../../core/zt.dart';
import '../../l10n/app_localizations.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'arena_motion.dart';
import 'hof_frame.dart';
import '../character/widgets/character_peek.dart';
import 'package:provider/provider.dart';

import '../../services/arena/arena_repository.dart';
import '../../services/character/character_service.dart';
import '../../services/character/pack_characters.dart';
import '../../services/level_service.dart';
import '../weather/widgets/weather_layer.dart';
import '../../widgets/hero_logo_safe_zone.dart';
import '../../widgets/scroll_edge_fade.dart';
import 'arena_lobby_screen.dart';
import 'arena_social_screen.dart';
import 'arena_world.dart';
import '../../theme/app_theme.dart';
import '../../theme/world_theme.dart';
import '../../services/arena/arena_sound.dart';
import 'arena_mute_button.dart';
import '../../widgets/music_mute_button.dart';
import '../../services/character/avatar_resolver.dart';

const _dim = AppTheme.bronzeDim;
Color get _acc => AppTheme.accentBlue;

Color _cw(Color classic, Color world) =>
    WorldTheme.accent == null ? classic : world;

// Dark Arena room (design sheet palette): text is cream, rewards gold.
const _ink = AppTheme.cream;
const _gold = AppTheme.goldBright;
Color get _paper => _cw(AppTheme.wineBlack, AppTheme.backgroundDarkBlue);
Color get _panel => _cw(AppTheme.winePanel, AppTheme.backgroundDarkBlueSecondary);
Color get _line => _cw(AppTheme.bronze, AppTheme.accentBlueDark.withValues(alpha: 0.7));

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
  /// so the row shows her portrait and title instead of a bare letter and the
  /// interface's word for a player with no character, while the other tabs show
  /// the portrait.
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
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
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
                Text(l10n.arenaNotOpenMessage,
                    textAlign: TextAlign.center),
                const SizedBox(height: 16),
                TextButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    child: Text(l10n.backLabel)),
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
            colors: [_cw(AppTheme.wineBlack, AppTheme.backgroundDarkBlue), _cw(AppTheme.wineDeep, AppTheme.surfaceDarkBlue)],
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
                  Builder(builder: (context) {
                    final big =
                        MediaQuery.textScalerOf(context).scale(1.0) > 1.3;
                    final label = TextButton(
                      onPressed: () => DramaNav.pushOnce(context,
                          key: 'arena-social',
                          builder: (_) => const ArenaSocialScreen()),
                      child: _clamp(Text(
                          zt('好友 · 擂台', 'Friends · Arena'),
                          maxLines: big ? 2 : 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: _ink, fontSize: 12.5))),
                    );
                    final controls = <Widget>[
                      const ArenaMuteButton(color: _ink),
                      const Padding(
                          padding: EdgeInsets.only(right: 4),
                          child: SmartBackButton(color: _ink)),
                    ];
                    if (big) {
                      return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              const HeroLogoSafeZone(height: 44),
                              const Spacer(),
                              ...controls,
                            ]),
                            Align(
                                alignment: Alignment.centerLeft, child: label),
                          ]);
                    }
                    return Row(children: [
                      const HeroLogoSafeZone(height: 44),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: label,
                        ),
                      ),
                      ...controls,
                    ]);
                  }),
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

  TextStyle _tabStyle(bool on) => TextStyle(
      fontFamily: 'Cinzel',
      fontSize: 15,
      color: on ? _ink : const Color(0xFF8C7660),
      fontWeight: on ? FontWeight.w700 : FontWeight.w400);

  Widget _tabs(double pad) {
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    final bigText = MediaQuery.textScalerOf(context).scale(1.0) > 1.5;

    Widget t(ArenaTab tab, String label,
        {double minWidth = 0, double hPad = 6, BuildContext? measureIn}) {
      final on = _tab == tab;
      final style = _tabStyle(on);
      // A FittedBox sat around each label with BoxFit.scaleDown, and _clamp
      // capped the scaler at 1.3 on top of it. Together they defeated the
      // user's text scale, and they did it unevenly, because each label shrank
      // by however much it needed: at 320x568 and 200% WEEKLY painted large,
      // OVERALL smaller and BY CHARACTER at about 14 px where the user asked
      // for 30, with the letter spacing distorted with it.
      //
      // Both are gone at every text size, not only above 1.4. A scale-down that
      // only applies at normal text size is still the user's label painted
      // smaller than the size it was set in: at 100% "BY CHARACTER" painted at
      // 15.5 dp in a row whose other two labels painted at 21.0, a ratio of
      // 0.74, which is the same defect the 200% case was.
      //
      // The row grows instead: the container grows before the text shrinks.
      // Above 1.5 the tab takes the width its own label needs on one line and
      // the row scrolls sideways to reach it, because in a fixed third of 320
      // dp "Character" needed three lines and was cut, then broke as
      // CHAR/ACTER given two, which reads as a bug rather than as large text.
      // At 100% the three tabs stay equal thirds of a row that stays 320 wide,
      // and the room the longest label needs comes out of the tab's own
      // horizontal padding: measured in the bold weight it can be selected in,
      // "Character" needs 91 and its box was 84 with 6 dp of padding a side.
      final labelWidget = Text(label,
          maxLines: 2,
          softWrap: true,
          textAlign: TextAlign.center,
          style: style);

      final tabBody = GestureDetector(
          onTap: () {
            ArenaSound.instance.tab();
            _tab = tab;
            _reload();
          },
          child: Container(
            // Equal height, label centred: the underline sits at the row
            // bottom for all three tabs. Above 1.4 the row grows with the
            // wrapped label instead of clipping it.
            height: null,
            // A real gap: scaleDown shrank the labels until they ran
            // together as "WEEKLYOVERALLBY CHARACTER". It gives way before
            // the width does, and only as far as the longest label needs.
            padding: EdgeInsets.symmetric(horizontal: hPad),
            alignment: Alignment.center,
            decoration: BoxDecoration(
                border: Border(
                    bottom: BorderSide(
                        color: on ? _acc : _line,
                        width: on ? 2.5 : 1))),
            child: labelWidget,
          ),
        );
      if (!bigText) return Expanded(child: tabBody);
      // Measured in the context the label will paint in, not this one: the
      // ambient DefaultTextStyle below the Scaffold carries the letter spacing
      // and line height the label actually uses, and a tab measured without
      // them is a few dp too narrow and cuts the word it was widened for.
      return SizedBox(
        width: math.max(minWidth, _labelWidth(measureIn!, label, style) + 12),
        child: tabBody,
      );
    }

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: pad + 8),
      child: LayoutBuilder(
        builder: (context, box) {
          final third = box.maxWidth / 3;
          if (bigText) {
            return ScrollEdgeFade(
              key: const Key('arena_tab_edge_fade'),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  t(ArenaTab.weekly, l10n.arenaTabWeekly,
                      minWidth: third, measureIn: context),
                  t(ArenaTab.overall, l10n.arenaTabOverall,
                      minWidth: third, measureIn: context),
                  t(ArenaTab.character, l10n.arenaTabByCharacter,
                      minWidth: third, measureIn: context),
                ]),
              ),
            );
          }
          final widest = [
            l10n.arenaTabWeekly,
            l10n.arenaTabOverall,
            l10n.arenaTabByCharacter,
          ]
              .map((label) => _labelWidth(context, label, _tabStyle(true)))
              .reduce(math.max);
          final hPad = math.min(
              6.0, math.max(0.0, ((third - widest) / 2).floorToDouble()));
          // The row keeps the two lines of height it had while a label still
          // wrapped in it, so nothing below the row moves when the word stops
          // wrapping. Only the word changes.
          final line = _labelHeight(context, l10n.arenaTabByCharacter,
              _tabStyle(true));
          return ConstrainedBox(
            constraints: BoxConstraints(minHeight: (line * 2).ceilToDouble()),
            child: Row(children: [
              t(ArenaTab.weekly, l10n.arenaTabWeekly, hPad: hPad),
              t(ArenaTab.overall, l10n.arenaTabOverall, hPad: hPad),
              t(ArenaTab.character, l10n.arenaTabByCharacter, hPad: hPad),
            ]),
          );
        },
      ),
    );
  }

  /// One line's height for [label], in the face and at the scale it paints in.
  double _labelHeight(BuildContext context, String label, TextStyle style) {
    final painted = DefaultTextStyle.of(context).style.merge(style);
    final painter = TextPainter(
      text: TextSpan(text: label, style: painted),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final height = painter.preferredLineHeight;
    painter.dispose();
    return height;
  }

  /// The width [label] needs on one line, measured in the face and at the text
  /// scale it will paint in. Above 1.5 a tab is this wide, so the label is
  /// never wrapped, never broken mid-word and never cut; the row scrolls
  /// sideways instead, which is what the rest of the app does at large text.
  double _labelWidth(BuildContext context, String label, TextStyle style) {
    // The style the label actually paints with, not the one passed in: a Text
    // merges its style into the ambient DefaultTextStyle, so measuring the bare
    // one measures a narrower face and comes back with a tab that is a few dp
    // short - measured at 93 dp against the 95 the label needed, and the word
    // was cut in the box the search said would hold it.
    final painted = DefaultTextStyle.of(context).style.merge(style);
    final painter = TextPainter(
      text: TextSpan(text: label, style: painted),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width.ceilToDouble();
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

  String _m1(ArenaPlayer p) {
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    return _tab == ArenaTab.weekly
        ? l10n.arenaPointsValue(p.weeklyPoints)
        : l10n.arenaLevelValue(p.level);
  }

  String _m2(ArenaPlayer p) {
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    return _tab == ArenaTab.weekly
        ? l10n.arenaLevelValue(p.level)
        : l10n.arenaBondValue(p.bond);
  }

  /// Display and control type clamps at 1.3: wordmark, tab strip, chips and
  /// the bar label stop growing there. Content text keeps scaling to 2.0.
  Widget _clamp(Widget child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(
                MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.3))),
        child: child,
      );

  // No flag glyph anywhere in the Arena: Android ships no country flags
  // (Noto Color Emoji has none), so a regional-indicator pair paints as two
  // letter boxes on every Android phone, not only in a test render.
  Widget _header(double pad) {
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    // The band is drawn at the art's own aspect, so its height follows the
    // screen width. The title sits in the band's lower strip (over the dark
    // crowd row) and everything else starts below it, so the five fire bowls
    // are not covered by the button.
    final bandHeight = MediaQuery.sizeOf(context).width * 600 / 1080;
    final content = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SizedBox(height: math.max(0, bandHeight - 52)),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 4),
                    // A Wrap, not a Row: at 200% the title alone is wider
                    // than a 320 phone, so the "Compete" chip has to drop to
                    // the next line instead of pushing the row 53px past the
                    // right edge. At 100% it still sits on the title's
                    // baseline, which is the look it had as a Row.
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.end,
                      spacing: 8,
                      children: [
                      _clamp(Text(l10n.arenaTitle,
                          style: TextStyle(
                              fontFamily: 'Cinzel',
                              fontSize: 34,
                              color: _ink,
                              fontWeight: FontWeight.w700,
                              // Over the band the title sits on art, not on the
                              // page: a soft shadow keeps cream readable where
                              // a light shaft crosses behind the first letters.
                              shadows: const [
                                Shadow(blurRadius: 12, color: Colors.black54)
                              ]))),
                      Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                            color: _cw(AppTheme.crimson, AppTheme.accentBlueDark),
                            borderRadius: BorderRadius.circular(4)),
                        child: _clamp(Text(zt('竞技', 'Compete'),
                            style: TextStyle(color: Colors.white, fontSize: 11))),
                      ),
                    ]),
                  ),
                  if (HeroConfig.arenaEnabled)
                  Padding(
                    padding: EdgeInsets.fromLTRB(4, 10, 4, 2),
                    child: SizedBox(
                      // 48, not 38: the label was 20dp tall inside a 38dp
                      // container, so the height was the box's and it sat under
                      // the 48dp touch target on every width.
                      //
                      // 48 is the floor, not the answer: the same defect as D3
                      // one scale away, so the label decides the rest.
                      height: ctaMinHeight(context,
                          fraction: 48,
                          label: zt('进入擂台', 'Enter the arena'),
                          style: const TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w700),
                          verticalPadding: 12,
                          maxLines: null),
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
                          backgroundColor: _cw(AppTheme.crimson, AppTheme.accentBlueDark),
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
    // The band: the arena interior from high up, 1080x600, drawn at the full
    // screen width so the five fire bowls keep the proportion they were drawn
    // at. It bleeds past the list's side padding and sits behind the header
    // only; the scrim darkens downward so the title, the button and the
    // country banner keep the contrast they had on the page.
    return Stack(children: [
      Positioned(
        top: 0,
        left: -(pad + 4),
        right: -(pad + 4),
        height: bandHeight,
        child: IgnorePointer(
          child: Stack(fit: StackFit.expand, children: [
            Image.asset(ArenaWorld.headerBand,
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
                filterQuality: FilterQuality.medium,
                errorBuilder: (_, __, ___) => const SizedBox.shrink()),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    _paper.withValues(alpha: 0.34),
                    _paper.withValues(alpha: 0.55),
                    _paper.withValues(alpha: 0.94),
                  ],
                ),
              ),
            ),
          ]),
        ),
      ),
      content,
    ]);
  }

  Widget _body(ArenaStanding s, double pad) {
    final top = s.top;
    final podium = top.take(3).toList();
    final rest = top.skip(3).toList();
    final sk = '${_tab.name}-$_char';
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    final caption = _tab == ArenaTab.weekly
        ? l10n.arenaRankedByPointsWeek
        : l10n.arenaRankedByLevelBond;
    return Stack(children: [
      ShaderMask(
        shaderCallback: (r) => LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: const [
            Color(0x00000000),
            Color(0x00000000),
            Color(0xFF000000),
            Color(0xFF000000)
          ],
          // Fully clear for the last 8dp under the strip, then a 28dp ramp:
          // a row is gone before it is faint, not faint as it disappears.
          stops: [
            0.0,
            (8 / r.size.height).clamp(0.0, 0.08),
            (36 / r.size.height).clamp(0.0, 0.35),
            1.0
          ],
        ).createShader(Offset.zero & r.size),
        blendMode: BlendMode.dstIn,
        child: ListView(
        key: ValueKey('arena-list-$sk'),
        // The sticky My Rank card sits over the end of the list: the last rows
        // came out from under it with no fade (pixel pass, 1.1.9g).
        // The pinned rank card grows with the text, so the room under the
        // list grows with it too; at 200% the last row was cut by it.
        padding: EdgeInsets.fromLTRB(
            pad + 4,
            0,
            pad + 4,
            200),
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
              // Three columns cannot hold a name, a role, a points line and a
              // country at 200%, so above 1.3 each place gets the full width
              // in rank order instead.
              child: MediaQuery.textScalerOf(context).scale(1.0) > 1.3
                  ? Column(children: [
                      for (final e in [
                        (podium[0], 1, 170.0),
                        (podium[1], 2, 130.0),
                        (podium[2], 3, 115.0),
                      ])
                        Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _podium(e.$1, e.$2, e.$3)),
                    ])
                  : Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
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
          if (MediaQuery.textScalerOf(context).scale(1.0) > 1.3)
            Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 20),
                child: _myRank(s, pad)),
        ],
      ),
      ),
      // Above 1.3 the rank card scrolls with the list instead of being
      // pinned: a pinned card covers whatever stacked card is under it.
      if (MediaQuery.textScalerOf(context).scale(1.0) <= 1.3)
      Positioned(
          left: pad + 4,
          right: pad + 4,
          bottom: 12,
          child: ArenaReveal(
              key: ValueKey('$sk-me'),
              delay: const Duration(milliseconds: 420),
              dy: 46,
              child: _myRank(s, pad))),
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
              child: Text(_initialLine(p),
                  style: TextStyle(fontSize: size * 0.4, color: _ink)))
          : Image.asset(
              AvatarResolver.portraitFor(id)!,
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
              errorBuilder: (_, __, ___) => Center(
                  child: Text(_initialLine(p),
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
                    errorBuilder: (_, __, ___) => _clamp(Text('$rank',
                        style: const TextStyle(
                            fontFamily: 'Cinzel',
                            fontSize: 34,
                            color: Color(0xFFE8C77B),
                            fontWeight: FontWeight.w700))))
                : _clamp(Text('$rank',
                    style: const TextStyle(
                        fontFamily: 'Cinzel',
                        fontSize: 34,
                        color: Color(0xFFE8C77B),
                        fontWeight: FontWeight.w700))),
          ),
          const SizedBox(height: 6),
          Text(_nameLine(p),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  color: _ink, fontWeight: FontWeight.w800, fontSize: 15)),
          // Two lines and clamped: at 100% "Thunder-god monk" was already
          // ellipsised in a podium column, and a role line is content.
          _clamp(Text(_roleLine(p),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: _dim, fontSize: 11))),
          Text(_m1(p),
              style: const TextStyle(
                  color: _gold, fontSize: 12.5, fontWeight: FontWeight.w800)),
          Text(_m2(p), style: const TextStyle(color: _dim, fontSize: 11)),
          Text(_countryLine(p),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: _ink, fontSize: 11)),
        ]),
      );

  Widget _row(ArenaPlayer p, int rank) {
    // Above 1.3 the four columns cannot hold a name, a role and two figures:
    // the row squeezed the name to one letter per line and painted outside
    // its own box. Stacked, nothing is in a column that cannot hold it.
    final big = MediaQuery.textScalerOf(context).scale(1.0) > 1.3;
    final numeral = SizedBox(
        width: 36,
        child: _clamp(Text(
            '$rank',
            textAlign: TextAlign.center,
            style: const TextStyle(
                fontFamily: 'Cinzel', fontSize: 20, color: _ink))));
    final avatar = _avatar(p, 46);
    final name = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(_nameLine(p),
              style: const TextStyle(
                  color: _ink, fontWeight: FontWeight.w800, fontSize: 15)),
          Text(_countryLine(p),
              style: const TextStyle(color: _dim, fontSize: 11)),
        ]);
    final figures = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _clamp(Text(_m1(p),
              style: const TextStyle(
                  color: _ink, fontWeight: FontWeight.w700, fontSize: 13))),
          _clamp(Text(_m2(p),
              style: const TextStyle(color: _gold, fontSize: 10.5))),
        ]);
    final role = Text(_roleLine(p),
        style: const TextStyle(color: _dim, fontSize: 11));
    return GestureDetector(
        onTap: () => _profile(p, rank),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: _line))),
          child: big
              ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    numeral,
                    avatar,
                    const SizedBox(width: 10),
                    Expanded(child: name),
                  ]),
                  const SizedBox(height: 6),
                  role,
                  const SizedBox(height: 4),
                  figures,
                ])
              : Row(children: [
                  numeral,
                  avatar,
                  const SizedBox(width: 10),
                  Expanded(child: name),
                  Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        role,
                        Text(_m1(p),
                            style: const TextStyle(
                                color: _ink, fontWeight: FontWeight.w700, fontSize: 13)),
                        Text(_m2(p),
                            style: const TextStyle(color: _gold, fontSize: 10.5)),
                      ]),
                ]),
        ),
      );
  }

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
        child: Builder(builder: (context) {
          final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
          final rankCol = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(l10n.arenaMyRank,
                    style: const TextStyle(color: _gold, fontSize: 11, fontWeight: FontWeight.w700)),
                // Counts up the board from the bottom to the player's place.
                TweenAnimationBuilder<double>(
                  key: ValueKey('myrank-${_tab.name}-$_char'),
                  tween: Tween<double>(
                      begin: s.total.toDouble(), end: s.myRank.toDouble()),
                  duration: const Duration(milliseconds: 900),
                  curve: Curves.easeOutCubic,
                  // The rank figure is display type, not reading text: it
                  // clamps at 1.3 while the labels around it stay at 2.0.
                  builder: (_, v, __) => _clamp(Text('${v.round()}',
                      style: const TextStyle(
                          fontFamily: 'Cinzel', fontSize: 28, color: _ink))),
                ),
              ]);
          final nameCol = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_nameLine(me),
                    style: const TextStyle(
                        color: _ink, fontWeight: FontWeight.w800, fontSize: 15)),
                // The country line is one item: it may take two lines at large
                // text, it may not become one letter per line.
                Text(_countryLine(me),
                    style: const TextStyle(color: _dim, fontSize: 11)),
              ]);
          final statsCol = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_roleLine(me),
                    style: const TextStyle(color: _dim, fontSize: 11)),
                Text(_m1(me),
                    style: const TextStyle(
                        color: _ink, fontWeight: FontWeight.w700, fontSize: 13)),
                Text(_m2(me),
                    style: const TextStyle(color: _gold, fontSize: 10.5)),
              ]);
          // Four columns cannot hold content text at 200%: the name column was
          // squeezed to one letter per line ("Y/o/u", "Un/ite/d"). At large
          // text the card stacks instead of squeezing.
          if (MediaQuery.textScalerOf(context).scale(1.0) > 1.3) {
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              rankCol,
              const SizedBox(height: 10),
              Row(children: [
                _avatar(me, 50),
                const SizedBox(width: 10),
                Expanded(child: nameCol),
              ]),
              const SizedBox(height: 8),
              statsCol,
            ]);
          }
          return Row(children: [
            rankCol,
            const SizedBox(width: 14),
            _avatar(me, 50),
            const SizedBox(width: 10),
            Expanded(child: nameCol),
            statsCol,
          ]);
        }),
    );
  }

  /// The interface's words for a leaderboard row.
  ///
  /// The payload carries a name, a character id and an ISO country code, and
  /// nothing else: the three words this row used to hardcode - "You", "Viewer"
  /// and the English country map - are the app's, so they come from the
  /// interface language. Only the strings change here; the row's layout, its
  /// spacing and its order are untouched.
  AppLocalizations get _l10n =>
      AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'));

  /// "You" is the interface's word, not the payload's name.
  String _nameLine(ArenaPlayer p) => p.isMe ? _l10n.arenaYou : p.name;

  /// The avatar's letter comes from whatever name the row shows.
  String _initialLine(ArenaPlayer p) =>
      _nameLine(p).isEmpty ? '?' : _nameLine(p)[0];

  /// The character's tagline, or the interface's word for a player with none.
  String _roleLine(ArenaPlayer p) => p.characterTitle ?? _l10n.arenaViewer;

  /// The app can name a country only in English, so a Chinese row shows the
  /// flag and no name rather than an English one. The empty string keeps the
  /// line's box, so the row's geometry does not change with the language.
  String _countryLine(ArenaPlayer p) =>
      p.countryNameFor(_l10n.localeName) ?? '';

  void _profile(ArenaPlayer p, int rank) {
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    ArenaSound.instance.select();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      // isScrollControlled + a scroll view + SafeArea (defect 123). As a plain
      // Column in a sheet capped at 9/16 of the screen, this content ran 24px
      // over at 320 and clipped the stat row; at 200% text it had nowhere to go.
      // With the sheet free to grow, the child still lays out at its own height,
      // so the 412 layout is what it was.
      isScrollControlled: true,
      builder: (_) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        decoration: BoxDecoration(
            color: _panel,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Align(
            alignment: Alignment.centerRight,
            child: IconButton(
              key: const Key('arena_sheet_close'),
              tooltip: l10n.paywallClose,
              icon: const Icon(Icons.close_rounded, color: _ink),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
          _avatar(p, 92),
          const SizedBox(height: 10),
          Text(_nameLine(p),
              style: const TextStyle(
                  fontFamily: 'Cinzel', fontSize: 24, color: _ink, fontWeight: FontWeight.w700)),
          Text(_roleLine(p), style: TextStyle(color: AppTheme.bronzeDim)),
          const SizedBox(height: 10),
          Text(_countryLine(p), style: const TextStyle(color: _ink)),
          const SizedBox(height: 12),
            Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              _stat(l10n.arenaStatRank, '$rank'),
              _stat(l10n.arenaStatLevel, '${p.level}'),
              _stat(l10n.arenaStatBond, '${p.bond}'),
            ]),
          ]),
        ),
        ),
      ),
    );
  }

  Widget _stat(String l, String v) => Column(children: [
        Text(v,
            style: const TextStyle(
                fontFamily: 'Cinzel', fontSize: 24, color: _ink, fontWeight: FontWeight.w700)),
        Text(l, style: TextStyle(color: AppTheme.bronzeDim, fontSize: 11)),
      ]);
}
