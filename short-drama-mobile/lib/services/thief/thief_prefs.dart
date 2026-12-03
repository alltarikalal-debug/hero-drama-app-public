// Adapters for the Coin Thief. The thief keeps no balance of its own: it reads
// and writes the one balance MockApi owns, so a win or a theft moves the same
// number the header chip, the Rewards tab and the wallet history show, and the
// thief's coins meet the same daily ceiling as every other source.

import 'package:shared_preferences/shared_preferences.dart';
import '../api/mock_api.dart';
import 'coin_thief.dart';

class PrefsThiefStore implements ThiefStore {
  PrefsThiefStore(this.p);
  final SharedPreferences p;
  @override
  String? read(String key) => p.getString(key);
  @override
  Future<void> write(String key, String value) => p.setString(key, value);
}

class PrefsThiefLedger implements ThiefLedger {
  // [p] is kept so the constructor call in ThiefRuntime does not change.
  PrefsThiefLedger(this.p, {this.onChanged});
  final SharedPreferences p;

  /// Called with the new balance after any credit or debit, so the header chip
  /// and UserProvider can refresh (UserProvider.applyCoinBalance).
  final void Function(int balance)? onChanged;

  MockApi get _api => MockApi.instance;

  @override
  int get balance => _api.coinBalance;

  /// `thief_win:<day>` becomes the wallet row type `thief_win`, and the whole
  /// string is the dedupe id, so a quest paid twice in one day pays once.
  static String _type(String source) => source.split(':').first;

  @override
  Future<int> credit(int coins, String source) async {
    if (coins <= 0) return 0;
    await _api.ensureLoaded();
    final g = _api.creditCoins(
        source: 'thief', sourceId: source, points: coins, type: _type(source));
    if (g.granted > 0) onChanged?.call(g.balance);
    return g.granted;
  }

  @override
  Future<int> debit(int coins, String source) async {
    if (coins <= 0) return 0;
    await _api.ensureLoaded();
    final taken = _api.debitCoins(coins, _type(source));
    if (taken > 0) onChanged?.call(_api.coinBalance);
    return taken;
  }
}
