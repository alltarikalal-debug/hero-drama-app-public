import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'weekly_offer.dart';

/// Holds this week's offer and is the one place its price is answered from.
///
/// The anchor is written once and kept, so the week is anchored to the install
/// rather than to the last app launch, and a restart inside the week resolves
/// the same featured series with the same boundary. The catalogue comes from
/// the bundled data the app already loads; nothing here reaches a server.
class WeeklyOfferService extends ChangeNotifier {
  WeeklyOfferService._();

  static final WeeklyOfferService instance = WeeklyOfferService._();

  static const String kAnchor = 'weekly_offer_anchor';
  static const String kWeek = 'weekly_offer_week';
  static const String kSeries = 'weekly_offer_series';

  WeeklyOfferState _state = const WeeklyOfferState.empty();
  WeeklyOfferState get state => _state;

  bool _loaded = false;
  bool get isLoaded => _loaded;

  /// Resolves the offer for [now] against the bundled [catalogue], persisting
  /// the anchor the first time and the featured series whenever the week
  /// changes. Safe to call more than once: a second call inside the same week
  /// resolves the same state.
  Future<WeeklyOfferState> ensure(
    List<WeeklyOfferItem> items, {
    DateTime? now,
  }) async {
    if (items.isEmpty) return _state;
    final prefs = await SharedPreferences.getInstance();
    final nowMs = (now ?? DateTime.now()).millisecondsSinceEpoch;
    final anchor = prefs.getInt(kAnchor);
    final week = prefs.getInt(kWeek);
    final seriesId = prefs.getString(kSeries);

    final resolved = WeeklyOffer.resolve(
      items: items,
      nowMs: nowMs,
      anchorMs: anchor,
      storedWeek: week,
      storedItemId: seriesId,
    );
    if (resolved.anchorMs > 0 && anchor != resolved.anchorMs) {
      await prefs.setInt(kAnchor, resolved.anchorMs);
    }
    if (resolved.hasOffer) {
      if (week != resolved.week) await prefs.setInt(kWeek, resolved.week);
      if (seriesId != resolved.itemId) {
        await prefs.setString(kSeries, resolved.itemId!);
      }
    }
    _state = resolved;
    _loaded = true;
    notifyListeners();
    return resolved;
  }

  /// The price the charge path will take for this episode, right now.
  int chargeFor({required String itemId, required int normalPrice}) =>
      WeeklyOffer.chargeFor(
          state: _state, itemId: itemId, normalPrice: normalPrice);

  @visibleForTesting
  void setForTest(WeeklyOfferState state) {
    _state = state;
    _loaded = true;
    notifyListeners();
  }

  @visibleForTesting
  void resetForTest() {
    _state = const WeeklyOfferState.empty();
    _loaded = false;
  }
}
