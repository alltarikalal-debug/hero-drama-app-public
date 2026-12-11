// The Settings social buttons must open the owner's own pages.
//
// The card is built from HeroConfig.instagramUrl / facebookUrl, which the
// dashboard can override, and each button hands its URL to url_launcher. A
// button wired to the wrong brand - or to a stale template URL - looks fine on
// screen and only fails when a viewer taps it. Nothing pinned the target.
//
// The fake launcher below records what each tap asked the platform to open, so
// this asserts the URL that actually left the app, not the one in the widget.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/app_settings/widgets/settings_social_contact_card.dart';

/// Records launches instead of leaving the app.
class _RecordingLauncher extends UrlLauncherPlatform {
  final List<String> launched = <String>[];
  final List<String> canLaunchAsked = <String>[];

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> canLaunch(String url) async {
    canLaunchAsked.add(url);
    return true;
  }

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    launched.add(url);
    return true;
  }

  @override
  Future<bool> launch(
      String url, {
      required bool useSafariVC,
      required bool useWebView,
      required bool enableJavaScript,
      required bool enableDomStorage,
      required bool universalLinksOnly,
      required Map<String, String> headers,
      String? webOnlyWindowName,
    }) async {
    launched.add(url);
    return true;
  }

  @override
  Future<bool> supportsMode(PreferredLaunchMode mode) async => true;

  @override
  Future<bool> supportsCloseForMode(PreferredLaunchMode mode) async => true;
}

Future<void> _pumpCard(WidgetTester t) async {
  t.view.physicalSize = const Size(412, 900);
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  await t.pumpWidget(MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Sizer(
      builder: (_, __, ___) => Scaffold(
        body: SingleChildScrollView(
          child: SettingsSocialContactCard(
            isDark: false,
            textColor: Colors.black,
            secondaryTextColor: Colors.black54,
          ),
        ),
      ),
    ),
  ));
  await t.pump();
}

/// The brand circle, found by the colour the card paints it. The button carries
/// no widget key (its label is a FocusNode debug label, not a Key), so the
/// colour is the one thing that ties a tap to a brand.
Finder _brand(Color colour) => find.byWidgetPredicate((w) =>
    w is Container &&
    w.decoration is BoxDecoration &&
    (w.decoration as BoxDecoration).color == colour);

Future<void> _tap(WidgetTester t, Color brand, String name) async {
  final f = _brand(brand);
  expect(f, findsOneWidget, reason: 'the $name button is not on the card');
  await t.tap(f);
  await t.pump();
  await t.pump(const Duration(milliseconds: 100));
}

void main() {
  late _RecordingLauncher launcher;

  setUp(() {
    launcher = _RecordingLauncher();
    UrlLauncherPlatform.instance = launcher;
  });

  testWidgets('each social button opens its own page', (t) async {
    // The card hides itself when no account is configured, and a hidden card
    // would make every assertion below vacuous.
    expect(HeroConfig.instagramUrl.isNotEmpty, isTrue,
        reason: 'no Instagram URL is configured, so there is no button to test');
    expect(HeroConfig.facebookUrl.isNotEmpty, isTrue,
        reason: 'no Facebook URL is configured, so there is no button to test');

    await _pumpCard(t);

    await _tap(t, const Color(0xFFE1306C), 'Instagram');
    expect(launcher.launched, <String>[HeroConfig.instagramUrl],
        reason: 'the Instagram button opened something else');

    await _tap(t, const Color(0xFF1877F2), 'Facebook');
    expect(launcher.launched,
        <String>[HeroConfig.instagramUrl, HeroConfig.facebookUrl],
        reason: 'the Facebook button opened something else');

    // No template or placeholder address may reach a viewer.
    for (final url in launcher.launched) {
      final host = Uri.parse(url).host;
      expect(host, isNotEmpty, reason: '$url is not a usable address');
      expect(url, isNot(contains('example.')),
          reason: '$url is a placeholder, not the owner\'s page');
    }
  });
}
