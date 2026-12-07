// INST-10 Wave 1, batch 3: Coin Thief.
//
// The thief keeps no wallet of its own: it moves the one balance the app
// already shows, and every movement carries a source string that doubles as
// the dedupe id, so a quest paid twice in one day pays once. These tests pin
// the store the quest state lives in and the ledger that moves the coins.

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:drama_now/services/api/mock_api.dart';
import 'package:drama_now/services/thief/thief_prefs.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await MockApi.instance.ensureLoaded();
  });

  group('the store', () {
    test('keeps what it is given and reports a missing key as null', () async {
      final prefs = await SharedPreferences.getInstance();
      final store = PrefsThiefStore(prefs);
      expect(store.read('thief_state'), isNull);
      await store.write('thief_state', '{"day":"2026-12-05"}');
      expect(store.read('thief_state'), '{"day":"2026-12-05"}');
      await store.write('thief_state', '{"day":"2026-12-06"}');
      expect(store.read('thief_state'), '{"day":"2026-12-06"}');
    });
  });

  group('the ledger', () {
    test('reads the one balance the rest of the app shows', () async {
      final prefs = await SharedPreferences.getInstance();
      final ledger = PrefsThiefLedger(prefs);
      expect(ledger.balance, MockApi.instance.coinBalance);
    });

    test('a win credits the wallet and reports the new balance', () async {
      final prefs = await SharedPreferences.getInstance();
      int? reported;
      final ledger = PrefsThiefLedger(prefs, onChanged: (b) => reported = b);
      final before = ledger.balance;

      await ledger.credit(50, 'thief_win:2026-12-05');

      expect(ledger.balance, before + 50);
      expect(reported, ledger.balance);
    });

    test('the same win cannot be paid twice', () async {
      final prefs = await SharedPreferences.getInstance();
      final ledger = PrefsThiefLedger(prefs);
      await ledger.credit(50, 'thief_win:2026-12-05');
      final afterFirst = ledger.balance;

      await ledger.credit(50, 'thief_win:2026-12-05');
      expect(ledger.balance, afterFirst,
          reason: 'the same source paid twice in one day');

      await ledger.credit(50, 'thief_win:2026-12-06');
      expect(ledger.balance, afterFirst + 50,
          reason: 'a new day is a new win');
    });

    test('a credit of nothing does nothing', () async {
      final prefs = await SharedPreferences.getInstance();
      int calls = 0;
      final ledger = PrefsThiefLedger(prefs, onChanged: (_) => calls++);
      final before = ledger.balance;
      await ledger.credit(0, 'thief_win:2026-12-05');
      expect(ledger.balance, before);
      expect(calls, 0);
    });

    test('a theft takes coins and never takes more than the wallet holds',
        () async {
      final prefs = await SharedPreferences.getInstance();
      final ledger = PrefsThiefLedger(prefs);
      final before = ledger.balance;
      expect(before, greaterThan(0), reason: 'no balance to steal from');

      await ledger.debit(20, 'thief_lost:2026-12-05');
      expect(ledger.balance, before - 20);

      await ledger.debit(before * 10, 'thief_lost:2026-12-06');
      expect(ledger.balance, greaterThanOrEqualTo(0));
      expect(ledger.balance, lessThan(20),
          reason: 'an oversized theft did not drain the wallet');
    });

    test('a debit of nothing does nothing', () async {
      final prefs = await SharedPreferences.getInstance();
      final ledger = PrefsThiefLedger(prefs);
      final before = ledger.balance;
      await ledger.debit(0, 'thief_lost:2026-12-05');
      expect(ledger.balance, before);
    });
  });
}
