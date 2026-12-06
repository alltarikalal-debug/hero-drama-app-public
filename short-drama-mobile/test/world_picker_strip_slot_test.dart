// The compact world strip's slot was a hard-coded 92 px: 16 vertical padding,
// 2 border, a 46 px icon box, a 4 px gap and one 24 px label line box, which
// is 92 at 1.0 text. It was computed for 1.0 and never asked the scaler, so at
// 200% the label line doubled inside a slot that had not moved and the card
// overflowed by 10.0 px at 320x568, 320x640 and 360x640.
//
// 412x915 stayed clean for the wrong reason: at 915 the picker takes the Wrap
// branch, which imposes no height at all. That clean line was never evidence
// about this widget.
//
// The slot is now 68 fixed plus textScalerOf(context).scale(24). This test pins
// both ends: exactly 92 at 1.0 so nothing moves at normal text, and no overflow
// at 2.0 with the strip still one row and the edge fade still on the edge.
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/widgets/world_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

bool _inside(Rect outer, Rect inner) =>
    inner.left >= outer.left - 0.5 &&
    inner.top >= outer.top - 0.5 &&
    inner.right <= outer.right + 0.5 &&
    inner.bottom <= outer.bottom + 0.5;

Widget _host({required Size size, required double scale}) =>
    ChangeNotifierProvider<CharacterService>(
      create: (_) => CharacterService(),
      child: MaterialApp(
        // Inside the app, so the scaler is the one the picker actually reads.
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(size: size, textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: const Scaffold(body: SingleChildScrollView(child: WorldPicker())),
      ),
    );

/// Mounts the picker and returns every error the framework reported, so an
/// overflow is caught as a string the way the 200% survey catches it.
Future<List<String>> _mount(WidgetTester t,
    {required Size size, required double scale}) async {
  final errors = <String>[];
  final previous = FlutterError.onError;
  FlutterError.onError = (details) => errors.add(details.toString());
  try {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(_host(size: size, scale: scale));
    // The picker animates its companion and its glow, so settle by hand.
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 120));
      t.takeException();
    }
  } finally {
    FlutterError.onError = previous;
  }
  return errors;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('the strip slot is exactly 92 at 1.0 text', (t) async {
    final errors = await _mount(t, size: const Size(320, 568), scale: 1.0);
    expect(errors.where((e) => e.contains('overflowed by')), isEmpty,
        reason: 'the picker overflowed at normal text');
    final strip = t.getSize(find.byType(ListView));
    expect(strip.height, closeTo(92, 0.01),
        reason: 'the slot moved at 1.0 text; it is supposed to be unchanged');
  });

  for (final size in const [Size(320, 568), Size(320, 640), Size(360, 640)]) {
    final label = '${size.width.toInt()}x${size.height.toInt()}';
    testWidgets('the card does not overflow at 200% text on $label',
        (t) async {
      final errors = await _mount(t, size: size, scale: 2.0);
      final overflows =
          errors.where((e) => e.contains('overflowed by')).toList();
      expect(overflows, isEmpty,
          reason: 'the strip card still overflows at 200% on $label: '
              '${overflows.map((e) => e.split('\n').first).join('; ')}');

      // One row: the slot grew for the label, not into a second row.
      final strip = t.getSize(find.byType(ListView));
      expect(strip.height, closeTo(116, 0.01),
          reason: 'at 2.0 the slot should be 68 + 2 x 24 = 116');
      expect(strip.height, lessThan(size.height),
          reason: 'the strip took the whole screen, so it is not one row');

      // The fade is the affordance for a strip that continues; a slot that
      // grew must not push it off the card it is fading.
      final more = find.byKey(const Key('world_picker_more'));
      expect(more, findsOneWidget,
          reason: 'the strip continues at $label but nothing says so');
      expect(t.getSize(more).height, closeTo(strip.height, 0.01),
          reason: 'the fade is shorter than the strip it fades');

      // A slot that grew enough to stop the error while still pushing the name
      // past the card would pass an overflow check and still fail a viewer. In
      // this branch a chip carries its artwork and its name and nothing else
      // (showSub is false), so the name is the line that has to stay inside.
      // The strip is a lazy horizontal ListView, so a chip off the right edge
      // is not in the tree at all. Walk it into view before asking anything
      // about it, or this asserts on a widget that was never built.
      final stripScrollable = find.descendant(
          of: find.byType(WorldPicker), matching: find.byType(Scrollable));
      for (final c in CharacterService.all) {
        final card = find.byKey(ValueKey('world-card-${c.id}'));
        await t.scrollUntilVisible(card, 74, scrollable: stripScrollable.first);
        await t.pump(const Duration(milliseconds: 120));
        expect(card, findsOneWidget, reason: 'chip ${c.id} is not mounted');
        final cardRect = t.getRect(card);
        final name =
            find.descendant(of: card, matching: find.text(c.name.split(' ').first));
        expect(name, findsOneWidget,
            reason: 'the name of ${c.id} is not in the tree on $label');
        final nameRect = t.getRect(name);
        expect(_inside(cardRect, nameRect), isTrue,
            reason: 'the name of ${c.id} sits outside its own card at 200% on '
                '$label: name $nameRect, card $cardRect');
      }

      // The classic card is the one that carries two lines in this branch, and
      // both of them are the reason the control exists.
      final classic = find.byKey(const ValueKey('world-card-classic'));
      expect(classic, findsOneWidget, reason: 'the classic card is not mounted');
      final classicRect = t.getRect(classic);
      final lines = find.descendant(of: classic, matching: find.byType(Text));
      expect(lines.evaluate().length, greaterThanOrEqualTo(2),
          reason: 'the classic card lost its second line on $label');
      for (final line in lines.evaluate()) {
        final rect = t.getRect(find.byWidget(line.widget));
        expect(_inside(classicRect, rect), isTrue,
            reason: 'a classic card line sits outside the card at 200% on '
                '$label: line $rect, card $classicRect');
      }
    });
  }
}
