// SharedPreferences adapters for the Coin Thief. The balance is the one
// shared ledger_balance key owned by SnakeRepository; the thief never keeps a
// second balance.

import 'package:shared_preferences/shared_preferences.dart';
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
  PrefsThiefLedger(this.p, {this.onChanged});
  final SharedPreferences p;

  /// Called with the new balance after any credit or debit, so the header chip
  /// and UserProvider can refresh (UserProvider.applyCoinBalance).
  final void Function(int balance)? onChanged;

  static const _kBalance = 'ledger_balance';
  static const _kPending = 'ledger_pending';

  @override
  int get balance => p.getInt(_kBalance) ?? 0;

  @override
  Future<void> credit(int coins, String source) async {
    if (coins <= 0) return;
    final b = balance + coins;
    await p.setInt(_kBalance, b);
    // Coins the server has not seen yet, same rule as payLocally.
    await p.setInt(_kPending, (p.getInt(_kPending) ?? 0) + coins);
    onChanged?.call(b);
  }

  @override
  Future<void> debit(int coins, String source) async {
    if (coins <= 0) return;
    final b = (balance - coins).clamp(0, 1 << 30);
    await p.setInt(_kBalance, b);
    final pend = p.getInt(_kPending) ?? 0;
    if (pend > b) await p.setInt(_kPending, b);
    onChanged?.call(b);
  }
}
