import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/presentation/drama/widgets/series_poster_card.dart';

Future<void> _font(String family, String path) async {
  final l = FontLoader(family)
    ..addFont(Future.value(ByteData.sublistView(File(path).readAsBytesSync())));
  await l.load();
}

void main() {
  testWidgets('poster preview with real fonts', (t) async {
    if (Platform.environment['PREVIEW'] == null) return;
    await _font('InterReal', 'assets/fonts/Inter-Bold.ttf');
    await _font('EmojiReal', Platform.environment['EMOJI_FONT']!);
    await _font('CjkReal', Platform.environment['CJK_FONT']!);
    await _font('MaterialIcons', Platform.environment['ICON_FONT']!);
    t.view.physicalSize = const Size(1300, 760);
    t.view.devicePixelRatio = 4;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    SeriesModel s(int n) => SeriesModel.fromJson({
          'id': 'series-lib-$n',
          'slug': '$n',
          'title': ['岁岁安安，人间清欢', '厨神系统，催我开沙县黑店', '饭馆通古今'][n % 3],
          'coverImageUrl': 'asset:assets/posters/p${n.toString().padLeft(4, '0')}.jpg',
          'totalEpisodes': [93, 64, 120][n % 3],
          'isNew': n != 2,
          'isHot': n == 2,
          'genreName': 'Romance',
        });
    await t.pumpWidget(Sizer(
        builder: (c, o, d) => MaterialApp(
              theme: ThemeData(
                brightness: Brightness.dark,
                fontFamily: 'InterReal',
                textTheme: ThemeData(brightness: Brightness.dark).textTheme.apply(
                    fontFamily: 'InterReal',
                    fontFamilyFallback: const ['EmojiReal', 'CjkReal']),
              ),
              home: DefaultTextStyle(
                style: const TextStyle(
                    fontFamily: 'InterReal',
                    fontFamilyFallback: ['EmojiReal', 'CjkReal']),
                child: Scaffold(
                  backgroundColor: const Color(0xFF0E0F14),
                  body: RepaintBoundary(
                    key: key,
                    child: Container(
                      color: const Color(0xFF0E0F14),
                      padding: const EdgeInsets.all(12),
                      child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final n in [1, 2, 3])
                              SeriesPosterCard(series: s(n), width: 100),
                          ]),
                    ),
                  ),
                ),
              ),
            )));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
    await t.pump(const Duration(milliseconds: 300));
    await t.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 4);
      final d = await img.toByteData(format: ui.ImageByteFormat.png);
      File('/tmp/poster_preview.png').writeAsBytesSync(d!.buffer.asUint8List());
    });
  });
}
