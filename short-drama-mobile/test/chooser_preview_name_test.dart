// Item 95: the chooser card printed the companion's name twice once the card
// went into its preview state.
//
// character_choice_screen.dart:94-100 starts a 900 ms dwell timer after the
// card settles and then sets _previewIndex; peek (:214) swaps the card's art
// for WorldMini (:358), which painted its own 18 px glowing name, while the
// card's own title at :466 kept rendering at 22 px. A viewer reached the
// doubled name by resting on a card for a second, tapping it, or holding it.
//
// A test that mounts this screen and counts immediately sees the resting card,
// where only the title exists, and would pass both before and after the fix.
// So every case here advances past the dwell first, and asserts that WorldMini
// is actually mounted: if the dwell ever stops firing, this test fails instead
// of quietly measuring the wrong state.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'package:drama_now/core/zt.dart';
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/character/character_choice_screen.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:drama_now/widgets/world_entry.dart';

import 'support/render_fonts.dart';

Future<void> _mount(WidgetTester t, Size size, String lang) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues({});
  late CharacterService svc;
  await t.runAsync(() async {
    svc = CharacterService();
    await svc.ready;
  });
  ZT.code = lang;
  await t.pumpWidget(ChangeNotifierProvider<CharacterService>.value(
    value: svc,
    child: Sizer(
      builder: (_, __, ___) => MediaQuery(
        data: MediaQueryData(size: size, textScaler: TextScaler.linear(1.0)),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          locale: Locale(lang),
          supportedLocales: const [Locale('en'), Locale('zh')],
          theme: AppTheme.darkTheme,
          home: const CharacterChoiceScreen(),
        ),
      ),
    ),
  ));
  ZT.code = lang;
  // 12 x 120 ms = 1440 ms of card time: past the 900 ms dwell that mounts the
  // live miniature. Nothing here counts a node before this point.
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 120));
  }
  t.takeException();
}

List<Text> _named(WidgetTester t, String name) => find
    .byType(Text)
    .evaluate()
    .map((e) => e.widget as Text)
    .where((tx) => tx.data == name)
    .toList();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => loadRenderFonts());

  testWidgets('warm', (t) async {
    await _mount(t, const Size(320, 640), 'en');
  });

  // The Chinese card is where the defect was visible: kCnName only answers for
  // the zh locale, so in English the mini's label is an empty string and the
  // doubled name was a Chinese-only sight. Both are checked, because a fix that
  // only removes the empty node would leave the visible one in place.
  for (final c in const [
    (320.0, 640.0, 'zh', '雷霆'),
    (412.0, 892.0, 'zh', '雷霆'),
    (320.0, 640.0, 'en', 'Thunder'),
    (412.0, 892.0, 'en', 'Thunder'),
  ]) {
    final w = c.$1, h = c.$2, lang = c.$3, name = c.$4;
    final tag = '${w.toInt()}x${h.toInt()} $lang';
    testWidgets('previewed card shows one name - $tag', (t) async {
      await _mount(t, Size(w, h), lang);

      // The guard: the preview state is the state that carries the defect. If
      // the card never previews, this measurement is worthless, not green.
      expect(find.byType(WorldMini), findsOneWidget,
          reason: 'the card never reached its preview state, so this test did '
              'not measure the state it exists for');

      final nodes = _named(t, name);
      expect(nodes.length, 1,
          reason: 'the previewed card must carry the name once; found '
              '${nodes.length}');
      // The surviving label is the card's own title, not the mini's overlay:
      // 22 px, no glow. The glow treatment stays with the label that survives,
      // and the label that survives here is the one with no glow.
      expect(nodes.single.style?.fontSize, 22.0);
      expect(nodes.single.style?.shadows, isNull);
    });
  }

  // The Classic card's preview state mounts WorldMini(character: null), which
  // resolves id to 'classic': its centre prints 经典 at 44 and, with the label
  // on, its bottom printed 经典 again at 18 with a glow. The card also prints
  // 经典模式 below the art, so the mini's own label is the second 经典 in one
  // card. Same defect, same treatment, reached by scrolling to that card.
  for (final lang in const ['zh', 'en']) {
    testWidgets('the Classic mini carries one label - $lang', (t) async {
      // The mini's label comes from the tree now, not from ZT.code, so this
      // cell has to give it a tree: the same locale and delegates the app
      // mounts. With no delegates the label falls back to English and the zh
      // half of this cell would measure a string the phone never shows.
      await t.pumpWidget(MaterialApp(
        locale: Locale(lang),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(
          body: SizedBox(
            width: 280,
            height: 200,
            child: WorldMini(character: null, showName: false),
          ),
        ),
      ));
      for (var i = 0; i < 4; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      final labels = find
          .byType(Text)
          .evaluate()
          .map((e) => e.widget as Text)
          .where((tx) => tx.data == (lang == 'zh' ? '经典' : 'Classic'))
          .toList();
      expect(labels.length, 1,
          reason: 'the Classic mini must paint its name once; found '
              '${labels.length}');
    });
  }
}
