import '../../theme/app_theme.dart';
import '../../theme/typography.dart';import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../l10n/app_localizations.dart';
import '../../models/drama/genre_model.dart';
import '../../models/drama/series_model.dart';
import '../../services/app_config_service.dart';
import '../../services/character/character_service.dart';
import 'package:provider/provider.dart' as prov;
import '../../services/drama/drama_service.dart';
import '../../services/engagement.dart';
import '../../services/level_service.dart';
import 'drama_navigation.dart';
import 'taste_quiz.dart';
import 'widgets/char_recommend.dart';

String _dayStr(DateTime d) => '${d.year}-${d.month}-${d.day}';

/// Progress on the week's quest, stored on the device.
class QuestStore {
  static const _kPickWeek = 'quest_pick_week';
  static const _kPickId = 'quest_pick_id';

  static Future<int> progress(DateTime now) async {
    final p = await SharedPreferences.getInstance();
    return p.getString('quest_week') == questWeekKey(now)
        ? (p.getInt('quest_n') ?? 0)
        : 0;
  }

  /// The genre ids the quest may point at: the genres that actually have a
  /// tagged series, read from the catalogue's own facets.
  ///
  /// This is why a quest is never impossible. A genre row with nothing behind it
  /// - and the catalogue has one, Mafia, with zero series - used to come up in
  /// the rotation and leave the viewer with a bar that could not fill.
  static Future<List<String>> fillableGenreIds() async {
    final facets = await DramaService.instance.fetchCatalogueFacets();
    final list = facets.valueOrNull;
    return [for (final g in list?.genres ?? const <GenreModel>[]) g.id];
  }

  /// The genre this week's quest points at, or null when nothing is fillable.
  ///
  /// Fixed once per week and then held, so the target cannot move under a viewer
  /// mid-week (engagement.dart, [questGenreForWeek]). One place decides it, so
  /// the hub that shows the quest and the player that counts a finish always
  /// agree.
  static Future<String?> target(DateTime now) async {
    final p = await SharedPreferences.getInstance();
    final wk = questWeekKey(now);
    final storedWeek = p.getString(_kPickWeek);
    final storedId = p.getString(_kPickId);
    // Held for the week: no catalogue call, and no chance of the target moving
    // under a viewer who is half way through it.
    if (storedWeek == wk && storedId != null && storedId.isNotEmpty) {
      return storedId;
    }
    final ids = await fillableGenreIds();
    final pick = questGenreForWeek(day: now, fillableIds: ids);
    if (pick == null) return null;
    await p.setString(_kPickWeek, wk);
    await p.setString(_kPickId, pick);
    return pick;
  }

  /// Call when a series is finished. Returns true when this finish completed the quest.
  ///
  /// [genreId] is the catalogue's genre id, not its name. A quest keyed by name
  /// stops matching the moment a genre row is renamed or deleted, and nothing
  /// tells the viewer: the bar simply never fills. An id is what the series row
  /// and the genre row already share.
  static Future<bool> onSeriesFinished(String? genreId, DateTime now) async {
    if (genreId == null || genreId.isEmpty) return false;
    if (await target(now) != genreId) return false;
    final p = await SharedPreferences.getInstance();
    final wk = questWeekKey(now);
    var n = p.getString('quest_week') == wk ? (p.getInt('quest_n') ?? 0) : 0;
    if (n >= 3) return false;
    n++;
    await p.setString('quest_week', wk);
    await p.setInt('quest_n', n);
    if (n == 3) {
      await LevelService().recordBonusXp(60, dailyCap: 200);
      return true;
    }
    return false;
  }
}

/// Daily hub on the Rewards tab: fortune stick, weekly quest, peak hour.
/// True when the app is in Classic; a screen without the character service
/// (tests, previews) counts as a world screen.
bool _classic(BuildContext context) {
  try {
    return prov.Provider.of<CharacterService>(context, listen: true).isClassic;
  } catch (_) {
    return false;
  }
}

class DailyHubCard extends StatefulWidget {
  const DailyHubCard({super.key});
  @override
  State<DailyHubCard> createState() => _DailyHubCardState();
}

class _DailyHubCardState extends State<DailyHubCard> {
  bool _drawn = false;
  Fortune? _fortune;
  SeriesModel? _series;
  SeriesModel? get _featured {
    final id = AppConfigService.instance.expFeaturedSeriesId;
    if (id == null) return null;
    return _all.where((x) => x.id.toString() == id.toString()).firstOrNull;
  }

