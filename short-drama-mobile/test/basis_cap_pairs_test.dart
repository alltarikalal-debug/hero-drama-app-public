// Before/after pairs for the 480 basis cap, at 800x1280.
//
// Each screen is rendered twice - DesignScale.enabled off and on - inside the
// app's own sizing wiring: a Sizer builder that calls DesignScale.apply() and a
// MaterialApp builder that calls DesignScale.scope(), exactly as main.dart does.
// What the pair shows is therefore the real basis, the real scope and the real
// screen widget, with the same providers main() installs.
//
// Two things are deliberately absent, and the pairs are only about layout so
// neither changes a measurement: the splash screen (its bootstrap wants a live
// Firebase app and a temp directory, which a widget test has neither of) and the
// decorative overlay layers (weather, poster bubbles, music button).
//
// Writes /tmp/shots/cap-<off|on>-<screen>.png and prints one line per render:
// text runs on screen, the box they occupy, that box as a fraction of the frame,
// and the sizer basis actually in force. "Emptier" then has a number behind it.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'package:drama_now/core/design_scale.dart';
import 'package:drama_now/presentation/app_lock/app_lock_screen.dart';
import 'package:drama_now/presentation/main_tabs/main_tabs.dart';
import 'package:drama_now/presentation/snake/snake_screen.dart';
import 'package:drama_now/presentation/trial/trial_screen.dart';
import 'package:drama_now/providers/app/locale_provider.dart';
import 'package:drama_now/providers/app/theme_provider.dart';
import 'package:drama_now/providers/app/user_provider.dart';
import 'package:drama_now/services/accessory_service.dart';
import 'package:drama_now/services/character/character_service.dart';

final _key = GlobalKey();

Size _frame = const Size(800, 1280);

Widget _wiring(Widget home) {
  return RepaintBoundary(
    key: _key,
    child: Sizer(builder: (context, orientation, screenType) {
      DesignScale.apply();
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        home: home,
        builder: (context, child) {
          return DesignScale.scope(
            context,
            MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(1.0)),
              child: child!,
            ),
          );
        },
      );
    }),
  );
}

Future<void> _boot(WidgetTester t, Widget home, {required bool cap}) async {
  DesignScale.enabled = cap;
  t.view.physicalSize = _frame;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(ProviderScope(
    child: MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => UserProvider()),
        ChangeNotifierProvider(create: (_) => LocaleProvider()),
        ChangeNotifierProvider(create: (_) => CharacterService()),
        ChangeNotifierProvider(create: (_) => AccessoryService()),
      ],
      child: _wiring(home),
    ),
  ));
  for (var i = 0; i < 8; i++) {
    await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)));
    await t.pump(const Duration(milliseconds: 60));
  }
}

Rect? _ink(WidgetTester t) {
  Rect? union;
  for (final e in find.byType(Text).evaluate()) {
    final ro = e.renderObject;
    if (ro is! RenderBox || !ro.hasSize || !ro.attached) continue;
    // Only what is inside the frame counts: a horizontally scrolling shelf
    // keeps its offscreen children laid out, and counting those would make the
    // ink fraction meaningless.
    final r = (ro.localToGlobal(Offset.zero) & ro.size)
        .intersect(Offset.zero & _frame);
    if (r.width <= 0 || r.height <= 0) continue;
    union = union == null ? r : union.expandToInclude(r);
  }
  return union;
}

Future<void> _capture(WidgetTester t, String name, {required bool cap}) async {
  final state = cap ? 'on' : 'off';
  final texts = find.byType(Text).evaluate().length;
  final ink = _ink(t);
  final frac =
      ink == null ? 0.0 : (ink.width * ink.height) / (_frame.width * _frame.height);
  // ignore: avoid_print
  print('PAIR $name cap=$state texts=$texts '
      'ink=${ink == null ? "none" : "${ink.width.toStringAsFixed(1)}x${ink.height.toStringAsFixed(1)}"} '
      'inkFrac=${(frac * 100).toStringAsFixed(1)}% '
      'basis=${SizerUtil.width.toStringAsFixed(0)}x${SizerUtil.height.toStringAsFixed(0)}');
  await t.runAsync(() async {
    final b = _key.currentContext?.findRenderObject();
    if (b is! RenderRepaintBoundary) return;
    final img = await b.toImage(pixelRatio: 1);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    Directory('/tmp/shots').createSync(recursive: true);
    File('/tmp/shots/cap-$state-$name.png')
        .writeAsBytesSync(data!.buffer.asUint8List());
  });
}

// Not yet in the set: home. MainTabs arms Timer.periodic(5s) for the ad slot
// and a five-minute app-open timer (main_tabs.dart:172 and :229), so the test
// binding fails it with "A Timer is still pending even after the widget tree was
// disposed" no matter what the render shows. The fix is either a test-only
// switch on those timers, the way SnakeScreen.animate already works, or
// rendering the home tab body instead of the shell. Neither is a layout
// question, so home is left out rather than faked.
//
// Also not yet in the set: series detail and episode player. Both take models
// (SeriesDetailScreen(seriesId, initial), EpisodePlayerScreen(series, episodes))
// and the harness needs a fixture for them.

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SnakeScreen.animate = false;
    // No AudioService in this harness: it opens a just_audio player on
    // construction, and the platform channel behind it does not exist in a
    // widget test, so it throws after the render and tells us nothing about
    // layout. None of the four screens plays audio.
  });

  tearDown(() => DesignScale.enabled = false);

  final screens = <String, Widget>{
    // 'home': const MainTabs(),  // see the note below

    'paywall': const TrialScreen(),
    'snake': const SnakeScreen(isTabActive: false),
    'applock': const AppLockScreen(),
  };

  // The app-lock row measures the same width at both bases, so it is fixed
  // size rather than basis-driven. A fixed row is fine in a 480 column and too
  // wide on the smallest phone, which no 800 frame can show. These render it at
  // the two phone widths and print the same measurement.
  for (final phone in const [Size(320, 693), Size(412, 915)]) {
    testWidgets('applock at ${phone.width.toInt()}', (t) async {
      _frame = phone;
      await _boot(t, const AppLockScreen(), cap: false);
      await _capture(t, 'applock-${phone.width.toInt()}', cap: false);
    });
  }

  for (final cap in [false, true]) {
    for (final e in screens.entries) {
      testWidgets('pair: ${e.key} cap=${cap ? "on" : "off"}', (t) async {
        await _boot(t, e.value, cap: cap);
        await _capture(t, e.key, cap: cap);
      });
    }
  }
}
