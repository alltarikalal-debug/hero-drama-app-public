// Item 91: the only thing that leaves the app is the labelled button.
//
// The overlay used to open the advertiser on any tap of the creative, which
// meant a thumb aimed at the close target could leave the app, and a viewer
// who only wanted to look was one stray tap from a browser. These cases pin
// the four properties the owner asked for: a body tap launches nothing, the
// button launches exactly one URL, a link with no label of its own still gets
// a button, and an ad with no link gets no button at all. The close control is
// asserted to be on screen from the first frame and unusable until its
// countdown ends.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/services/image_ads.dart';
import 'package:drama_now/widgets/image_ad_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _channel = MethodChannel('plugins.flutter.io/url_launcher');
final _launches = <String>[];

ImageAd _ad({
  String linkUrl = 'https://advertiser.test/offer',
  String ctaLabel = '',
  int skipSeconds = 0,
}) =>
    ImageAd(
      id: 'ad-1',
      imageUrl: 'asset:assets/posters/p0001.jpg',
      linkUrl: linkUrl,
      ctaLabel: ctaLabel,
      skipSeconds: skipSeconds,
    );

Future<void> _show(WidgetTester t, ImageAd ad) async {
  await t.pumpWidget(MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Builder(
      builder: (c) => Scaffold(
        body: Center(
          child: ElevatedButton(
            key: const Key('show_ad'),
            onPressed: () => ImageAdOverlay.show(c, ad),
            child: const Text('show'),
          ),
        ),
      ),
    ),
  ));
  await t.tap(find.byKey(const Key('show_ad')));
  await t.pump();
  await t.pump(const Duration(milliseconds: 50));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    _launches.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
      final args = call.arguments;
      if (args is Map) {
        final url = args['url'];
        if (url is String) _launches.add(url);
      }
      return true;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  testWidgets('a tap on the creative launches nothing', (t) async {
    await _show(t, _ad());
    await t.tap(find.byKey(const Key('image_ad_body')));
    await t.pump(const Duration(milliseconds: 200));
    expect(_launches, isEmpty,
        reason: 'the picture is not a button; only the labelled control '
            'may leave the app');
  });

  testWidgets('the labelled button launches exactly one URL', (t) async {
    await _show(t, _ad(ctaLabel: 'Play now'));
    expect(find.text('Play now'), findsOneWidget);
    await t.tap(find.byKey(const Key('image_ad_cta')));
    await t.pump(const Duration(milliseconds: 200));
    expect(_launches, ['https://advertiser.test/offer']);
  });

  testWidgets('a link with no label of its own still gets a button', (t) async {
    await _show(t, _ad());
    expect(find.byKey(const Key('image_ad_cta')), findsOneWidget);
    expect(find.text('Learn more'), findsOneWidget,
        reason: 'a paid ad must never be unclickable because its creative '
            'carried no label');
  });

  testWidgets('an ad with no link gets no button at all', (t) async {
    await _show(t, _ad(linkUrl: ''));
    expect(find.byKey(const Key('image_ad_cta')), findsNothing);
    await t.tap(find.byKey(const Key('image_ad_body')));
    await t.pump(const Duration(milliseconds: 200));
    expect(_launches, isEmpty);
  });

  testWidgets('at zero the close control is there from the first frame and '
      'dismisses', (t) async {
    await _show(t, _ad(skipSeconds: 0));
    expect(find.byKey(const Key('image_ad_close')), findsOneWidget);
    await t.tap(find.byKey(const Key('image_ad_close')));
    await t.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const Key('image_ad_body')), findsNothing);
  });

  testWidgets('before its countdown ends the control is visible but inert',
      (t) async {
    await _show(t, _ad(skipSeconds: 5));
    expect(find.byKey(const Key('image_ad_countdown')), findsOneWidget);
    expect(find.text('Skip in 5 s'), findsOneWidget);
    await t.tap(find.byKey(const Key('image_ad_countdown')));
    await t.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const Key('image_ad_body')), findsOneWidget,
        reason: 'the ad may not be dismissed before its five seconds');
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(seconds: 1));
    }
    expect(find.byKey(const Key('image_ad_close')), findsOneWidget);
    await t.tap(find.byKey(const Key('image_ad_close')));
    await t.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const Key('image_ad_body')), findsNothing);
  });

  testWidgets('an ad built directly with fifteen seconds still holds five',
      (t) async {
    // The clamp lives at the use site as well as at parse time, because an
    // ImageAd can be constructed directly and a harness fixture did exactly
    // that at fifteen. The viewer's hold is five whatever the caller asked.
    await _show(t, _ad(skipSeconds: 15));
    expect(find.text('Skip in 5 s'), findsOneWidget,
        reason: 'a fifteen-second hold was drawn on an interstitial');
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(seconds: 1));
    }
    expect(find.byKey(const Key('image_ad_close')), findsOneWidget,
        reason: 'the control was still counting down after five seconds');
    await t.tap(find.byKey(const Key('image_ad_close')));
    await t.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const Key('image_ad_body')), findsNothing);
  });

  test('the server cannot buy a longer hold than five seconds', () {
    final long = ImageAd.fromJson(const {
      'id': 'ad-2',
      'imageUrl': 'https://x.test/a.jpg',
      'linkUrl': 'https://x.test/l',
      'skipSeconds': 60,
    });
    expect(long.skipSeconds, 5);
    final none = ImageAd.fromJson(const {'id': 'ad-3', 'imageUrl': 'x'});
    expect(none.skipSeconds, 5, reason: 'five is the default, not fifteen');
  });

  // Defect 122: the CTA took its type through FilledButton.styleFrom(textStyle:),
  // and a ButtonStyle text style replaces the inherited one with fontFamily and
  // fontFamilyFallback null. A Chinese label there lost the CJK chain and boxed
  // out; the skip chip above it styles its own Text and was fine. The style now
  // sits on the child, so the resolved fallback list is not empty.
  testWidgets('the CTA keeps the CJK font chain for a Chinese label', (t) async {
    await _show(t, _ad(ctaLabel: '\u7acb\u5373\u4e86\u89e3'));
    final rich = t.widget<RichText>(find
        .descendant(
            of: find.byKey(const Key('image_ad_cta')),
            matching: find.byType(RichText))
        .first);
    final style = rich.text.style;
    expect(style?.fontFamilyFallback, isNotNull,
        reason: 'the CTA label has no fallback list, so CJK boxes out');
    expect(style!.fontFamilyFallback, isNotEmpty);
    expect(style.fontFamilyFallback, contains('Noto Sans CJK SC'),
        reason: 'the app CJK face must be in the chain, got '
            '${style.fontFamilyFallback}');
  });

  // A1: the three text surfaces on this overlay used to build their own bare
  // TextStyle, so a Chinese label lost the app's CJK chain while the CTA eight
  // lines below it kept one. They all go through AppType.ui now.
  testWidgets('the close chip, the CTA and the promo label keep the chain',
      (t) async {
    await _show(t, _ad(ctaLabel: 'Play now'));

    void expectChain(Finder f, String where) {
      final texts = t.widgetList<Text>(
          find.descendant(of: f, matching: find.byType(Text)));
      expect(texts, isNotEmpty, reason: where);
      for (final w in texts) {
        expect(w.style?.fontFamily, 'Inter', reason: '$where: "${w.data}"');
        expect(w.style?.fontFamilyFallback, contains('Noto Sans CJK SC'),
            reason: '$where: "${w.data}"');
      }
    }

    expectChain(find.byKey(const Key('image_ad_close')), 'close chip');
    expectChain(find.byKey(const Key('image_ad_cta')), 'CTA');

    // The promo label has no key of its own: it is the 11px line at the
    // bottom left of the panel.
    final promo = t
        .widgetList<Text>(find.byType(Text))
        .where((w) => w.style?.fontSize == 11)
        .toList();
    expect(promo, isNotEmpty, reason: 'the promo label is on screen');
    for (final w in promo) {
      expect(w.style?.fontFamily, 'Inter');
      expect(w.style?.fontFamilyFallback, contains('Noto Sans CJK SC'));
    }
  });

  // A3: the overlay sits above every route, so on its own it outlived the
  // screen it was shown over: pressing back popped the page underneath and the
  // ad stayed on top of a screen the viewer had not chosen.
  testWidgets('the ad does not outlive the screen it was shown over',
      (t) async {
    await t.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (c) => Scaffold(
          body: Center(
            child: ElevatedButton(
              key: const Key('push'),
              onPressed: () => Navigator.of(c).push(
                MaterialPageRoute<void>(
                  builder: (_) => Scaffold(
                    body: Builder(
                      builder: (c2) => Center(
                        child: ElevatedButton(
                          key: const Key('show_ad'),
                          onPressed: () => ImageAdOverlay.show(c2, _ad()),
                          child: const Text('show'),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              child: const Text('push'),
            ),
          ),
        ),
      ),
    ));

    await t.tap(find.byKey(const Key('push')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.byKey(const Key('show_ad')));
    await t.pump();
    expect(find.byKey(const Key('image_ad_body')), findsOneWidget);

    // The viewer leaves the screen the ad was shown over.
    Navigator.of(t.element(find.byKey(const Key('show_ad')))).pop();
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));

    expect(find.byKey(const Key('image_ad_body')), findsNothing,
        reason: 'the ad is tied to its route; leaving the screen takes it too');
  });
}