  List<GenreModel> _genres = [];
  List<SeriesModel> _all = [];
  int _qn = 0;

  /// The genre this week's quest points at, or null when none can fill it.
  String? _questGenreId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    final now = DateTime.now();
    List<GenreModel> g = [];
    List<SeriesModel> s = [];
    try {
      g = (await DramaService.instance.fetchGenres()).requireValue;
      s = (await DramaService.instance.fetchForYou(limit: 30)).requireValue;
    } catch (_) {}
    final qn = await QuestStore.progress(now);
    final questId = await QuestStore.target(now);
    if (!mounted) return;
    final drawn = p.getString('fortune_day') == _dayStr(now);
    setState(() {
      _genres = g;
      _all = s;
      _qn = qn;
      _questGenreId = questId;
      _drawn = drawn;
      if (drawn) _reveal(now);
    });
  }

  void _reveal(DateTime now) {
    final f = fortuneFor(now, [for (final x in _all) x.id.toString()],
        localeName: mounted ? Localizations.localeOf(context).languageCode : null);
    _fortune = f;
    _series = _all.where((x) => x.id.toString() == f.seriesId).firstOrNull;
  }

  Future<void> _draw() async {
    final now = DateTime.now();
    (await SharedPreferences.getInstance())
        .setString('fortune_day', _dayStr(now));
    if (!mounted) return;
    setState(() {
      _drawn = true;
      _reveal(now);
    });
  }

  /// The week's genre, said the way the interface says it.
  ///
  /// The quest is keyed by genre id, so the label is looked up from the same
  /// rows the id came from - the catalogue's Chinese name when the interface is
  /// Chinese and the row has one, its own English name otherwise.
  String _genreLabel(String genreId) {
    final l10n = AppLocalizations.of(context) ??
        lookupAppLocalizations(const Locale('en'));
    for (final g in _genres) {
      if (g.id == genreId) return g.label(l10n.localeName == 'zh');
    }
    // Unreachable: the id came out of this same list. A blank beat in the line
    // is still better than an id printed at the viewer.
    return '';
  }

  String _questLine(BuildContext context, String genre) {
    final l10n =
        AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'));
    return l10n.dailyQuestFinish(genre, _qn) +
        (_classic(context) ? '' : l10n.dailyQuestXpBonus);
  }

  @override
  Widget build(BuildContext context) {
    if (!AppConfigService.instance.expDailyHub) return const SizedBox.shrink();
    final l10n =
        AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'));
    final now = DateTime.now();
    // The week's genre, resolved once per week by QuestStore (fillable genres
    // only, held for the week). Null means nothing in the catalogue can fill a
    // quest today, so the line is not drawn at all rather than frozen at 0/3.
    final qgId = _questGenreId;
    // The quest line is Chinese copy wrapped around a genre name the payload
    // owns: the catalogue carries the Chinese twin of every genre it knows, so
    // a Chinese build reads 复仇 where the English payload says "Revenge". A
    // genre with no Chinese twin keeps its own name - that is the payload's
    // word, not one to invent.
    final qgLabel = qgId == null ? '' : _genreLabel(qgId);
    final peak =
        peakHourFor(now, override: AppConfigService.instance.expPeakHour);
    // Chic: one metal (brass) for accents, bone for headings.
    const gold = AppTheme.brass;
    return Container(
      key: const Key('daily_hub'),
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        color: Colors.transparent,
        border: Border.all(color: AppTheme.hairlineOn(context), width: 1),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(l10n.dailyHubFortune,
            style: AppType.display(
                fontSize: 21,
                color: Theme.of(context).brightness == Brightness.dark
                    ? AppTheme.bone
                    : AppTheme.textPrimaryLight,
                height: 1.15)),        const SizedBox(height: 8),
        if (!_drawn)
          FilledButton(
              key: const Key('fortune_draw'),
              // 148: the draw button was a bare FilledButton and took the
              // theme's primary red inside a card that is gold throughout.
              // It wears the card's gold now, with dark ink for contrast.
              style: FilledButton.styleFrom(
                backgroundColor: gold,
                foregroundColor: Colors.black87,
              ),
              onPressed: _all.isEmpty ? null : _draw,
              child: Text(l10n.dailyHubDraw))
        else if (_fortune != null) ...[
          Row(children: [
            Image.asset('assets/art/charm_${DateTime.now().day % 8}.webp',
                key: const Key('fortune_charm'),
                height: 44,
                errorBuilder: (_, __, ___) => const SizedBox(width: 44)),
            const SizedBox(width: 10),
            Expanded(
                // 147: the grade ran into the sentence with two spaces
                // ("Fair fortune  Take it slow"), so it read as the first
                // words of the reading. Grade on its own line, in gold.
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_fortune!.level,
                          key: const Key('fortune_grade'),
                          style: TextStyle(
                              color: gold,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4)),
                      const SizedBox(height: 3),
                      Text(_fortune!.text,
                          key: const Key('fortune_text'),
                          // Light mode: bone on cream is invisible. Ink in
                          // light, bone in dark - the same rule as the rest of
                          // the chic pass.
                          style: TextStyle(
                              color: Theme.of(context).brightness ==
                                      Brightness.dark
                                  ? AppTheme.bone
                                  : AppTheme.textPrimaryLight,
                              fontSize: 14)),
                    ])),
          ]),
          if (_series != null)
            TextButton(
              style: TextButton.styleFrom(
                  foregroundColor: AppTheme.brassOn(context)),
              onPressed: () => DramaNav.openSeries(context, _series!),
              child: Text(l10n.dailyHubTodaysPick(_series!.title)),
            ),
        ],
        // Bare gold text did not read as tappable (audit 12): it sat in a column
        // of headings and looked like one more line of copy. The outline and the
        // sparkle glyph make the affordance visible without shouting over the
        // section titles above it.
        OutlinedButton.icon(
          key: const Key('char_rec_open'),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppTheme.brassOn(context),
            side: BorderSide(color: AppTheme.hairlineOn(context)),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusPoster)),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          ),
          icon: const Icon(Icons.auto_awesome, size: 18),          onPressed: () => showCharacterRecommendation(context),
          label: Text(
            l10n.dailyHubPickForMe,
            textAlign: TextAlign.center,
            softWrap: true,
            maxLines: 2,
          ),
        ),
        if (_featured != null) ...[
          const Divider(height: 22),
          Text(l10n.dailyHubFeaturedToday,
              style: AppType.display(
                  fontSize: 21,
                  color: Theme.of(context).brightness == Brightness.dark
                      ? AppTheme.bone
                      : AppTheme.textPrimaryLight,
                  height: 1.15)),          TextButton(
            key: const Key('featured_open'),
            style:
                TextButton.styleFrom(foregroundColor: AppTheme.brassOn(context)),
            onPressed: () => DramaNav.openSeries(context, _featured!),
            child: Text('${_featured!.title}  >'),
          ),
        ],
        if (qgLabel.isNotEmpty) ...[
          const Divider(height: 22),
          Text(l10n.dailyHubWeeklyQuest,
              style: AppType.display(
                  fontSize: 21,
                  color: Theme.of(context).brightness == Brightness.dark
                      ? AppTheme.bone
                      : AppTheme.textPrimaryLight,
                  height: 1.15)),          const SizedBox(height: 6),
          Text(
              // 147: at 320 the count "(0/3)" was left alone on the second
              // line. A non-breaking space in front of it keeps it with the
              // word before it, so the break lands earlier in the sentence.
              _questLine(context, qgLabel).replaceFirst(
                  ' ($_qn/3)', '\u00A0($_qn/3)'),
              key: const Key('quest_text'),
              softWrap: true,
              style: TextStyle(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? AppTheme.bone
                      : AppTheme.textPrimaryLight,
                  fontSize: 13)),
          const SizedBox(height: 6),
          LinearProgressIndicator(
              value: (_qn / 3).clamp(0, 1).toDouble(),
              minHeight: 3,
              color: gold,
              backgroundColor:
                  Theme.of(context).brightness == Brightness.dark
                      ? AppTheme.hairline
                      : Colors.black12),
        ],
        const Divider(height: 22),
        // The taste quiz is how a viewer picks a world: a Worlds-layer entry,
        // so Classic does not show it.
        if (!_classic(context))
          TextButton(
            key: const Key('quiz_open'),
            style:
                TextButton.styleFrom(foregroundColor: AppTheme.brassOn(context)),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => const TasteQuizScreen())),
            child: Text(l10n.dailyHubQuiz),
          ),
        Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).dailyPeakHour(peak, peak + 1),
            key: const Key('peak_text'),
            style: TextStyle(
                color: Theme.of(context).brightness == Brightness.dark
                    ? AppTheme.dimText
                    : AppTheme.textSecondaryLight,
                fontSize: 12.5)),
      ]),
    );
  }
}
