import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drama_now/presentation/legal/legal_config.dart';
import 'package:drama_now/presentation/legal/legal_extra.dart';
import 'package:drama_now/presentation/legal/legal_screens.dart';
import 'package:drama_now/presentation/legal/legal_texts.dart';

void main() {
  legalOverrideTests();
  test('no old email, website is lowercase www.herodramaapp.com', () {
    LegalConfig.applyRemote(null);
    final all = [
      privacyPolicy, termsOfService, subscriptionTerms,
      for (final p in kExtraLegalPages) ...[p.en, p.zh],
    ].map(LegalConfig.fill).join('\n');
    expect(all.contains('herodrama.app'), isFalse);
    expect(all.contains('WWW.'), isFalse);
    expect(all.contains('www.herodramaapp.com'), isTrue);
    // No support address has been supplied, so the contact route is the site,
    // never a bracketed token on a public page.
    expect(all.contains('[SUPPORT EMAIL]'), isFalse);
    expect(all.contains('www.herodramaapp.com'), isTrue);
    expect(all.contains('[COMPANY NAME]'), isFalse, reason: 'real company details are the default');
    expect(all.contains('Guangzhou Dabai Xiaohei'), isTrue);
    expect(all.contains('{'), isFalse, reason: 'unfilled token');
    expect(all.contains('[Your Jurisdiction]'), isFalse);
  });

  test('dashboard values replace placeholders', () {
    LegalConfig.applyRemote({'values': {'company': 'Acme Ltd', 'supportEmail': 'a@b.co'}, 'pages': {}});
    final t = LegalConfig.fill(privacyPolicy);
    expect(t.contains('Acme Ltd'), isTrue);
    expect(t.contains('a@b.co'), isTrue);
    expect(t.contains('[SUPPORT EMAIL]'), isFalse);
    LegalConfig.applyRemote(null);
    expect(LegalConfig.company.contains('Guangzhou Dabai Xiaohei'), isTrue);
  });

  testWidgets('every legal page renders, with EN/中文 toggle and override', (t) async {
    LegalConfig.applyRemote({'values': {}, 'pages': {'contact': {'en': 'OVERRIDE EN {WEBSITE}', 'zh': ''}}});
    for (final p in kExtraLegalPages) {
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(MaterialApp(home: LegalPageScreen(slug: p.slug)));
      await t.pump();
      expect(find.byKey(const Key('legal_lang_toggle')), findsOneWidget);
      await t.tap(find.byKey(const Key('legal_lang_toggle')));
      await t.pump();
      expect(find.text('EN'), findsOneWidget, reason: p.slug);
    }
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(const MaterialApp(home: LegalPageScreen(slug: 'contact')));
    await t.pump();
    expect(find.textContaining('OVERRIDE EN www.herodramaapp.com', findRichText: true), findsOneWidget);
    // This used to assert the privacy policy had NO Chinese toggle, which was
    // true when it had no Chinese text. The Chinese Privacy Policy and
    // Subscription terms changed that: all three documents now carry a zh body,
    // so all three must offer the toggle and must actually switch to Chinese.
    for (final doc in <Widget>[
      const TermsOfServiceScreen(),
      const PrivacyPolicyScreen(),
      const SubscriptionTermsScreen(),
    ]) {
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(MaterialApp(home: doc));
      await t.pump();
      expect(find.byKey(const Key('legal_lang_toggle')), findsOneWidget,
          reason: '${doc.runtimeType} must offer 中文');
      await t.tap(find.byKey(const Key('legal_lang_toggle')));
      await t.pump();
      expect(find.text('EN'), findsOneWidget,
          reason: '${doc.runtimeType} must switch back to EN');
      expect(find.textContaining(RegExp(r'[\u4e00-\u9fff]'), findRichText: true),
          findsWidgets,
          reason: '${doc.runtimeType} must show Chinese, not an English body');
    }
    await t.pumpWidget(const MaterialApp(home: LegalHubScreen()));
    await t.pump();
    // The two store-form worksheets were removed from the hub: they are
    // operator answers, not user-facing policy (docs/store-forms.md keeps them).
    expect(find.text('Age rating & content'), findsNothing);
    expect(find.textContaining('Data safety'), findsNothing);
    LegalConfig.applyRemote(null);
    await t.pump(const Duration(seconds: 3));
  });

  test('no placeholder phone, no false claim, and a contact route that reads', () {
    LegalConfig.applyRemote(null);
    final all = [
      privacyPolicy, termsOfService, subscriptionTerms,
      for (final p in kExtraLegalPages) ...[p.en, p.zh],
    ].map(LegalConfig.fill).join('\n');
    // The number the owner put in temporarily is not a working line, so it is
    // gone from the page and from the default config.
    expect(LegalConfig.phone, '');
    expect(all.contains('131 2345'), isFalse);
    // The comment box posts to the server and shows comments to other viewers,
    // so the old "no shared user content" promise was false.
    expect(privacyPolicy.contains('There is no shared user content'), isFalse);
    expect(LegalConfig.fill(privacyPolicy)
        .contains('Comments you post on a series are stored on our servers'), isTrue);
    // Nothing in this build signs playback URLs.
    expect(all.contains('signed playback URLs'), isFalse);
    // The contact route is the address itself once one exists, and the site
    // sentence only when it does not. One value feeds support and DMCA.
    //
    // The default now carries the owner's support address (17 December 2026),
    // so the default render is the email form. Clearing the address must bring
    // the sentence back: that is the route the app used while no address
    // existed, and it is still what a build without one shows.
    expect(LegalConfig.fill('{CONTACT}'), 'email at herodramaofficial@gmail.com');
    expect(LegalConfig.fill('{CONTACT_LABEL}'), 'herodramaofficial@gmail.com');
    LegalConfig.supportEmail = '';
    expect(LegalConfig.fill('{CONTACT}'), 'the support form at www.herodramaapp.com');
    expect(LegalConfig.fill('{CONTACT_LABEL}'), 'the support form at www.herodramaapp.com');
    LegalConfig.supportEmail = 'herodramaofficial@gmail.com';
    LegalConfig.applyRemote({'values': {'supportEmail': 'help@hero.example'}, 'pages': {}});
    expect(LegalConfig.fill('{CONTACT}'), 'email at help@hero.example');
    expect(LegalConfig.fill('{CONTACT_LABEL}'), 'help@hero.example');
    expect(LegalConfig.fill('{DMCA_EMAIL}'), 'email at help@hero.example');
    LegalConfig.applyRemote(null);
  });

  test('the effective date is the build date, and it fills the documents', () {
    LegalConfig.applyRemote(null);
    expect(RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(LegalConfig.effectiveDate), isTrue);
    expect(LegalConfig.fill('{DATE}'), LegalConfig.effectiveDate);
  });

  test('jurisdiction reads as governing law and forum, not one run-on value', () {
    LegalConfig.applyRemote(null);
    final t = LegalConfig.fill(termsOfService);
    expect(t.contains("governed by the laws of the People's Republic of China,"), isTrue,
        reason: 'the law and the courts were one value, which read as nonsense');
    expect(t.contains('The courts located in Guangzhou will have exclusive jurisdiction'), isTrue);
  });
}

void legalOverrideTests() {
  test('dashboard phone, country, domain and seal url override the defaults', () {
    LegalConfig.applyRemote({'values': {'phone': '+86 1', 'country': 'PRC', 'domain': 'https://Example.com/', 'sealUrl': 'https://x.test/s.png'}, 'pages': {}});
    expect(LegalConfig.phone, '+86 1');
    expect(LegalConfig.countryOverride, 'PRC');
    expect(LegalConfig.siteHost, 'example.com');
    expect(LegalConfig.fill('{WEBSITE_URL}'), 'https://example.com');
    expect(LegalConfig.sealUrl, 'https://x.test/s.png');
    LegalConfig.applyRemote(null);
    expect(LegalConfig.siteHost, 'www.herodramaapp.com');
    expect(LegalConfig.sealUrl, '');
  });
}
