import '../../l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../../models/drama/series_model.dart';
import '../../services/drama/drama_service.dart';
import '../../services/recommend.dart';
import '../../widgets/gold_seal.dart';
import '../../widgets/tile_image.dart';
import '../../theme/app_theme.dart';
import '../../widgets/strip_height.dart';
import '../../theme/world_theme.dart';
import '../../widgets/app_bar_title.dart';

Color _cw(Color classic, Color world) =>
    WorldTheme.accent == null ? classic : world;

/// Spoiler-free recap (emotion words only) and the moment gallery (posters of
/// the series you finished, images only). Local data, no network profile.
class RecapGalleryScreen extends StatefulWidget {
  const RecapGalleryScreen({super.key});
  @override
  State<RecapGalleryScreen> createState() => _RecapGalleryScreenState();
}

class _RecapGalleryScreenState extends State<RecapGalleryScreen> {
  List<SeriesModel> _done = [];
  List<(String, int)> _emo = [];
  int _seals = 0;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    List<SeriesModel> all = [];
    try {
      all =
          (await DramaService.instance.fetchForYou(limit: 60)).requireValue;
    } catch (_) {}
    final seals = await SealBook.all();
    final fin = seals.toSet();
    if (!mounted) return;
    setState(() {
      _seals = seals.length;
      _done = all.where((s) => fin.contains(s.id.toString())).toList();
      final lang = Localizations.localeOf(context).languageCode;
      _emo = recapEmotions(
          [for (final s in all) RecItem(s.id.toString(), s.genreName)], fin,
          localeName: lang);
      _ready = true;
    });
  }

  /// One line at 100%, two once the text scale needs them.
  double _tabHeight(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return stripHeightFor(
      context: context,
      design: 46,
      labelStyle: const TextStyle(fontSize: 14),
      lines: scale > 1.5 ? 2 : 1,
    );
  }

  /// The screen's own localizations: every string below is in this State.
  AppLocalizations get _l10n => AppLocalizations.of(context) ??
      lookupAppLocalizations(const Locale('en'));

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: _cw(const Color(0xFF1B1410), AppTheme.backgroundDarkBlue),
        appBar: AppBar(
            toolbarHeight: appBarTitleHeight(context),
          backgroundColor: _cw(const Color(0xFF1B1410), AppTheme.backgroundDarkBlue),
          foregroundColor: Colors.white,
          title: appBarTitle(context, Text(_l10n.recapTitle)),
          // D20: both tab labels were clipped mid-word with no ellipsis -
          // "Spoiler-fr" and "Scene gal", 244 dp of ink in a 128 dp box, and
          // the two overlapped. A Tab(text:) label gets one line and a fixed
          // height; at 200% each label needs two lines. The tabs now take the
          // height two lines need at the scale in force, floored at the 46 dp
          // they ship at, so the 100% layout does not move and the labels wrap
          // at word boundaries instead of being cut.
          bottom: TabBar(
            indicatorColor: const Color(0xFFE8C65A),
            // At 2.0x the two labels cannot share a 320 row: each gets 128.0
            // and "Spoiler-free recap" needs 243.9, which does not fit in two
            // lines either (measured: didExceedMaxLines true at maxLines 2).
            // Scrollable gives each label its natural width, and start
            // alignment keeps the second tab peeking at the edge so there is
            // something to swipe to. Below 1.5 the row is fixed as it was.
            isScrollable:
                MediaQuery.textScalerOf(context).scale(1.0) > 1.5,
            tabAlignment: MediaQuery.textScalerOf(context).scale(1.0) > 1.5
                ? TabAlignment.start
                : TabAlignment.fill,
            tabs: [
              Tab(
                height: _tabHeight(context),
                child: Text(_l10n.recapTabRecap,
                    textAlign: TextAlign.center, maxLines: 2),
              ),
              Tab(
                height: _tabHeight(context),
                child: Text(_l10n.recapTabGallery,
                    textAlign: TextAlign.center, maxLines: 2),
              ),
            ],
          ),
        ),
        body: !_ready
            ? const Center(child: CircularProgressIndicator(color: Color(0xFFE8C65A)))
            : TabBarView(children: [_recap(), _gallery()]),
      ),
    );
  }

  Widget _recap() => ListView(padding: const EdgeInsets.all(20), children: [
        Text(
            recapLine(_emo, _seals,
                localeName: Localizations.localeOf(context).languageCode),
            key: const Key('recap_line'),
            style: const TextStyle(color: Colors.white, fontSize: 16)),
        const SizedBox(height: 16),
        Wrap(spacing: 10, runSpacing: 10, children: [
          for (final e in _emo)
            Chip(
              backgroundColor: const Color(0xFFB3261E),
              label: Text('${e.$1} × ${e.$2}', style: const TextStyle(color: Colors.white)),
            ),
        ]),
        const SizedBox(height: 16),
        Text(_l10n.recapMoodsOnly,
            style: TextStyle(color: Colors.white54, fontSize: 12)),
      ]);

  Widget _gallery() => _done.isEmpty
      ? Center(
          child: Text(_l10n.recapGalleryEmpty,
              key: Key('gallery_empty'),
              style: TextStyle(color: Colors.white70)))
      : GridView.count(
          crossAxisCount: 3,
          padding: const EdgeInsets.all(12),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 3 / 4,
          children: [
            for (final s in _done)
              GestureDetector(
                onTap: () => showDialog<void>(
                  context: context,
                  builder: (_) => Dialog(
                    backgroundColor: Colors.black,
                    child: InteractiveViewer(
                      child: TileImage(imageUrl: s.posterUrl, style: TileImageStyle.cover, borderRadius: 8, fallbackIcon: Icons.movie_rounded, isDark: true),
                    ),
                  ),
                ),
                child: TileImage(imageUrl: s.posterUrl, style: TileImageStyle.cover, borderRadius: 8, fallbackIcon: Icons.movie_rounded, isDark: true),
              ),
          ],
        );
}
