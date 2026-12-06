// The paywall's controls have to announce what they are.
//
// Three defects on one screen, all of them role and state rather than paint:
// Continue was a DecoratedBox with an InkWell and no button role; the three
// plan cards drew a radio and exposed neither the choice nor which one was
// chosen, so a reader got "Yearly | just $49.99/year | $0.96 | per week" and
// no way to tell it was one of three; and Restore Purchase, the control a user
// reaches for when a purchase did not land, was an 8.sp underlined line with
// 0.4.h of padding - a 17 px tall target at normal text.
//
// The assertions are on the role, the checked state and the target size, not
// on the labels: the labels were never missing.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/pricing/custom_paywall_scaffold.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:sizer/sizer.dart';

// This harness registers the weight-family names google_fonts asks for
// (Inter_regular, Inter_500 ... Inter_900) as well as the single Inter family,
// and so does every harness here that reports a position or a size: a harness
// with only Inter lays the text out in a fallback face at about 1.0 em advance,
// which reported a blank paywall and a phantom 472 px scroll extent in one
// night. The frames this file writes are real Inter for the same reason.
const _families = <String, List<String>>{
  'Inter': [
    'assets/fonts/Inter-Regular.ttf',
    'assets/fonts/Inter-Medium.ttf',
    'assets/fonts/Inter-SemiBold.ttf',
    'assets/fonts/Inter-Bold.ttf',
    'assets/fonts/Inter-Light.ttf',
    'assets/fonts/Inter-ExtraBold.ttf',
    'assets/fonts/Inter-Black.ttf',
  ],
  'Noto Sans SC': ['test/fixtures/fonts/CjkTestSubset.ttf'],
};

String? _variantOf(String path) {
  final file = path.split('/').last;
  final dash = file.indexOf('-');
  if (dash < 0) return null;
  const byFilePart = <String, String>{
    'Thin': '100',
    'ExtraLight': '200',
    'Light': '300',
    'Regular': 'regular',
    'Medium': '500',
    'SemiBold': '600',
    'Bold': '700',
    'ExtraBold': '800',
    'Black': '900',
  };
  return byFilePart[file.substring(dash + 1).replaceAll('.ttf', '')];
}

Future<void> _loadFonts() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  for (final family in _families.entries) {
    final loader = FontLoader(family.key);
    for (final path in family.value) {
      final file = File(path);
      if (!file.existsSync()) continue;
      loader.addFont(
          Future<ByteData>.value(ByteData.sublistView(file.readAsBytesSync())));
    }
    await loader.load();
  }
  for (final family in _families.entries) {
    for (final path in family.value) {
      final file = File(path);
      final variant = _variantOf(path);
      if (!file.existsSync() || variant == null) continue;
      final loader = FontLoader('${family.key}_$variant')
        ..addFont(
            Future<ByteData>.value(ByteData.sublistView(file.readAsBytesSync())));
      await loader.load();
    }
  }
}

Future<void> _writeFrame(WidgetTester t, GlobalKey key, String name) async {
  await t.runAsync(() async {
    final object = key.currentContext?.findRenderObject();
    if (object is! RenderRepaintBoundary) return;
    final image = await object.toImage(pixelRatio: 2);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) return;
    Directory('test/frames').createSync(recursive: true);
    File('test/frames/$name.png').writeAsBytesSync(data.buffer.asUint8List());
    // ignore: avoid_print
    print('FRAME test/frames/$name.png');
  });
}

Map<String, dynamic> _pkg(String type, double price, String period) => {
      'identifier': 'pkg_$type',
      'packageType': type,
      'product': {
        'identifier': 'prod_$type',
        'description': 'desc',
        'title': 'title',
        'price': price,
        'priceString': '\$ $price',
        'currencyCode': 'USD',
        'productCategory': 'SUBSCRIPTION',
        'subscriptionPeriod': period,
      },
      'presentedOfferingContext': {'offeringIdentifier': 'default'},
    };

Offering _offering() => Offering.fromJson({
      'identifier': 'default',
      'serverDescription': 'desc',
      'availablePackages': [
        _pkg('ANNUAL', 49.99, 'P1Y'),
        _pkg('MONTHLY', 9.99, 'P1M'),
        _pkg('WEEKLY', 4.99, 'P1W'),
      ],
      'metadata': <String, dynamic>{},
    });

