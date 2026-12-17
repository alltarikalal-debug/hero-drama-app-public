// A6: the rewarded claim can no longer await forever.
//
// The dismissal completer had no bound of its own: an ad that never reported
// back left the claim on a spinner that could not resolve. The bound is two
// minutes, the same one the in-player interstitial uses, and past it the claim
// ends as unavailable so the caller can say so instead of spinning.
import 'dart:async';

import 'package:drama_now/services/admob_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the live bound is the two minutes the interstitial path uses', () {
    expect(AdmobService.rewardedDismissalBound, const Duration(minutes: 2));
  });

  test('a report that never arrives ends the claim as unavailable', () async {
    final outcome = await AdmobService.boundDismissal(
      Completer<RewardedAdOutcome>().future,
      bound: const Duration(milliseconds: 20),
    );
    expect(outcome, RewardedAdOutcome.unavailable);
  });

  test('a report that arrives is passed through untouched', () async {
    for (final expected in const [
      RewardedAdOutcome.earned,
      RewardedAdOutcome.dismissedEarly,
      RewardedAdOutcome.unavailable,
    ]) {
      final outcome = await AdmobService.boundDismissal(
        Future<RewardedAdOutcome>.value(expected),
        bound: const Duration(seconds: 5),
      );
      expect(outcome, expected);
    }
  });
}
