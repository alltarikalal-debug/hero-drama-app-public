/// The week's coin offer: one thing in the app, at a discount, for seven days.
///
/// Everything here is a pure rule over a small list of coin-priced items plus
/// one stored anchor, so the offer cannot depend on a server, on a network, or
/// on a timer that drifts. The anchor is written once (at install, or the first
/// time this resolves) and every later week is measured from it, which is what
/// makes the rotation land on a real seven-day boundary instead of on "seven
/// days since the app last looked".
///
/// What it prices is an outfit from the bundled accessory catalogue: the
/// shipped build's series are all trial runs with no locked episodes, so a
/// discounted "unlock" would have had nothing real to sell. The outfit is a
/// real coin sink that exists offline, and its price is passed to the purchase
/// route by the app, so the price the card shows is the price that is charged.
///
/// Two failure modes are ruled out by construction:
/// - a backwards clock. A negative week index is clamped to 0, and a stored
///   week index that still matches keeps its item, so moving the clock back
///   cannot re-roll the offer the viewer is looking at.
/// - a free item. [WeeklyOfferState.offerPrice] is always at least 1 coin and
///   strictly below the normal price, and [WeeklyOfferState.affordable] is the
///   only thing a buy button may read.
class WeeklyOffer {
  WeeklyOffer._();

  /// Seven days, in milliseconds. A real boundary, not a rolling window.
  static const int rotationMs = 7 * 24 * 60 * 60 * 1000;

  /// How much comes off the item's normal coin price. The dashboard owns this
  /// (offer_discount_percent); 30 is the shipped default and the ceiling is 90,
  /// so a misconfigured value can never make the featured item free.
  static const int defaultDiscountPercent = 30;
  static const int maxDiscountPercent = 90;
  static int _discountPercent = defaultDiscountPercent;
  static int get discountPercent => _discountPercent;

  /// Set from the server's economy payload. Clamped, so no caller can turn the
  /// offer into a giveaway.
  static void setDiscountPercent(int percent) {
    _discountPercent = percent.clamp(1, maxDiscountPercent);
  }

  /// The offer for [nowMs], given what was stored last time.
  ///
  /// [anchorMs] null means this is the first resolve: the anchor becomes
  /// [nowMs], which is the install time for a fresh install.
  static WeeklyOfferState resolve({
    required List<WeeklyOfferItem> items,
    required int nowMs,
    int? anchorMs,
    int? storedWeek,
    String? storedItemId,
  }) {
    if (items.isEmpty) return const WeeklyOfferState.empty();
    final anchor = anchorMs ?? nowMs;
    // A backwards clock gives a negative difference: clamp to the first week
    // rather than rolling the offer forward to something the viewer never saw.
    var week = (nowMs - anchor) ~/ rotationMs;
    if (week < 0) week = 0;

    WeeklyOfferItem? item;
    if (storedWeek == week && storedItemId != null) {
      for (final it in items) {
        if (it.id == storedItemId) {
          item = it;
          break;
        }
      }
    }
    if (item == null) {
      final ordered = List<WeeklyOfferItem>.of(items)
        ..sort((a, b) => a.id.compareTo(b.id));
      item = ordered[week % ordered.length];
    }

    final normal = item.normalPrice;
    if (normal <= 1) {
      // Nothing to discount: no offer this week rather than a fake one.
      return WeeklyOfferState.empty(
          week: week,
          anchorMs: anchor,
          endsAtMs: anchor + (week + 1) * rotationMs);
    }
    return WeeklyOfferState(
      itemId: item.id,
      itemLabel: item.label,
      normalPrice: normal,
      offerPrice: discountedPrice(normal),
      week: week,
      anchorMs: anchor,
      endsAtMs: anchor + (week + 1) * rotationMs,
    );
  }

  /// The discounted price for a normal price: [discountPercent] off, never
  /// free, never equal to or above the normal price. This is the only place
  /// the discount is computed.
  static int discountedPrice(int normal) {
    if (normal <= 1) return normal;
    final cut = (normal * (100 - discountPercent) / 100).round();
    if (cut < 1) return 1;
    if (cut >= normal) return normal - 1;
    return cut;
  }

  /// What the charge path takes for [itemId] right now: the weekly price when
  /// the item is this week's featured one, the normal price otherwise. The
  /// purchase path and the card both call exactly this.
  static int chargeFor({
    required WeeklyOfferState state,
    required String itemId,
    required int normalPrice,
  }) {
    if (state.hasOffer && state.itemId == itemId) return state.offerPrice;
    return normalPrice;
  }
}

/// One thing the offer can feature: an id, the name to show, and its normal
/// coin price.
class WeeklyOfferItem {
  const WeeklyOfferItem({
    required this.id,
    required this.label,
    required this.normalPrice,
  });

  final String id;
  final String label;
  final int normalPrice;
}

/// One week's resolved offer.
class WeeklyOfferState {
  const WeeklyOfferState({
    required this.itemId,
    required this.itemLabel,
    required this.normalPrice,
    required this.offerPrice,
    required this.week,
    required this.anchorMs,
    required this.endsAtMs,
  });

  const WeeklyOfferState.empty({
    this.week = 0,
    this.anchorMs = 0,
    this.endsAtMs = 0,
  })  : itemId = null,
        itemLabel = null,
        normalPrice = 0,
        offerPrice = 0;

  final String? itemId;
  final String? itemLabel;
  final int normalPrice;
  final int offerPrice;
  final int week;
  final int anchorMs;
  final int endsAtMs;

  bool get hasOffer => itemId != null && offerPrice > 0;

  /// Coins taken off, for the "you save N" line.
  int get saved => normalPrice - offerPrice;

  /// What is left of the week, measured from the stored boundary and the
  /// caller's clock, never from a running timer.
  Duration remaining(int nowMs) {
    if (endsAtMs <= 0) return Duration.zero;
    final left = endsAtMs - nowMs;
    return left <= 0 ? Duration.zero : Duration(milliseconds: left);
  }

  /// A buy button reads this and nothing else: an offer that cannot be paid
  /// from the balance says so instead of failing at the end.
  bool affordable(int balance) => hasOffer && balance >= offerPrice;

  /// Days left, rounded up, for the countdown line.
  int daysLeft(int nowMs) {
    final ms = remaining(nowMs).inMilliseconds;
    if (ms <= 0) return 0;
    return (ms / Duration.millisecondsPerDay).ceil();
  }
}
