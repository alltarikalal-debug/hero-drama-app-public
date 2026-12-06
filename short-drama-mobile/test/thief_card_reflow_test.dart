// Defect 119: at 320 the thief card's figure and gap left the text column
// 147px wide, so every line broke mid-phrase. The card has reflowed below 300px
// of its own width since f514925 - figure above the text - but nothing asserted
// it, so the audit could not tell the fix from the defect.
//
// This pins the geometry: at 320 the figure sits above the title, at 412 it sits
// beside it, and in both cases the title has the full card width to itself.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/presentation/thief/thief_card.dart';
import 'package:drama_now/services/thief/coin_thief.dart';
import 'package:drama_now/services/thief/thief_runtime.dart';

void main() {
  tearDown(() => ThiefRuntime.instance.state.value = null);

  Future<void> pumpAt(WidgetTester t, double w) async {
    t.view.physicalSize = Size(w, 640);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    ThiefRuntime.instance.state.value = ThiefState(
        phase: ThiefPhase.active,
        progress: 1,
        needed: 3,
        remaining: const Duration(minutes: 83),
        strikeAt: DateTime.now().add(const Duration(minutes: 83)));
    await t.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child: Padding(
                    padding: const EdgeInsets.all(16), child: const ThiefCard())))));
    await t.pump();
  }

  testWidgets('the card stacks its figure above the text at 320', (t) async {
    await pumpAt(t, 320);
    final card = t.getRect(find.byType(ThiefCard));
    final figure = t.getRect(find.byType(ThiefFigure));
    final title = t.getRect(find.text('THE COIN THIEF IS HERE'));
    expect(figure.bottom, lessThanOrEqualTo(title.top),
        reason: 'at 320 the figure must be above the text, not beside it');
    expect(title.width, greaterThan(card.width * 0.7),
        reason: 'the title must get the card width, not a 147px column');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 30));
  });

  testWidgets('the card keeps its figure beside the text at 412', (t) async {
    await pumpAt(t, 412);
    final figure = t.getRect(find.byType(ThiefFigure));
    final title = t.getRect(find.text('THE COIN THIEF IS HERE'));
    expect(figure.right, lessThanOrEqualTo(title.left + 1),
        reason: 'at 412 the figure belongs beside the text');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 30));
  });
}
