// Danmaku is off, and stays sparse if it is ever switched on.
//
// The layer used to drop a canned phrase or emoji over the video every nine
// seconds by default ("So good", "So hyped", "Iconic scene"): a viewer cannot
// tell that from a real audience, and it sits in the video itself, where no tap
// hides it. Both switches that can turn it on now default to off, and the
// player does not mount the layer at all until one of them is on.
//
// The sparsity rule the old case pinned is kept, not deleted: with the layer
// explicitly enabled it still never shows more than two preset bubbles.
import 'package:drama_now/services/app_config_service.dart';
import 'package:drama_now/widgets/danmaku_layer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('a fresh install draws no danmaku at all', (t) async {
    SharedPreferences.setMockInitialValues({});
    await t.runAsync(() => DanmakuService.instance.load());
    expect(DanmakuService.instance.enabled, isFalse,
        reason: 'the flying-comments switch defaults to on');
    expect(AppConfigService.instance.expDanmaku, isFalse,
        reason: 'the remote danmaku flag defaults to on');
    await t.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: DanmakuLayer(playing: _yes, gap: Duration(seconds: 1)))));
    var seen = 0;
    for (var i = 0; i < 40; i++) {
      await t.pump(const Duration(seconds: 1));
      seen += find.byKey(const Key('danmaku_bubble')).evaluate().length;
    }
    expect(seen, 0,
        reason: 'the layer painted preset reactions with both switches off');
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('switched on, it is still at most two bubbles', (t) async {
    SharedPreferences.setMockInitialValues({});
    await t.runAsync(() => DanmakuService.instance.load());
    AppConfigService.instance.applyExperimentsForTest({'danmakuEnabled': true});
    await t.runAsync(() => DanmakuService.instance.setEnabled(true));
    addTearDown(() {
      AppConfigService.instance.applyExperimentsForTest({});
      return DanmakuService.instance.setEnabled(false);
    });
    await t.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: DanmakuLayer(playing: _yes, gap: Duration(seconds: 1)))));
    var maxSeen = 0;
    for (var i = 0; i < 40; i++) {
      await t.pump(const Duration(seconds: 1));
      final n = find.byKey(const Key('danmaku_bubble')).evaluate().length;
      if (n > maxSeen) maxSeen = n;
    }
    expect(maxSeen, inInclusiveRange(1, 2),
        reason: 'explicitly enabled, the layer should still stay sparse');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 8));
  });
}

bool _yes() => true;
