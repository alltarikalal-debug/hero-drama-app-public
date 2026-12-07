import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../onboarding_service.dart';

/// What kind of ad may be requested, decided by the consent record.
///
/// The consent screen has offered a Refuse button for a while, and Refuse
/// writes analytics=false and profiling=false. The analytics half was honoured
/// (MarketingAnalyticsService gates on it); the profiling half was not, because
/// every AdMob request in this tree was built with a bare AdRequest() and no
/// consent SDK is present. A viewer who refused profiling still received
/// personalised ads. That made Refuse a button that only half did what it said.
///
/// Every ad request now goes through here: personalised only when the stored
/// record says profiling was accepted. No record at all means no consent, which
/// means a non-personalised ad - the same rule the analytics gate uses.
class AdConsent {
  AdConsent._();

  /// Personalised only on an explicit stored accept. Absence of consent is
  /// not consent: no record, a refusal, and a record that failed to load all
  /// read the same way. The record is read on every request, not cached at
  /// boot, so changing the answer in the privacy screen takes effect without
  /// a restart.
  static Future<bool> allowsPersonalisation() async {
    final record = await OnboardingService.instance.consentRecord();
    return record?.profilingEnabled == true;
  }

  /// The request to hand to every AdMob load call.
  static Future<AdRequest> request() async =>
      AdRequest(nonPersonalizedAds: !await allowsPersonalisation());
}
