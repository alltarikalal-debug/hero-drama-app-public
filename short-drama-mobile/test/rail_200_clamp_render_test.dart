// The player rail at 200% text on a 320 phone: the label is clamped at 1.3
// instead of disappearing, and the icon keeps scaling.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/drama/widgets/player/player_rail_button.dart';

import 'support/render_fonts.dart';

Future<void> _shot(WidgetTester t, GlobalKey k, String path) async {
  await t.runAsync(() async {
    final b = k.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 2);
    final d = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(d!.buffer.asUint8List());
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => loadRenderFonts());

  testWidgets('rail 320 at 2.0', (t) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    final l10n = lookupAppLocalizations(const Locale('en'));
    final items = <(IconData, String)>[
      (Icons.favorite_border_rounded, '1.2k'),
      (Icons.chat_bubble_outline_rounded, '86'),
      (Icons.list_rounded, l10n.detailEpisodes),
      (Icons.closed_caption_rounded, l10n.playerSubtitlesRail),
      (Icons.share_rounded, l10n.rewardShare),
      (Icons.settings_rounded, l10n.settings),
      (Icons.skip_next_rounded, l10n.playerNext),
    ];
    final k = GlobalKey();
    await t.pumpWidget(Sizer(
      builder: (_, __, ___) => MediaQuery(
        data: const MediaQueryData(
          size: Size(320, 640),
          textScaler: TextScaler.linear(2.0),
        ),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          // The rail's label names no family, so it inherits the theme's; the
          // test environment has no platform font to fall back to.
          theme: ThemeData(
            useMaterial3: true,
            fontFamily: 'Inter',
            fontFamilyFallback: const ['Noto Sans SC'],
          ),
          home: Scaffold(
            backgroundColor: Colors.black,
            body: RepaintBoundary(
              key: k,
              child: Container(
                color: Colors.black,
                child: Stack(
                children: [
                  Positioned(
                    right: 3.w,
                    bottom: 14.h,
                    child: Column(
                      children: [
                        for (var i = 0; i < items.length; i++) ...[
                          if (i > 0) SizedBox(height: 1.1.h),
                          PlayerRailButton(
                            icon: items[i].$1,
                            label: items[i].$2,
                            color: Colors.white,
                            iconSize: 22,
                            circleFraction: 11.5,
                            onTap: () {},
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
                ),
              ),
            ),
          ),
        ),
      ),
    ));
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    for (final e in t.allRenderObjects.whereType<RenderParagraph>()) {
      final txt = e.text.toPlainText();
      final box = e.localToGlobal(Offset.zero) & e.size;
      print('RAIL2 "$txt" w=${box.width.toStringAsFixed(1)} '
          'h=${box.height.toStringAsFixed(1)} '
          'fs=${e.text.style?.fontSize} '
          'x${box.left.toStringAsFixed(1)}..${box.right.toStringAsFixed(1)} '
          'exceeded=${e.didExceedMaxLines}');
    }
    print('RAIL2 exception=${t.takeException()}');
    await _shot(t, k, '/tmp/rail_320_200_clamped.png');
  }, timeout: const Timeout(Duration(seconds: 120)));
}
