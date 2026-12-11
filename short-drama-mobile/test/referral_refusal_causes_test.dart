import 'package:intl/date_symbol_data_local.dart';
import 'package:drama_now/core/date_format.dart';
import 'package:drama_now/models/drama/reward_models.dart';
import 'package:drama_now/services/api/mock_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Defects 163 and 164 on the referral card.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    // Date symbols for both locales: a widget test gets them from
    // flutter_localizations, a pure test has to load them.
    await initializeDateFormatting('en');
    await initializeDateFormatting('zh');
  });

  test('every refusal carries its own cause, not "invalid code"', () {
    // The codes the server and the wire use.
    expect(referralFailureFromCode('ALREADY_REFERRED'),
        ReferralFailure.alreadyReferred);
    expect(referralFailureFromCode('REFERRAL_WINDOW_CLOSED'),
        ReferralFailure.windowClosed);
    expect(referralFailureFromCode('WINDOW_CLOSED'),
        ReferralFailure.windowClosed);
    expect(referralFailureFromCode('INVALID_CODE'),
        ReferralFailure.invalidCode);
    expect(referralFailureFromCode('SOMETHING_ELSE'), isNull);
    expect(referralFailureFromCode(null), isNull);
  });

  test('a refusal the mock cannot allow is still named, never silent', () async {
    SharedPreferences.setMockInitialValues({});
    final m = MockApi.instance;
    await m.ensureLoaded();
    // An empty code is refused whatever the window says (the bundle carries no
    // deadline any more, so the refusal has to be forced by the input).
    final bad = m.respond('POST', '/auth/referral', {}, {'code': ''})!['data']
        as Map;
    expect(bad['success'], false);
    // The refusal names its cause rather than leaving the card blank.
    expect(bad['code'], isNotNull,
        reason: 'a refusal must name its cause for the card to read it');
    expect(bad['code'], anyOf('REFERRAL_WINDOW_CLOSED', 'INVALID_CODE'),
        reason: 'and the cause is one the card can show, not a blank');
  });

  test('the deadline is localised, ordered by locale, and carries the year', () {
    final deadline = DateTime(2027, 1, 6, 19, 30);
    final en = formatDeadline(deadline, 'en');
    final zh = formatDeadline(deadline, 'zh');
    expect(en, contains('2027'), reason: 'a deadline across New Year needs its year');
    expect(zh, contains('2027'));
    // The same instant must not read as two different dates.
    expect(en, contains('1/6/2027'), reason: 'English order is month first: $en');
    expect(zh, contains('2027/1/6'), reason: 'Chinese order is year first: $zh');
    expect(en, isNot(zh));
  });
}
