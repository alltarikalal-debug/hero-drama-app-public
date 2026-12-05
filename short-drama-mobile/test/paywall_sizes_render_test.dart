// Paywall at 320x640, 412x640 and 320x568 with a 24dp bottom inset: the four
// tap targets, and the scroll that keeps Continue and the legal links
// reachable on the short viewport.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'package:drama_now/core/zt.dart';
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/pricing/custom_paywall_scaffold.dart';
import 'package:drama_now/theme/app_theme.dart';

import 'support/render_fonts.dart';

Map<String, dynamic> pkg({
  required String type,
  required double price,
  String period = 'P1Y',
}) =>
    {
      'identifier': 'pkg_$type',
      'packageType': type,
      'product': {
        'identifier': 'prod_$type',
        'description': 'desc',
        'title': 'title',
        'price': price,
        'priceString': '\$$price',
        'currencyCode': 'USD',
        'productCategory': 'SUBSCRIPTION',
        'subscriptionPeriod': period,
      },
      'presentedOfferingContext': {'offeringIdentifier': 'default'},
    };

Offering buildOffering() => Offering.fromJson({
      'identifier': 'default',
      'serverDescription': '',
      'metadata': <String, dynamic>{},
      'availablePackages': [
        pkg(type: 'ANNUAL', price: 49.99),
        pkg(type: 'MONTHLY', price: 12.99, period: 'P1M'),
        pkg(type: 'WEEKLY', price: 4.99, period: 'P1W'),
      ],
    });

Future<void> shot(WidgetTester t, GlobalKey k, String path) async {
  await t.runAsync(() async {
    final b = k.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 1);
    final d = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(d!.buffer.asUint8List());
  });
}

String rect(WidgetTester t, Key key) {
  final f = find.byKey(key);
  if (f.evaluate().isEmpty) return 'MISSING';
  final r = t.getRect(f);
  return 'x${r.left.toStringAsFixed(1)}..${r.right.toStringAsFixed(1)} '
      'y${r.top.toStringAsFixed(1)}..${r.bottom.toStringAsFixed(1)} '
      '(${r.width.toStringAsFixed(1)}x${r.height.toStringAsFixed(1)})';
}

Future<void> run(
  WidgetTester t, {
  required double w,
  required double h,
  required double inset,
  required String tag,
  bool scrollToBottom = false,
}) async {
  t.view.physicalSize = Size(w, h);
  t.view.devicePixelRatio = 1.0;
  SharedPreferences.setMockInitialValues({});
  final k = GlobalKey();
  await t.pumpWidget(Sizer(
    builder: (_, __, ___) => MediaQuery(
      data: MediaQueryData(
        size: Size(w, h),
        padding: EdgeInsets.only(bottom: inset),
        viewPadding: EdgeInsets.only(bottom: inset),
      ),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.darkTheme,
        locale: const Locale('en'),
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
        home: RepaintBoundary(
          key: k,
          child: CustomPaywallScaffold(
            offering: buildOffering(),
            onDismiss: () {},
            onPurchaseCompleted: (_, __) async {},
          ),
        ),
      ),
    ),
  ));
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 120));
  }
  // The close button fades in after 2s.
  await t.pump(const Duration(seconds: 3));
  await t.pump(const Duration(milliseconds: 400));
  print('PW $tag close   ${rect(t, const Key('paywall_close'))}');
  print('PW $tag help    ${rect(t, const Key('paywall_help'))}');
  print('PW $tag cont    ${rect(t, const Key('paywall_continue'))}');
  print('PW $tag terms   ${rect(t, const Key('paywall_terms'))}');
  print('PW $tag privacy ${rect(t, const Key('paywall_privacy'))}');
  print('PW $tag restore ${rect(t, const Key('paywall_restore'))}');
  final sc = t.state<ScrollableState>(find.byType(Scrollable).first);
  print('PW $tag scrollExtent=${sc.position.maxScrollExtent.toStringAsFixed(1)} '
      'viewport=${sc.position.viewportDimension.toStringAsFixed(1)}');
  print('PW $tag exception=${t.takeException()}');
  if (!scrollToBottom) {
    await shot(t, k, '/tmp/paywall_${tag}_top.png');
    return;
  }
  await t.drag(find.byType(SingleChildScrollView).first, const Offset(0, -400));
  for (var i = 0; i < 10; i++) {
    await t.pump(const Duration(milliseconds: 60));
  }
  final sc2 = t.state<ScrollableState>(find.byType(Scrollable).first);
  print('PW $tag scrolled pixels=${sc2.position.pixels.toStringAsFixed(1)}');
  print('PW $tag scrolled cont    ${rect(t, const Key('paywall_continue'))}');
  print('PW $tag scrolled restore ${rect(t, const Key('paywall_restore'))}');
  await shot(t, k, '/tmp/paywall_${tag}_bottom.png');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => loadRenderFonts());
  testWidgets('paywall_sizes', (t) async {
    // google_fonts resolves a family asynchronously on first use, so the first
    // measured frame would paint in a fallback face and measure wrong. Burn
    // that first use on a scratch tree.
    await t.pumpWidget(MaterialApp(
      theme: AppTheme.darkTheme,
      home: Scaffold(body: Text('warm', style: GoogleFonts.inter(fontSize: 10))),
    ));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    // First paint of the real tree, thrown away: the face resolves on first use.
    await run(t, w: 320, h: 640, inset: 24, tag: 'warm');
    await run(t, w: 320, h: 640, inset: 24, tag: '320x640');
    await run(t, w: 412, h: 640, inset: 24, tag: '412x640');
    await run(t, w: 320, h: 568, inset: 24, tag: '320x568');
    await run(
        t, w: 320, h: 568, inset: 24, tag: '320x568s', scrollToBottom: true);
    await run(t, w: 320, h: 520, inset: 24, tag: '320x520');
    await run(
        t, w: 320, h: 520, inset: 24, tag: '320x520s', scrollToBottom: true);
    await run(t, w: 320, h: 480, inset: 24, tag: '320x480');
    await run(
        t, w: 320, h: 480, inset: 24, tag: '320x480s', scrollToBottom: true);
  }, timeout: const Timeout(Duration(seconds: 240)));
}
