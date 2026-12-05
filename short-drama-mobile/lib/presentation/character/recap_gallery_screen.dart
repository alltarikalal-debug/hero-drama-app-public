import '../../core/zt.dart';
import 'package:flutter/material.dart';

import '../../models/drama/series_model.dart';
import '../../services/drama/drama_service.dart';
import '../../services/recommend.dart';
import '../../widgets/gold_seal.dart';
import '../../widgets/tile_image.dart';
import '../../theme/app_theme.dart';
import '../../theme/world_theme.dart';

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
      _emo = recapEmotions([for (final s in all) RecItem(s.id.toString(), s.genreName)], fin);
      _ready = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: _cw(const Color(0xFF1B1410), AppTheme.backgroundDarkBlue),
        appBar: AppBar(
          backgroundColor: _cw(const Color(0xFF1B1410), AppTheme.backgroundDarkBlue),
          foregroundColor: Colors.white,
          title: Text(zt('回顾 · 画廊', 'Recap · Gallery')),
          bottom: TabBar(indicatorColor: Color(0xFFE8C65A), tabs: [Tab(text: zt('无剧透回顾', 'Spoiler-free recap')), Tab(text: zt('名场面画廊', 'Scene gallery'))]),
        ),
        body: !_ready
            ? const Center(child: CircularProgressIndicator(color: Color(0xFFE8C65A)))
            : TabBarView(children: [_recap(), _gallery()]),
      ),
    );
  }

  Widget _recap() => ListView(padding: const EdgeInsets.all(20), children: [
        Text(recapLine(_emo, _seals), key: const Key('recap_line'), style: const TextStyle(color: Colors.white, fontSize: 16)),
        const SizedBox(height: 16),
        Wrap(spacing: 10, runSpacing: 10, children: [
          for (final e in _emo)
            Chip(
              backgroundColor: const Color(0xFFB3261E),
              label: Text('${e.$1} × ${e.$2}', style: const TextStyle(color: Colors.white)),
            ),
        ]),
        const SizedBox(height: 16),
        Text(zt('只记录心情，不剧透剧情。', 'Moods only, no spoilers.'), style: TextStyle(color: Colors.white54, fontSize: 12)),
      ]);

  Widget _gallery() => _done.isEmpty
      ? Center(child: Text(zt('看完一部剧，海报会收进画廊', 'Finish a drama and its poster joins the gallery'), key: Key('gallery_empty'), style: TextStyle(color: Colors.white70)))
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
