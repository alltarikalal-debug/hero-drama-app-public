// The bundled offline payload carried referralApplyBy = 2026-11-30T21:28Z, so
// from December 1 the shipped app refused every referral code with
// "window closed" - the card was visible, the code valid, and nothing could
// ever be accepted offline. The offline demo has no deadline; a real deadline
// belongs to the server, which the mock reads when one is configured.
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the bundled referral card has no deadline that has already passed',
      () async {
    final raw = await rootBundle.loadString('assets/mock/rewards.json');
    final payload = jsonDecode(raw) as Map;
    final applyBy = payload['referralApplyBy'];
    expect(applyBy, isNull,
        reason: 'an expiry baked into the bundle silently closes the referral '
            'card on a date nobody chose at build time');
  });
}
