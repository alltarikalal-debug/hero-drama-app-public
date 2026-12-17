// Absence of consent is not consent.
//
// Refuse has always written analytics=false and profiling=false, but until
// Dec 5 2026 every AdMob request was a bare const AdRequest(), so a viewer who
// refused profiling still received personalised ads. Every request now goes
// through AdConsent, which reads the stored consent record each time: only an
// explicit stored accept with profiling on gets a personalised ad, and no
// record at all reads exactly like a refusal.
import 'dart:io';

import 'package:drama_now/services/consent/ad_consent.dart';
import 'package:drama_now/services/onboarding_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await OnboardingService.instance.reset();
  });

  test('a refusal gets a non-personalised ad', () async {
    await OnboardingService.instance.refuseNonEssentialPrivacy();
    final req = await AdConsent.request();
    expect(req.nonPersonalizedAds, isTrue,
        reason: 'a viewer who refused profiling must not receive a '
            'personalised ad');
  });

  test('an accept gets a personalised ad', () async {
    await OnboardingService.instance.acceptAllPrivacy();
    final req = await AdConsent.request();
    expect(req.nonPersonalizedAds, isFalse);
  });

  test('no record at all is treated as no consent', () async {
    expect(await OnboardingService.instance.hasConsentRecord(), isFalse);
    final req = await AdConsent.request();
    expect(req.nonPersonalizedAds, isTrue,
        reason: 'a viewer who never answered must not be personalised by '
            'default');
  });

  test('a change in the privacy screen applies without a restart', () async {
    await OnboardingService.instance.acceptAllPrivacy();
    expect((await AdConsent.request()).nonPersonalizedAds, isFalse);
    // The viewer goes back to the privacy screen and turns profiling off.
    await OnboardingService.instance.savePrivacyPreferences(
        accepted: true, analyticsEnabled: true, profilingEnabled: false);
    expect((await AdConsent.request()).nonPersonalizedAds, isTrue,
        reason: 'the record is read per request, not cached at boot');
  });

  test('no call site can build its own AdRequest', () {
    // The rule is enforced where it would break: a fifth ad surface cannot be
    // added that forgets the consent, because this fails the build.
    final offenders = <String>[];
    for (final f in Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      final path = f.path.replaceAll('\\', '/');
      if (path.endsWith('lib/services/consent/ad_consent.dart')) continue;
      // Comments are allowed to talk about the old bare request; only code
      // that actually builds one counts.
      final code = f
          .readAsLinesSync()
          .where((l) {
            final t = l.trimLeft();
            return !t.startsWith('//') && !t.startsWith('*') &&
                !t.startsWith('/*');
          })
          .join('\n');
      if (code.contains('AdRequest(')) offenders.add(path);
    }
    expect(offenders, isEmpty,
        reason: 'every ad request must go through AdConsent.request(); these '
            'build their own and would ignore the consent record');
  });
}
