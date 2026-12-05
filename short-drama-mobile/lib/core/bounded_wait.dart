import 'dart:async';

/// Waits for [work] but stops waiting after [limit].
///
/// The work is never cancelled. It keeps running, and whatever it produces
/// after the limit is dropped. That is deliberate: a slow-but-successful
/// initialisation we cancelled would leave a service that never initialised,
/// which trades a visible hang for an invisible broken state — a paywall that
/// never loads, a flag that was never written. The timeout's only job is to
/// stop the UI waiting.
///
/// Returns true when [work] finished inside the limit (either normally or with
/// an error, reported through [onError]), false when the limit expired first.
/// A false answer means "the caller must show its own failure state"; it says
/// nothing about whether the work is still going to succeed later.
///
/// The error is attached to [work] here rather than left to the caller so a
/// future that completes with an error after the timeout cannot surface as an
/// unhandled exception.
Future<bool> boundedWait(
  Future<void> work,
  Duration limit, {
  void Function(Object error, StackTrace stack)? onError,
}) {
  final done = Completer<bool>();
  work.then(
    (_) {
      if (!done.isCompleted) done.complete(true);
    },
    onError: (Object e, StackTrace s) {
      onError?.call(e, s);
      if (!done.isCompleted) done.complete(true);
    },
  );
  Timer(limit, () {
    if (!done.isCompleted) done.complete(false);
  });
  return done.future;
}
