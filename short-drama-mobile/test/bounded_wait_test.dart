// The bound must be able to do both things, or it is not a bound.
//
// boundedWait stops the caller waiting and never cancels the work. These four
// cases are the whole contract: the work finishing, the work failing, the work
// never answering, and the work answering after the caller has already given
// up (which must not throw into the void).

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:drama_now/core/bounded_wait.dart';

void main() {
  test('work that finishes inside the limit reports true', () async {
    final ok = await boundedWait(Future<void>.value(), const Duration(seconds: 1));
    expect(ok, isTrue);
  });

  test('work that throws inside the limit reports true and hands over the error',
      () async {
    Object? seen;
    final ok = await boundedWait(
      Future<void>.error(StateError('decoder said no')),
      const Duration(seconds: 1),
      onError: (e, _) => seen = e,
    );
    expect(ok, isTrue, reason: 'a completed-with-error future did complete');
    expect(seen, isA<StateError>());
  });

  test('work that never answers reports false once the limit passes', () async {
    final never = Completer<void>();
    final sw = Stopwatch()..start();
    final ok = await boundedWait(never.future, const Duration(milliseconds: 120));
    sw.stop();
    expect(ok, isFalse);
    expect(sw.elapsedMilliseconds, greaterThanOrEqualTo(110));
    // The work is not cancelled: completing it later must be a no-op, not a
    // crash and not a second answer.
    never.complete();
    await Future<void>.delayed(const Duration(milliseconds: 20));
  });

  test('an error that arrives after the limit does not escape as unhandled',
      () async {
    final late = Completer<void>();
    var called = 0;
    final ok = await boundedWait(late.future, const Duration(milliseconds: 80),
        onError: (_, __) => called++);
    expect(ok, isFalse);
    late.completeError(StateError('late failure'));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(called, 1, reason: 'the late error is reported, never thrown');
  });
}
