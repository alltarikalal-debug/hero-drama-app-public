/// Knobs for the coin bubble (one place, so copy and rules never drift).
class CoinBubbleConfig {
  CoinBubbleConfig._();

  /// Hours between drops. One bubble at a time: a new drop replaces the old.
  static const int intervalHours = 6;

  /// Coins a bubble carries. Every string shown to the user is built from the
  /// grant result, not from this number.
  static const int reward = 100;

  /// Structural cap: at most this many bubbles can be collected a day.
  static const int maxPerDay = 4;

  /// Local notification only if the app was not opened this many hours.
  static const int notifyQuietHours = 3;

  /// First bubble appears this long after the first run.
  static const int firstDropDelaySeconds = 45;

  /// Wall-clock seconds the viewer must have spent in the player before an
  /// end-of-episode event counts (a scrub to the end earns nothing).
  static const int minWatchSeconds = 15;

  /// How long the bubble rests on screen before it leaves. The drop itself
  /// stays collectable for [intervalHours]; this is only the on-screen life,
  /// so a bubble behaves like the series bubble: it comes down, lands, stays a
  /// while, then goes away instead of hanging there for six hours.
  ///
  /// Owner's number (2026-12-05): five seconds. Kept a knob so it can move
  /// again without touching the layer.
  static const int restSeconds = 5;

  /// How long the leave animation takes once the rest window is over.
  static const int leaveMillis = 420;

  /// Source name on the shared coin ledger.
  static const String source = 'bubble';
}
