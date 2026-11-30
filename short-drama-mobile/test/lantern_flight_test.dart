import 'package:drama_now/presentation/drama/widgets/coin_balance_header.dart';
import 'package:drama_now/services/user_provider.dart';
import 'package:drama_now/widgets/app_header.dart';
import 'package:drama_now/widgets/lantern_layer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StubUser extends ChangeNotifier implements UserProvider {
  int coins = 30;
  @override
  void applyCoinBalance(int b) {
    coins = b;
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  testWidgets('tapped lantern: coin flies to the header coin, counter increments after landing', (t) async {
    SharedPreferences.setMockInitialValues({});
    LanternLayer.claimOverride = () async => (coins: 1, balance: 31);
    addTearDown(() => LanternLayer.claimOverride = null);
    final up = _StubUser();
    final key = GlobalKey<State<LanternLayer>>();
    final coinKey = GlobalKey();
    CoinTarget.keys.add(coinKey);
    await t.pumpWidget(ChangeNotifierProvider<UserProvider>.value(
        value: up as UserProvider,
        child: MaterialApp(
            home: Scaffold(
                body: Stack(children: [
          Positioned(top: 40, right: 20, child: KeyedSubtree(key: coinKey, child: const CoinGlyph(size: 14))),
          Consumer<UserProvider>(builder: (_, u, __) => Positioned(top: 40, right: 50, child: Text('${(u as dynamic).coins}'))),
          LanternLayer(key: key, checkEvery: const Duration(hours: 1)),
        ])))));
    expect(find.text('30'), findsOneWidget);
    (key.currentState as dynamic).spawn(force: true);
    await t.pump(const Duration(milliseconds: 50));
    await t.pump(const Duration(seconds: 3));
    await t.tap(find.byKey(const ValueKey('lantern')));
    await t.runAsync(() => Future.delayed(const Duration(milliseconds: 400)));
    await t.pump(const Duration(milliseconds: 50));
    expect(find.text('+1 金币'), findsOneWidget);
    expect(find.text('30'), findsOneWidget, reason: 'not incremented before the coin lands');
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byType(CoinGlyph), findsNWidgets(2)); // header coin + the flying one
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('31'), findsOneWidget);
    CoinTarget.keys.remove(coinKey);
    await t.pump(const Duration(seconds: 3));
    await t.pump(const Duration(seconds: 9));
  });
}
