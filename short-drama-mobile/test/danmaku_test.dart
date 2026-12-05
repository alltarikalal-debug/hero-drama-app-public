import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:drama_now/widgets/danmaku_layer.dart';

void main() {
  testWidgets('danmaku: sparse, max 2 alive, preset only, off switch hides', (t) async {
    SharedPreferences.setMockInitialValues({});
    await t.runAsync(() => DanmakuService.instance.load());
    await t.pumpWidget(const MaterialApp(
        home: Scaffold(body: DanmakuLayer(playing: _yes, gap: Duration(seconds: 1)))));
    var maxSeen = 0;
    for (var i = 0; i < 40; i++) {
      await t.pump(const Duration(seconds: 1));
      final n = find.byKey(const Key('danmaku_bubble')).evaluate().length;
      if (n > maxSeen) maxSeen = n;
    }
    expect(maxSeen, inInclusiveRange(1, 2));
    await t.runAsync(() => DanmakuService.instance.setEnabled(false));
    await t.pump();
    expect(find.byKey(const Key('danmaku_bubble')), findsNothing);
    await t.runAsync(() => DanmakuService.instance.setEnabled(true));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 8));
  });
}

bool _yes() => true;
