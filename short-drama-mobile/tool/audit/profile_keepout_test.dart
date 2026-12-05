// ignore_for_file: invalid_use_of_visible_for_testing_member
// Profile keep-out (audit item 8, the Profile half).
//
// The audit's frame showed a poster bubble resting on the first three
// achievement rows at x120-190, y265-340. This mounts the real Profile page at
// 320 and asks the keep-out registry what it knows: which tab is current, and
// what rectangles a bubble must avoid. A page that registers nothing lets a
// bubble land anywhere; one big rectangle covering the audit's band refuses it.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart' as pv;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/drama/profile_content.dart';
import 'package:drama_now/providers/app/locale_provider.dart';
import 'package:drama_now/providers/app/theme_provider.dart';
import 'package:drama_now/providers/app/user_provider.dart';
import 'package:drama_now/services/accessory_service.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/services/api/mock_api.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:drama_now/widgets/bubble_keepout.dart';
import 'package:drama_now/core/zt.dart';
import '../../test/support/audit_shot.dart';

Future<void> _loadFonts() async {
  const families = <String, List<String>>{
    'Inter': [
      'assets/fonts/Inter-Regular.ttf',
      'assets/fonts/Inter-Medium.ttf',
      'assets/fonts/Inter-SemiBold.ttf',
      'assets/fonts/Inter-Bold.ttf',
      'assets/fonts/Inter-ExtraBold.ttf',
    ],
    'MaterialIcons': [
      '/home/sandbox/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'
    ],
    'Roboto': [
      '/home/sandbox/flutter/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf'
    ],
  };
  for (final e in families.entries) {
    final loader = FontLoader(e.key);
    for (final p in e.value) {
      try {
        final bytes = File(p).readAsBytesSync();
        loader.addFont(Future.value(ByteData.view(bytes.buffer)));
      } catch (_) {}
    }
    await loader.load();
  }
}

Widget _wrap(Widget child) {
  final base = AppTheme.darkTheme;
  return ProviderScope(
    child: pv.MultiProvider(
      providers: [
        pv.ChangeNotifierProvider(create: (_) => ThemeProvider()),
        pv.ChangeNotifierProvider(create: (_) => UserProvider()),
        pv.ChangeNotifierProvider(create: (_) => LocaleProvider()),
        pv.ChangeNotifierProvider(create: (_) => CharacterService()),
        pv.ChangeNotifierProvider(create: (_) => AccessoryService()),
      ],
      child: Sizer(
        builder: (context, _, __) => MaterialApp(
          debugShowCheckedModeBanner: false,
          locale: const Locale('en'),
          supportedLocales: const [Locale('en'), Locale('zh')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: base.copyWith(
            textTheme: base.textTheme
                .apply(fontFamily: 'Inter', fontFamilyFallback: ['NotoSansSC']),
          ),
          home: child,
        ),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await _loadFonts();
    await MockApi.instance.ensureLoaded();
  });

  testWidgets('profile_keepout_320', (tester) async {
    ZT.code = 'en';
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_wrap(const ProfileContent()));
    for (var pass = 0; pass < 4; pass++) {
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pump(const Duration(milliseconds: 200));
    }

    print('PROFILE currentTab=${BubbleKeepOut.currentTab}');
    final zones = BubbleKeepOut.zones;
    print('PROFILE zones=${zones.length}');
    for (final z in zones) {
      print('PROFILE zone x${z.left.toStringAsFixed(1)}..${z.right.toStringAsFixed(1)} '
          'y${z.top.toStringAsFixed(1)}..${z.bottom.toStringAsFixed(1)} '
          '(${z.width.toStringAsFixed(1)}x${z.height.toStringAsFixed(1)})');
    }
    // The band the audit measured the bubble resting in on Profile.
    const band = Rect.fromLTRB(120, 265, 190, 340);
    print('PROFILE auditBand hits=${BubbleKeepOut.hits(band, pad: 0)}');
    final card = find.byKey(const Key('viewer_badges_card'));
    if (card.evaluate().isNotEmpty) {
      final b = card.evaluate().first.renderObject;
      if (b is RenderBox && b.hasSize) {
        final r = b.localToGlobal(Offset.zero) & b.size;
        print('PROFILE badgesCard x${r.left.toStringAsFixed(1)}..${r.right.toStringAsFixed(1)} '
            'y${r.top.toStringAsFixed(1)}..${r.bottom.toStringAsFixed(1)}');
      }
    }
    print('PROFILE exception=${tester.takeException()}');
    await writeAuditFrame(tester, '/tmp/audit/profile_keepout_320.png');
    await tester.pumpWidget(const SizedBox.shrink());
  }, timeout: const Timeout(Duration(seconds: 120)));
}