Future<void> _mount(WidgetTester t, Locale locale, double scale) async {
  // Tall enough that the whole column is laid out in one screen: the nodes
  // exist either way, but a node a reader can reach is the point.
  t.view.physicalSize = const Size(360, 1400);
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
      child: child!,
    ),
    home: Sizer(
      builder: (context, _, __) => CustomPaywallScaffold(
        offering: _offering(),
        onPurchaseCompleted: (info, txn) async {},
      ),
    ),
  ));
  await t.pump();
  await t.pump(const Duration(milliseconds: 300));
}

void main() {
  setUpAll(_loadFonts);

  for (final scale in [1.0, 2.0]) {
    for (final code in ['en', 'zh']) {
      final tag = '${scale}x $code';

      testWidgets('the three plan cards expose a checked state ($tag)',
          (t) async {
        // Disposed inside the body, not in addTearDown: flutter_test verifies
        // that no handle is still active *before* teardowns run, so a handle
        // disposed in a teardown fails the test it was meant to clean up.
        final semantics = t.ensureSemantics();
        final l10n = lookupAppLocalizations(Locale(code));
        await _mount(t, Locale(code), scale);

        final titles = [
          l10n.paywallPlanYearly,
          l10n.paywallPlanMonthly,
          l10n.paywallPlanWeekly,
        ];
        var checked = 0;
        for (final title in titles) {
          final finder = find.text(title);
          expect(finder, findsOneWidget, reason: 'the $title card is missing');
          final data = t.getSemantics(finder).getSemanticsData();
          // ignore: avoid_print
          print('PAYWALLPLAN $tag "$title" button='
              '${data.hasFlag(SemanticsFlag.isButton)} '
              'checkedState=${data.hasFlag(SemanticsFlag.hasCheckedState)} '
              'checked=${data.hasFlag(SemanticsFlag.isChecked)} '
              'group=${data.hasFlag(SemanticsFlag.isInMutuallyExclusiveGroup)} '
              'rect=${data.rect}');
          expect(data.hasFlag(SemanticsFlag.isButton), isTrue,
              reason: 'the $title card is a choice and announces no role');
          expect(data.hasFlag(SemanticsFlag.hasCheckedState), isTrue,
              reason: 'the $title card draws a radio and exposes no state');
          expect(data.hasFlag(SemanticsFlag.isInMutuallyExclusiveGroup), isTrue,
              reason: 'the $title card is one of three and says so nowhere');
          if (data.hasFlag(SemanticsFlag.isChecked)) checked++;
        }
        expect(checked, 1,
            reason: 'exactly one plan is selected, and $checked reported as '
                'checked at $tag');
        semantics.dispose();
      });

      testWidgets('Continue is a button and the three links are 44 tall ($tag)',
          (t) async {
        // Disposed inside the body, not in addTearDown: flutter_test verifies
        // that no handle is still active *before* teardowns run, so a handle
        // disposed in a teardown fails the test it was meant to clean up.
        final semantics = t.ensureSemantics();
        final l10n = lookupAppLocalizations(Locale(code));
        await _mount(t, Locale(code), scale);

        final cta = t.getSemantics(find.text(l10n.paywallContinue))
            .getSemanticsData();
        // ignore: avoid_print
        print('PAYWALLCTA $tag isButton=${cta.hasFlag(SemanticsFlag.isButton)} '
            'tap=${cta.hasAction(SemanticsAction.tap)} label="${cta.label}"');
        expect(cta.hasFlag(SemanticsFlag.isButton), isTrue,
            reason: 'the paywall CTA announces "${cta.label}" with no button '
                'role, on the screen that takes the money');
        expect(cta.hasAction(SemanticsAction.tap), isTrue);

        for (final label in [
          l10n.paywallRestore,
          l10n.paywallTerms,
          l10n.paywallPrivacy,
        ]) {
          final data = t.getSemantics(find.text(label)).getSemanticsData();
          // ignore: avoid_print
          print('PAYWALLLINK $tag "$label" '
              'button=${data.hasFlag(SemanticsFlag.isButton)} '
              'rect=${data.rect.width.toStringAsFixed(1)}x'
              '${data.rect.height.toStringAsFixed(1)}');
          expect(data.hasFlag(SemanticsFlag.isButton), isTrue,
              reason: '"$label" is a control and announces no role');
          expect(data.rect.height, greaterThanOrEqualTo(43.5),
              reason: '"$label" is a ${data.rect.height.toStringAsFixed(1)} px '
                  'tall target at $tag; 44 is the floor');
        }
        semantics.dispose();
      });
    }
  }

  // The footer links are now 44 px tall instead of 17, so the footer is 27 px
  // taller than the frames the design lane attached. That is the cost of a real
  // target; what must not happen is Continue and the footer trading places. At
  // 320x568 and 200% the column is taller than the screen in both languages, so
  // this scrolls to the bottom and asks what a user sees there.
  for (final code in ['en', 'zh']) {
    testWidgets('at 320x568 200% $code: Continue and the footer both fit',
        (t) async {
      final l10n = lookupAppLocalizations(Locale(code));
      final frameKey = GlobalKey();
      t.view.physicalSize = const Size(320, 568);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(
        locale: Locale(code),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2.0)),
          child: child!,
        ),
        home: RepaintBoundary(
          key: frameKey,
          child: Sizer(
            builder: (context, _, __) => CustomPaywallScaffold(
              offering: _offering(),
              onPurchaseCompleted: (info, txn) async {},
            ),
          ),
        ),
      ));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));

      final scroll = find.byType(SingleChildScrollView).first;
      final firstText = find
          .descendant(of: scroll, matching: find.byType(Text))
          .evaluate()
          .first
          .widget;
      final firstRect = t.getRect(find.byWidget(firstText));
      // ignore: avoid_print
      print('PAYWALLFIT $code 200% first paragraph '
          '${firstRect.left.toStringAsFixed(1)},${firstRect.top.toStringAsFixed(1)} '
          '${firstRect.width.toStringAsFixed(1)}x${firstRect.height.toStringAsFixed(1)} '
          '| viewport 0..568');
      expect(firstRect.top, greaterThanOrEqualTo(-0.5),
          reason: 'the first content paragraph starts above the viewport at '
              '320x568 $code 200%');
      expect(firstRect.top, lessThan(568.0),
          reason: 'the paywall opens blank: its first content paragraph starts '
              'at ${firstRect.top} on a 568 screen');
      await _writeFrame(t, frameKey, 'paywall_320x568_${code}_200_top');

      // To the bottom, where Continue and the legal line share the screen.
      await t.scrollUntilVisible(find.text(l10n.paywallRestore), 400,
          scrollable: find.descendant(
              of: scroll, matching: find.byType(Scrollable)).first);
      await t.pump();
      await t.pump(const Duration(milliseconds: 200));

      final cta = t.getRect(find.text(l10n.paywallContinue));
      final footer = [
        for (final label in [
          l10n.paywallTerms,
          l10n.paywallPrivacy,
          l10n.paywallRestore,
        ])
          t.getRect(find.text(label)),
      ];
      final footerTop = footer.map((r) => r.top).reduce((a, b) => a < b ? a : b);
      final footerBottom =
          footer.map((r) => r.bottom).reduce((a, b) => a > b ? a : b);
      // ignore: avoid_print
      print('PAYWALLFIT $code 200% continue '
          '${cta.left.toStringAsFixed(1)},${cta.top.toStringAsFixed(1)} '
          '${cta.width.toStringAsFixed(1)}x${cta.height.toStringAsFixed(1)} '
          '| footer $footerTop..$footerBottom | screen 320x568');
      await _writeFrame(t, frameKey, 'paywall_320x568_${code}_200_bottom');

      expect(cta.top, greaterThanOrEqualTo(-0.5),
          reason: 'Continue is cut off at the top: $cta');
      expect(cta.bottom, lessThanOrEqualTo(568.0),
          reason: 'Continue is cut off at the bottom: $cta');
      expect(cta.left, greaterThanOrEqualTo(-0.5));
      expect(cta.right, lessThanOrEqualTo(320.5), reason: 'Continue runs off: $cta');
      expect(footerTop, greaterThanOrEqualTo(-0.5),
          reason: 'the footer is cut off at the top: $footerTop');
      expect(footerBottom, lessThanOrEqualTo(568.0),
          reason: 'the footer runs past the bottom of the screen: $footerBottom');
      // The two must not trade places: a 44 px target that reaches up into
      // Continue would be one defect swapped for another.
      expect(cta.overlaps(Rect.fromLTRB(footer.first.left, footerTop,
              footer.first.right, footerBottom)),
          isFalse,
          reason: 'the footer overlaps Continue at 320x568 $code 200%');
      for (final r in footer) {
        expect(r.top, greaterThanOrEqualTo(cta.bottom - 0.5),
            reason: 'a footer link sits above Continue: $r vs $cta');
      }
    });
  }
}
