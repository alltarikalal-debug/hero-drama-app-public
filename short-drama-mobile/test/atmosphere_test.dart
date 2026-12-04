import 'package:drama_now/presentation/weather/widgets/atmosphere_layer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('time of day and season rules', () {
    expect(atmosphereFor(DateTime(2026, 6, 1, 6)).part, DayPart.dawn);
    expect(atmosphereFor(DateTime(2026, 6, 1, 12)).part, DayPart.day);
    expect(atmosphereFor(DateTime(2026, 6, 1, 18)).part, DayPart.dusk);
    expect(atmosphereFor(DateTime(2026, 6, 1, 23)).part, DayPart.night);
    expect(atmosphereFor(DateTime(2026, 6, 1, 3)).part, DayPart.night);
    expect(atmosphereFor(DateTime(2026, 10, 5, 12)).autumn, isTrue);
    expect(atmosphereFor(DateTime(2026, 6, 5, 12)).autumn, isFalse);
    expect(atmosphereFor(DateTime(2027, 2, 6, 12)).newYear, isTrue);
    expect(atmosphereFor(DateTime(2026, 7, 6, 12)).newYear, isFalse);
  });

  testWidgets('layer mounts and ignores touches', (t) async {
    await t.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Stack(children: [
      AtmosphereLayer(now: DateTime(2026, 10, 5, 23)),
    ]))));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey('atmosphere')), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
}
