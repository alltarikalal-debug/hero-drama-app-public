// The derivation, not the gate.
//
// hasOffering used to be false whenever nothing was cached, which is equally
// true before the store answers and when the store answers that it has
// nothing. A cold or offline start therefore hid every upgrade control with no
// error. The state is now derived from two facts that resolve at different
// times: whether this build has a key at all (synchronous) and whether the
// store has answered (asynchronous).
import 'package:drama_now/services/paywall_preload_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final svc = PaywallPreloadService.instance;

  tearDown(() {
    svc.debugHasOfferingOverride = null;
    svc.debugHasKeyOverride = null;
  });

  test('no key configured is none, immediately', () {
    svc.debugHasKeyOverride = false;
    expect(svc.availability, PaywallAvailability.none);
    expect(svc.showsUpgradeControls, isFalse);
  });

  test('a key with no answer yet is unknown, and the controls show', () {
    svc.debugHasKeyOverride = true;
    expect(svc.availability, PaywallAvailability.unknown);
    expect(svc.showsUpgradeControls, isTrue,
        reason: 'a viewer whose store has not answered must not be shown an '
            'app that offers nothing');
    expect(svc.hasOffering, isFalse);
  });

  test('an answer with packages is available', () {
    svc.debugHasKeyOverride = true;
    svc.debugRecordAnswer(hasPackages: true);
    expect(svc.availability, PaywallAvailability.available);
    expect(svc.hasOffering, isTrue);
  });

  test('an answer with zero packages is none', () {
    svc.debugHasKeyOverride = true;
    svc.debugRecordAnswer(hasPackages: false);
    expect(svc.availability, PaywallAvailability.none);
    expect(svc.showsUpgradeControls, isFalse);
  });

  test('an error or timeout is unknown, never none', () {
    svc.debugHasKeyOverride = true;
    svc.debugRecordFailure();
    expect(svc.availability, PaywallAvailability.unknown,
        reason: 'a network failure is not the store saying it has nothing to '
            'sell');
    expect(svc.showsUpgradeControls, isTrue);
  });

  test('a late answer notifies the surfaces', () async {
    svc.debugHasKeyOverride = true;
    expect(svc.availabilityNotifier.value, isNot(PaywallAvailability.available));
    svc.debugRecordAnswer(hasPackages: true);
    expect(svc.availabilityNotifier.value, PaywallAvailability.available,
        reason: 'a viewer whose connection comes back must not have to '
            'relaunch the app to be allowed to pay');
  });
}
