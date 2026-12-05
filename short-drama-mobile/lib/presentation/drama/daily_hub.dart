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

  @override
  Widget build(BuildContext context) {
    if (!AppConfigService.instance.expDailyHub) return const SizedBox.shrink();
    final now = DateTime.now();
    final names = [for (final g in _genres) g.name];
    final qg = questGenre(now, names);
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
        Text(zt('每日一签  Daily stick', 'Daily stick'),
            style: TextStyle(
                color: gold, fontWeight: FontWeight.w700, fontSize: 15)),
        const SizedBox(height: 8),
        if (!_drawn)
          FilledButton(
              key: const Key('fortune_draw'),
              // The label wraps at large text and the button grows with it.
              // Disabled, the default foreground is a dark grey on the card's
              // dark fill, so the label all but disappears; keep it readable.
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 48),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                disabledBackgroundColor: Colors.white.withValues(alpha: 0.12),
                disabledForegroundColor: Colors.white70,
              ),
              onPressed: _all.isEmpty ? null : _draw,
              child: Text(zt('抽签', 'Draw today\'s stick'),
                  textAlign: TextAlign.center, softWrap: true))
        else if (_fortune != null) ...[
          Row(children: [
            Image.asset('assets/art/charm_${DateTime.now().day % 8}.webp',
                key: const Key('fortune_charm'),
                height: 44,
                errorBuilder: (_, __, ___) => const SizedBox(width: 44)),
            const SizedBox(width: 10),
            Expanded(
                child: Text('${_fortune!.level}  ${_fortune!.text}',
                    key: const Key('fortune_text'),
                    style: const TextStyle(color: Colors.white, fontSize: 14))),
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
            zt('角色推荐  Pick for me', 'Pick for me'),
            textAlign: TextAlign.center,
            softWrap: true,
            maxLines: 2,
          ),
        ),
        if (_featured != null) ...[
          const Divider(height: 22),
          Text(zt('今日精选  Featured today', 'Featured today'),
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
          Text(zt('本周任务  Weekly quest', 'Weekly quest'),
              style: TextStyle(
                  color: gold, fontWeight: FontWeight.w700, fontSize: 15)),
          const SizedBox(height: 6),
          Text(
              (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).dailyQuestFinish(qg, _qn) +
                  (_classic(context) ? '' : (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).dailyQuestXpBonus),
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
            child: Text(zt('品味测试  Which world suits you? (5 questions)',
                'Which world suits you? (5 questions)')),
          ),
        Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).dailyPeakHour(peak, peak + 1),
            key: const Key('peak_text'),
            style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
      ]),
    );
  }
}
