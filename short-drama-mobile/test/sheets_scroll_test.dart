// The four sheets that could not scroll (defect: the missing-scroll sweep).
// Each was a Column(mainAxisSize.min) inside showModalBottomSheet with no
// isScrollControlled and no scroll view, so at 320 with long Chinese copy the
// bottom of the content sat below the sheet's 9/16 cap with no way to reach it.
//
// Two of the four are opened here for real - the thief history sheet and the
// hero share sheet - and asserted to contain a scroll view. The other two
// (character recommend, character peek) need a drama-service fixture to open;
// for them, and as a guard for all four, the last case checks the source: every
// showModalBottomSheet in these files is scroll-controlled and wraps its content
// in a scroll view.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/presentation/thief/thief_card.dart';
import 'package:drama_now/services/hero/share_service.dart';

void main() {
  Future<void> pumpHost(WidgetTester t, void Function(BuildContext) open) async {
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (ctx) => Center(
            child: TextButton(
                onPressed: () => open(ctx), child: const Text('open')),
          ),
        ),
      ),
    ));
    await t.tap(find.text('open'));
    await t.pumpAndSettle(const Duration(milliseconds: 300));
  }

  testWidgets('the thief history sheet scrolls', (t) async {
    await pumpHost(t, (ctx) => showThiefHistory(ctx));
    expect(find.byType(SingleChildScrollView), findsWidgets,
        reason: 'the thief history sheet must scroll at 320');
    expect(t.takeException(), isNull);
  });

  testWidgets('the share sheet scrolls', (t) async {
    await pumpHost(t,
        (ctx) => HeroShare.showSheet(ctx, title: "A show", seriesId: "p0001"));
    expect(find.byType(SingleChildScrollView), findsWidgets,
        reason: 'the share sheet must scroll at 320');
    expect(t.takeException(), isNull);
  });

  test('every sheet in the four files is scroll-controlled and scrolls', () {
    const files = [
      'lib/presentation/thief/thief_card.dart',
      'lib/presentation/drama/widgets/char_recommend.dart',
      'lib/presentation/character/widgets/character_peek.dart',
      'lib/services/hero/share_service.dart',
    ];
    for (final f in files) {
      final src = File(f).readAsStringSync();
      final calls = RegExp(r'showModalBottomSheet(<[^>]*>)?\(').allMatches(src);
      expect(calls, isNotEmpty, reason: '$f has no sheet');
      for (final m in calls) {
        // The argument block of this call.
        var depth = 0;
        var i = m.end - 1;
        for (; i < src.length; i++) {
          if (src[i] == '(') depth++;
          if (src[i] == ')') {
            depth--;
            if (depth == 0) break;
          }
        }
        final block = src.substring(m.end, i);
        expect(block.contains('isScrollControlled: true'), isTrue,
            reason: '$f: a sheet is not scroll-controlled');
        expect(block.contains('SingleChildScrollView'), isTrue,
            reason: '$f: a sheet has no scroll view');
      }
    }
  });
}
