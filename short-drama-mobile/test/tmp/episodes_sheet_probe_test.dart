// ignore_for_file: avoid_print
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:drama_now/core/zt.dart';
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/models/drama/episode_model.dart';
import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/presentation/drama/episode_player_screen.dart';
import 'package:drama_now/providers/app/locale_provider.dart';
import 'package:drama_now/providers/app/theme_provider.dart';
import 'package:drama_now/providers/app/user_provider.dart';
import 'package:drama_now/services/accessory_service.dart';
import 'package:drama_now/services/api/mock_api.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import '../support/render_fonts.dart';

class _FakeVideo extends VideoPlayerPlatform {
  final _ctl = <int, StreamController<VideoEvent>>{};
  int _n = 0;
  int _make() {
    final id = ++_n;
    final c = StreamController<VideoEvent>();
    _ctl[id] = c;
    scheduleMicrotask(() => c.add(VideoEvent(
        eventType: VideoEventType.initialized,
        duration: const Duration(seconds: 75),
        size: const Size(720, 1280))));
    return id;
  }

  @override
  Future<void> init() async {}
  @override
  Future<int?> create(DataSource d) async => _make();
  @override
  Future<int?> createWithOptions(VideoCreationOptions o) async => _make();
  @override
  Stream<VideoEvent> videoEventsFor(int id) => _ctl[id]!.stream;
  @override
  Future<void> dispose(int id) async {}
  @override
  Future<void> setLooping(int id, bool l) async {}
  @override
  Future<void> play(int id) async {}
  @override
  Future<void> pause(int id) async {}
  @override
  Future<void> setVolume(int id, double v) async {}
  @override
  Future<void> seekTo(int id, Duration p) async {}
  @override
  Future<void> setPlaybackSpeed(int id, double s) async {}
  @override
  Future<Duration> getPosition(int id) async => Duration.zero;
  @override
  Widget buildView(int id) => const SizedBox();
  @override
  Widget buildViewWithOptions(VideoViewOptions o) => const SizedBox();
  @override
  Future<void> setMixWithOthers(bool m) async {}
}

EpisodeModel _ep(int n, {required bool free}) => EpisodeModel.fromJson({
      'id': 's-ep$n',
      'seriesId': 's',
      'episodeNumber': n,
      'title': 'Episode $n',
      'isFree': free,
      'coinCost': free ? 0 : 400,
      'isUnlocked': free,
    });

Future<void> shot(WidgetTester t, GlobalKey k, String path) async {
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
  await t.pump(const Duration(milliseconds: 40));
  await t.runAsync(() async {
    final b = k.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 1);
    final d = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(d!.buffer.asUint8List());
  });
}

String audit(WidgetTester t, Size size, List<String> errors) {
  final clipped = <String>[];
  final off = <String>[];
  for (final e in find.byType(RichText).evaluate()) {
    final p = e.renderObject as RenderParagraph?;
    if (p == null) continue;
    final txt = p.text.toPlainText();
    if (txt.trim().isEmpty) continue;
    if (p.didExceedMaxLines) {
      clipped.add('"${txt.length > 30 ? '${txt.substring(0, 30)}...' : txt}"');
    }
    final r = p.localToGlobal(Offset.zero) & p.size;
    if (r.right > size.width + 0.5 ||
        r.bottom > size.height + 0.5 ||
        r.left < -0.5 ||
        r.top < -0.5) {
      var node = p.parent;
      final chain = <String>[];
      while (node != null && chain.length < 6) {
        chain.add('${node.runtimeType}');
        node = node.parent;
      }
      off.add('"${txt.length > 20 ? '${txt.substring(0, 20)}...' : txt}"'
          ' @${r.left.toStringAsFixed(0)},${r.top.toStringAsFixed(0)}'
          ' ${r.width.toStringAsFixed(0)}x${r.height.toStringAsFixed(0)}'
          ' via ${chain.join('>')}');
    }
  }
  final ov = errors.where((e) => e.contains('overflowed')).map((e) {
    final m =
        RegExp(r'overflowed by ([0-9.]+) pixels on the ([a-z]+)').firstMatch(e);
    final f = RegExp(r'([a-z_]+\.dart:[0-9]+:[0-9]+)').firstMatch(e);
    return '${m?.group(1) ?? '?'}px ${m?.group(2) ?? '?'} @${f?.group(1) ?? '?'}';
  }).toSet().join(' | ');
  final other = errors.where((e) => !e.contains('overflowed')).toList();
  if (other.isNotEmpty) {
    final flat = other.first.replaceAll(RegExp(r'\s+'), ' ');
    print('  ERR ${flat.length > 900 ? flat.substring(0, 900) : flat}');
  }
  return 'ov=${ov.isEmpty ? '-' : ov}'
      ' clip=${clipped.length}${clipped.isEmpty ? '' : ' ${clipped.take(2).join(';')}'}'
      ' off=${off.length}${off.isEmpty ? '' : ' ${off.take(3).join(';')}'}'
      ' other=${other.length}';
}

/// Every tappable on screen, with its rect, so a collision or an off-screen
/// control shows up as numbers rather than a hunch.
void tappables(WidgetTester t, Size size, String label) {
  final out = <String>[];
  final seen = <String>{};
  for (final e in find.byType(GestureDetector).evaluate()) {
    final b = e.renderObject as RenderBox?;
    if (b == null) continue;
    final r = b.localToGlobal(Offset.zero) & b.size;
    if (r.width < 8 || r.height < 8) continue;
    if (r.width >= size.width - 1 && r.height >= size.height - 1) continue;
    final key = '${r.left.round()},${r.top.round()}';
    if (!seen.add(key)) continue;
    out.add('$key ${r.width.round()}x${r.height.round()}'
        '${r.bottom > size.height + 0.5 || r.right > size.width + 0.5 ? ' OFF' : ''}');
  }
  print('  TAP $label n=${out.length} ${out.take(24).join(' | ')}');
}


