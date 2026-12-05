// Paywall fallback render + measurement (audit item 45).
//
// Mounts the real paywall screen with no store account, which is the state
// every user of this build sees, and reports where each control landed and how
// tall it is. A hierarchy problem is not visible in a rect list, but a control
// under 48dp, a legal line split across two rows, or a row that overflows is.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/pricing/revenuecat_paywall_view.dart';
import 'package:drama_now/theme/app_theme.dart';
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

Widget _wrap(Widget child, Locale locale) => MaterialApp(
      locale: locale,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en'), Locale('zh')],
      theme: AppTheme.darkTheme,
      home: child,
    );

Rect? _rect(WidgetTester tester, Finder f) {
  final els = f.evaluate();
  if (els.isEmpty) return null;
  final b = els.first.renderObject;
  if (b is! RenderBox || !b.hasSize || !b.attached) return null;
  return b.localToGlobal(Offset.zero) & b.size;
}

Future<void> _run(WidgetTester tester, String tag, double w, double h,
    {Locale locale = const Locale('en')}) async {
  ZT.code = locale.languageCode;
  tester.view.physicalSize = Size(w, h);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(_wrap(
      RevenueCatPaywallView(onDismiss: () {}, onPurchaseComplete: () {}),
      locale));
  // The store call fails in a test (no plugin), which is exactly the fallback.
  for (var pass = 0; pass < 6; pass++) {
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 150));
    });
    await tester.pump(const Duration(milliseconds: 200));
  }

  print('PAYWALL $tag screen=${w.toInt()}x${h.toInt()}');
  for (final label in [
    'Continue to the app',
    'Retry',
    'Close',
    'Terms of Use',
    'Privacy Policy',
  ]) {
    final f = find.text(label);
    final r = _rect(tester, f);
    print('PAYWALL $tag "$label" n=${f.evaluate().length} '
        '${r == null ? 'none' : 'x${r.left.toStringAsFixed(1)} y${r.top.toStringAsFixed(1)} ${r.width.toStringAsFixed(1)}x${r.height.toStringAsFixed(1)}'}');
    if (r != null) {
      // The tappable box is the ancestor button, not the label.
      final btn = find.ancestor(of: f, matching: find.byWidgetPredicate((w) =>
          w is FilledButton || w is OutlinedButton || w is TextButton));
      final br = _rect(tester, btn);
      print('PAYWALL $tag "$label" target '
          '${br == null ? 'none' : 'x${br.left.toStringAsFixed(1)} y${br.top.toStringAsFixed(1)} ${br.width.toStringAsFixed(1)}x${br.height.toStringAsFixed(1)}'}');
    }
  }
  for (final el in find.byType(RichText).evaluate()) {
    final para = el.renderObject as RenderParagraph;
    if (!para.hasSize || !para.attached) continue;
    final text = para.text.toPlainText().replaceAll('\n', ' ');
    if (text.trim().isEmpty) continue;
    final o = para.localToGlobal(Offset.zero);
    print('PAYWALL $tag para "$text" '
        'x${o.dx.toStringAsFixed(1)} y${o.dy.toStringAsFixed(1)} '
        '${para.size.width.toStringAsFixed(1)}x${para.size.height.toStringAsFixed(1)}');
  }
  final ex = tester.takeException();
  print('PAYWALL $tag exception=${ex == null ? 'none' : ex.runtimeType}');
  await writeAuditFrame(tester, '/tmp/audit/paywall_${tag}.png');
  await tester.pumpWidget(const SizedBox.shrink());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await _loadFonts();
  });

  testWidgets('paywall_320_en', (tester) async {
    await _run(tester, '320_en', 320, 640);
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('paywall_412_en', (tester) async {
    await _run(tester, '412_en', 412, 824);
  }, timeout: const Timeout(Duration(seconds: 120)));
}
