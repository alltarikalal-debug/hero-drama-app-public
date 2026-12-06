import '../../core/zt.dart';
import 'package:flutter/material.dart';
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
int _weekNo(DateTime d) => d.difference(DateTime(d.year, 1, 1)).inDays ~/ 7;

/// Weekly quest progress, stored on the device.
class QuestStore {
  static Future<int> progress(DateTime now) async {
    final p = await SharedPreferences.getInstance();
    return p.getString('quest_week') == '${now.year}-${_weekNo(now)}'
        ? (p.getInt('quest_n') ?? 0)
        : 0;
  }

  /// Call when a series is finished. Returns true when this finish completed the quest.
  static Future<bool> onSeriesFinished(
      String? genreName, List<String> genres, DateTime now) async {
    if (genreName == null || genres.isEmpty) return false;
    if (questGenre(now, genres) != genreName) return false;
    final p = await SharedPreferences.getInstance();
    final wk = '${now.year}-${_weekNo(now)}';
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
    if (!mounted) return;
    final drawn = p.getString('fortune_day') == _dayStr(now);
    setState(() {
      _genres = g;
      _all = s;
      _qn = qn;
      _drawn = drawn;
      if (drawn) _reveal(now);
    });
  }

  void _reveal(DateTime now) {
    final f = fortuneFor(now, [for (final x in _all) x.id.toString()]);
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

  /// The genre name as the interface can say it: the payload's own Chinese
  /// name when the interface is Chinese and the catalogue has one.
  String _genreLabel(String name) {
    final l10n = AppLocalizations.of(context) ??
        lookupAppLocalizations(const Locale('en'));
    if (l10n.localeName != 'zh') return name;
    for (final g in _genres) {
      if (g.name == name) return g.nameZh ?? g.name;
    }
    return name;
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
    final now = DateTime.now();
    final names = [for (final g in _genres) g.name];
    final qg = questGenre(now, names);
    // The quest line is Chinese copy wrapped around a genre name the payload
    // owns: the catalogue carries the Chinese twin of every genre it knows, so
    // a Chinese build reads 复仇 where the English payload says "Revenge". A
    // genre with no Chinese twin keeps its own name - that is the payload's
    // word, not one to invent.
    final qgLabel = _genreLabel(qg);
    final peak =
        peakHourFor(now, override: AppConfigService.instance.expPeakHour);
    final gold = const Color(0xFFE8C65A);
    return Container(
      key: const Key('daily_hub'),
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: Colors.black.withValues(alpha: 0.28),
        border: Border.all(color: gold.withValues(alpha: 0.5)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(zt('每日一签', 'Daily fortune'),
            style: TextStyle(
                color: gold, fontWeight: FontWeight.w700, fontSize: 15)),
        const SizedBox(height: 8),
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
              child: Text(zt('抽签', 'Draw today\'s fortune')))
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
                          style: const TextStyle(
                              color: Colors.white, fontSize: 14)),
                    ])),
          ]),
          if (_series != null)
            TextButton(
              style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFFF5D98A)),
              onPressed: () => DramaNav.openSeries(context, _series!),
              child: Text(zt('今日推荐  ${_series!.title}  >',
                  'Today\'s pick  ${_series!.title}  >')),
            ),
        ],
        // Bare gold text did not read as tappable (audit 12): it sat in a column
        // of headings and looked like one more line of copy. The outline and the
        // sparkle glyph make the affordance visible without shouting over the
        // section titles above it.
        OutlinedButton.icon(
          key: const Key('char_rec_open'),
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFFF5D98A),
            side: const BorderSide(color: Color(0x80F5D98A)),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          ),
          icon: const Icon(Icons.auto_awesome, size: 18),
          onPressed: () => showCharacterRecommendation(context),
          label: Text(
            zt('帮我选', 'Pick for me'),
            textAlign: TextAlign.center,
            softWrap: true,
            maxLines: 2,
          ),
        ),
        if (_featured != null) ...[
          const Divider(height: 22),
          Text(zt('今日精选', 'Featured today'),
              style: TextStyle(
                  color: gold, fontWeight: FontWeight.w700, fontSize: 15)),
          TextButton(
            key: const Key('featured_open'),
            style:
                TextButton.styleFrom(foregroundColor: const Color(0xFFF5D98A)),
            onPressed: () => DramaNav.openSeries(context, _featured!),
            child: Text('${_featured!.title}  >'),
          ),
        ],
        if (qg.isNotEmpty) ...[
          const Divider(height: 22),
          Text(zt('本周任务', 'Weekly quest'),
              style: TextStyle(
                  color: gold, fontWeight: FontWeight.w700, fontSize: 15)),
          const SizedBox(height: 6),
          Text(
              // 147: at 320 the count "(0/3)" was left alone on the second
              // line. A non-breaking space in front of it keeps it with the
              // word before it, so the break lands earlier in the sentence.
              _questLine(context, qgLabel).replaceFirst(
                  ' ($_qn/3)', '\u00A0($_qn/3)'),
              key: const Key('quest_text'),
              softWrap: true,
              style: const TextStyle(color: Colors.white, fontSize: 13)),
          const SizedBox(height: 6),
          LinearProgressIndicator(
              value: (_qn / 3).clamp(0, 1).toDouble(),
              color: gold,
              backgroundColor: Colors.white12),
        ],
        const Divider(height: 22),
        // The taste quiz is how a viewer picks a world: a Worlds-layer entry,
        // so Classic does not show it.
        if (!_classic(context))
          TextButton(
            key: const Key('quiz_open'),
            style:
                TextButton.styleFrom(foregroundColor: const Color(0xFFF5D98A)),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => const TasteQuizScreen())),
            child: Text(zt('品味测试：哪个世界适合你？（5 个问题）',
                'Which world suits you? (5 questions)')),
          ),
        Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).dailyPeakHour(peak, peak + 1),
            key: const Key('peak_text'),
            style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
      ]),
    );
  }
}