void dumpText(WidgetTester t, Size size, String label) {
  for (final e in find.byType(RichText).evaluate()) {
    final p = e.renderObject as RenderParagraph?;
    if (p == null) continue;
    final txt = p.text.toPlainText();
    if (txt.trim().isEmpty) continue;
    final r = p.localToGlobal(Offset.zero) & p.size;
    print('TXT [$label] "${txt.replaceAll('\n', '\\n')}" @${r.left.toStringAsFixed(0)},${r.top.toStringAsFixed(0)} ${r.width.toStringAsFixed(1)}x${r.height.toStringAsFixed(1)}');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await loadRenderFonts();
    VideoPlayerPlatform.instance = _FakeVideo();
    await MockApi.instance.ensureLoaded();
  });
  // The tutorial is one-time: seen, so the chrome underneath is what renders.
  setUp(() =>
      SharedPreferences.setMockInitialValues({'player_tutorial_seen': true}));

  const cases = <String, List<Object>>{
    '320x568 100 en': [Size(320, 568), 1.0, 'en'],
    '320x568 200 en': [Size(320, 568), 2.0, 'en'],
    '320x568 200 zh': [Size(320, 568), 2.0, 'zh'],
    '360x640 200 en': [Size(360, 640), 2.0, 'en'],
  };

  for (final entry in cases.entries) {
    testWidgets('q ${entry.key}', (t) async {
      final size = entry.value[0] as Size;
      final scale = entry.value[1] as double;
      final code = entry.value[2] as String;
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.reset);
      ZT.code = code;
      final k = GlobalKey();
      final errors = <String>[];
      late CharacterService chars;
      await t.runAsync(() async {
        chars = CharacterService();
        await chars.ready;
      });
      final prev = FlutterError.onError;
      FlutterError.onError = (d) => errors.add(d.toString());
      await t.pumpWidget(ProviderScope(
        child: MultiProvider(
          providers: [
            ChangeNotifierProvider<CharacterService>.value(value: chars),
            ChangeNotifierProvider(create: (_) => ThemeProvider()),
            ChangeNotifierProvider(create: (_) => UserProvider()),
            ChangeNotifierProvider(create: (_) => LocaleProvider()),
            ChangeNotifierProvider(create: (_) => AccessoryService()),
          ],
          child: RepaintBoundary(
            key: k,
            child: Sizer(
              builder: (_, __, ___) => MediaQuery(
                data: MediaQueryData(
                  size: size,
                  textScaler: TextScaler.linear(scale),
                ),
                child: MaterialApp(
                  theme: AppTheme.darkTheme,
                  darkTheme: AppTheme.darkTheme,
                  themeMode: ThemeMode.dark,
                  locale: Locale(code),
                  localizationsDelegates: const [
                    AppLocalizations.delegate,
                    GlobalMaterialLocalizations.delegate,
                    GlobalWidgetsLocalizations.delegate,
                    GlobalCupertinoLocalizations.delegate,
                  ],
                  supportedLocales: AppLocalizations.supportedLocales,
                  builder: (context, child) {
                    ZT.sync(context);
                    return child!;
                  },
                  home: Scaffold(
                    body: EpisodePlayerScreen(
                      series: SeriesModel(
                          id: 's',
                          slug: 's',
                          title: 'The Alpha Heir Returns',
                          coverImageUrl: 'https://x.test/a.jpg'),
                      episodes: [
                        _ep(1, free: true),
                        _ep(2, free: false),
                        _ep(3, free: false),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ));
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 120));
      }
      if (find.byKey(const Key('player_action_rail')).evaluate().isEmpty) {
        await t.tapAt(t.getCenter(find.byType(Scaffold)));
        for (var i = 0; i < 4; i++) {
          await t.pump(const Duration(milliseconds: 120));
        }
      }
      final tag = entry.key.replaceAll(' ', '_').replaceAll('.', '');
      print('Q ${entry.key} chrome ${audit(t, size, errors)}');
      tappables(t, size, 'chrome');
      await shot(t, k, '${Directory.current.path}/test/tmp/q_${tag}_chrome.png');

      // The three sheets the player opens, one per state.
      for (final sheet in const [
        ['episodes', Icons.list_rounded],
      ]) {
        final f = find.byIcon(sheet[1] as IconData);
        if (f.evaluate().isEmpty) {
          print('Q ${entry.key} ${sheet[0]}=no-button');
          continue;
        }
        await t.tap(f.first, warnIfMissed: false);
        for (var i = 0; i < 6; i++) {
          await t.pump(const Duration(milliseconds: 150));
        }
        print('Q ${entry.key} ${sheet[0]} ${audit(t, size, errors)}');
        dumpText(t, size, '${entry.key} ${sheet[0]}');
        await shot(t, k,
            '${Directory.current.path}/test/tmp/q_${tag}_${sheet[0]}.png');
        // Close it again so the next sheet opens from the chrome.
        await t.tapAt(Offset(size.width / 2, 24));
        for (var i = 0; i < 5; i++) {
          await t.pump(const Duration(milliseconds: 150));
        }
        if (find.byKey(const Key('player_action_rail')).evaluate().isEmpty) {
          await t.tapAt(t.getCenter(find.byType(Scaffold)));
          for (var i = 0; i < 4; i++) {
            await t.pump(const Duration(milliseconds: 120));
          }
        }
      }

      FlutterError.onError = prev;
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 30));
    });
  }
}
