// INST-8: the rewards claim contract, pinned at the shape the screen reads.
//
// The rewards screen decides everything from one expression:
//   final coins = (await DramaService.instance.claimAdReward(amount)).valueOrNull;
//   coins != null -> celebrate and toast "+$coins coins!"
//   coins == null -> the limit/completed toast, no celebration
// (rewards_content.dart, the ad bonus, the starter tasks and the series
// rewards all share that shape on fdb27f9.)
//
// So the claim contract is: a failure NEVER looks like a paid claim, and a
// success with no coin count reads as "nothing paid". These tests pin that,
// plus the compile-time return type of the two claim calls, so a change back to
// a bare int? fails here instead of silently turning a failure into a zero.
//
// The live POST /rewards/... round trip needs a scriptable transport;
// ApiClient is a private singleton with no injection point, so the wire path is
// not exercised here and is reported as unpinned.

import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/services/api/api_exception.dart';
import 'package:drama_now/services/api/api_result.dart';
import 'package:drama_now/services/drama/drama_service.dart';

void main() {
  const failure = ApiError(
    kind: ApiErrorKind.server,
    message: 'Server said no',
    code: 'SERVER',
    statusCode: 500,
  );

  group('ApiResult', () {
    test('a success carries its value, a failure carries none', () {
      const ApiResult<int?> paid = ApiSuccess<int?>(25);
      const ApiResult<int?> failed = ApiFailure<int?>(failure);

      expect(paid.isSuccess, isTrue);
      expect(paid.isFailure, isFalse);
      expect(paid.valueOrNull, 25);
      expect(paid.errorOrNull, isNull);

      expect(failed.isSuccess, isFalse);
      expect(failed.isFailure, isTrue);
      expect(failed.valueOrNull, isNull);
      expect(failed.errorOrNull, same(failure));
    });

    test('a failure throws rather than reading as a value', () {
      const ApiResult<int?> failed = ApiFailure<int?>(failure);

      expect(() => failed.requireValue, throwsA(isA<ApiException>()));
      expect(failed.valueOr(0), 0);
    });

    test('a success with no coin count reads as nothing paid', () {
      // The server can answer success without a coins field; the screen then
      // must not celebrate. valueOrNull keeps that null.
      const ApiResult<int?> empty = ApiSuccess<int?>(null);
      expect(empty.valueOrNull, isNull);
      expect(empty.isSuccess, isTrue);
    });

    test('a success carrying zero is a non-null value (current behaviour)',
        () {
      // Documented edge: 0 is not null, so the screen would toast "+0 coins!".
      // Pinned as the shape in force, not endorsed.
      const ApiResult<int?> zero = ApiSuccess<int?>(0);
      expect(zero.valueOrNull, 0);
      expect(zero.valueOrNull, isNotNull);
    });
  });

  group('apiGuard', () {
    test('turns a returned value into a success', () async {
      final result = await apiGuard<int?>(() async => 12);
      expect(result.isSuccess, isTrue);
      expect(result.valueOrNull, 12);
    });

    test('turns a thrown error into a classified failure', () async {
      final result = await apiGuard<int?>(() async {
        throw ApiException('OFFLINE', 'No connection');
      });

      expect(result.isFailure, isTrue);
      expect(result.valueOrNull, isNull);
      expect(result.errorOrNull?.kind, ApiErrorKind.offline);
      expect(result.errorOrNull?.message, 'No connection');
    });

    test('never lets a throw escape to the caller', () async {
      // The claim call is awaited in a button handler; an escaping throw would
      // leave the screen with no toast and no refresh.
      final result = await apiGuard<int?>(() async {
        throw StateError('boom');
      });

      expect(result.isFailure, isTrue);
      expect(result.errorOrNull?.kind, ApiErrorKind.unknown);
    });
  });

  group('the two claim calls keep the ApiResult shape', () {
    test('claimAdReward and completeRewardTask return Future<ApiResult<int?>>',
        () {
      // Compile-time pins: if either call goes back to a bare int?, this file
      // stops compiling, which is the point.
      final Future<ApiResult<int?>> Function(int) claimAd =
          DramaService.instance.claimAdReward;
      final Future<ApiResult<int?>> Function(String) completeTask =
          DramaService.instance.completeRewardTask;

      expect(claimAd, isNotNull);
      expect(completeTask, isNotNull);
    });
  });
}
