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

  /// Source name on the shared coin ledger.
  static const String source = 'bubble';
}
