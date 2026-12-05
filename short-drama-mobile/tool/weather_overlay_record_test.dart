// This is a developer tool that happens to be written as a widget test: it is
// run by hand with `flutter test tool/weather_overlay_record_test.dart`. Outside
// test/ the analyzer treats it as production code, so the two members that are
// only legal in a test are ignored here, by name and with this reason.
// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:drama_now/services/accessory_service.dart';
import 'package:drama_now/services/character/character_expression.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/services/media/weather_service.dart';
import 'package:drama_now/presentation/character/widgets/character_companion.dart';
import 'package:drama_now/presentation/weather/widgets/weather_overlay.dart';

final _key = GlobalKey();
const _fps = 24;

class _Scene extends StatelessWidget {
  const _Scene({required this.secs, required this.kind, required this.catalogue, required this.segLen});
  final double secs, segLen;
  final WxKind kind;
  final bool catalogue;

  @override
  Widget build(BuildContext context) {
    final env = (secs / 0.6).clamp(0.0, 1.0) * ((segLen - secs) / 0.8).clamp(0.0, 1.0);
    Widget body;
    if (catalogue) {
      body = Column(children: [
        Container(height: 56, color: const Color(0xFF14161C), alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: const Text('Discover', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700))),
        Expanded(
          child: GridView.count(
            crossAxisCount: 3, childAspectRatio: 0.62, mainAxisSpacing: 8, crossAxisSpacing: 8,
            padding: const EdgeInsets.all(10), physics: const NeverScrollableScrollPhysics(),
            children: [for (var i = 1; i <= 15; i++)
              ClipRRect(borderRadius: BorderRadius.circular(8),
                child: Image.asset('assets/posters/p${i.toString().padLeft(4, '0')}.jpg', fit: BoxFit.cover))],
          ),
        ),
      ]);
    } else {
      body = Column(children: [
        Expanded(child: Image.asset('assets/posters/p0007.jpg', fit: BoxFit.cover, width: double.infinity)),
        const Padding(padding: EdgeInsets.all(12),
          child: CharacterBanner(pose: 'greeting', title: 'Huo Ling', message: 'Watch with me tonight?')),
        const SizedBox(height: 24),
      ]);
    }
    return Stack(children: [
      Positioned.fill(child: ColoredBox(color: const Color(0xFF0E0F14), child: body)),
      Positioned.fill(child: IgnorePointer(child: CustomPaint(
        painter: WeatherOverlayPainter(kind: kind, secs: secs, env: env, seed: 7,
            tint: weatherTintFor('huoling'))))),
    ]);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('record overlay frames', (t) async {
    SharedPreferences.setMockInitialValues({});
    CharacterExpression.instance.resetForTest();
    t.view.physicalSize = const Size(360, 780);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final cs = CharacterService();
    await cs.ready;
    await cs.choose('huoling');
    final segs = <(WxKind, bool, double)>[
      (WxKind.clouds, true, 4), (WxKind.rain, true, 4),
      (WxKind.clouds, false, 3), (WxKind.storm, false, 5),
    ];
    Directory('/tmp/wxframes').createSync(recursive: true);
    var n = 0;
    final notifier = ValueNotifier<int>(0);
    var cur = 0; var secs = 0.0;
    await t.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<CharacterService>.value(value: cs),
        ChangeNotifierProvider<AccessoryService>(create: (_) => AccessoryService()),
      ],
      child: MaterialApp(debugShowCheckedModeBanner: false, home: Scaffold(
        body: RepaintBoundary(key: _key, child: ValueListenableBuilder<int>(
          valueListenable: notifier,
          builder: (_, __, ___) => _Scene(secs: secs, kind: segs[cur].$1, catalogue: segs[cur].$2, segLen: segs[cur].$3)))),
      ),
    ));
    await t.runAsync(() async {
      for (final ctx in [t.element(find.byType(Scaffold))]) {
        for (var i = 1; i <= 15; i++) {
          await precacheImage(AssetImage('assets/posters/p${i.toString().padLeft(4, '0')}.jpg'), ctx);
        }
        await precacheImage(const AssetImage('assets/posters/p0007.jpg'), ctx);
      }
    });
    for (cur = 0; cur < segs.length; cur++) {
      final frames = (segs[cur].$3 * _fps).round();
      for (var f = 0; f < frames; f++) {
        secs = f / _fps;
        notifier.value++;
        await t.pump(const Duration(milliseconds: 16));
        if (f == 0) await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
        await t.runAsync(() async {
          final b = _key.currentContext!.findRenderObject() as RenderRepaintBoundary;
          final img = await b.toImage(pixelRatio: 1.5);
          final d = await img.toByteData(format: ui.ImageByteFormat.png);
          File('/tmp/wxframes/f${(n++).toString().padLeft(4, '0')}.png').writeAsBytesSync(d!.buffer.asUint8List());
        });
      }
    }
  }, skip: Platform.environment['WX_RECORD'] == null, timeout: const Timeout(Duration(minutes: 10)));
}
