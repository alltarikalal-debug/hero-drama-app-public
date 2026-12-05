import 'package:drama_now/models/drama/genre_model.dart';
import 'package:drama_now/presentation/drama/widgets/genre_filter_chips.dart';
import 'package:drama_now/providers/drama/drama_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

// The row the visual lane rendered on the home screen: about 34dp tall at 320,
// with the last chip cut at the right edge. "Kids / Family" is the two-word
// label it had to fit.
const _genres = [
  GenreModel(id: 'g1', slug: 'romance', name: 'Romance'),
  GenreModel(id: 'g2', slug: 'revenge', name: 'Revenge'),
  GenreModel(id: 'g3', slug: 'kids', name: 'Kids / Family'),
  GenreModel(id: 'g4', slug: 'ceo', name: 'CEO'),
];

const _row = Key('genre_chips');

ProviderContainer _pump(WidgetTester t, Size size,
    {List<GenreModel> genres = _genres}) {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  final container = ProviderContainer(overrides: [
    dramaGenresProvider.overrideWith((ref) async => genres),
  ]);
  addTearDown(container.dispose);
  return container;
}

Future<void> _show(WidgetTester t, ProviderContainer container) async {
  await t.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: Sizer(
      builder: (_, __, ___) =>
          const MaterialApp(home: Scaffold(body: GenreFilterChips())),
    ),
  ));
  await t.pump(const Duration(milliseconds: 100));
}

/// The row as it was before the fix: a fixed SizedBox(height: 5.h) around a
/// horizontal ListView. Kept as the control - if this ever measures 48dp or
/// more at 320, the assertion below stops proving anything.
class _OldRow extends StatelessWidget {
  const _OldRow();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 5.h,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: 4.w),
        children: [
          for (final g in _genres)
            Padding(
              padding: EdgeInsets.only(right: 2.w),
              child: ChoiceChip(
                label: Text(g.name),
                labelStyle: TextStyle(fontSize: 11.sp),
                selected: false,
                onSelected: (_) {},
              ),
            ),
        ],
      ),
    );
  }
}

void main() {
  testWidgets('the row clears the 48dp target at 320 and at 412', (t) async {
    for (final size in const [Size(320, 640), Size(412, 915)]) {
      final c = _pump(t, size);
      await _show(t, c);
      final row = t.getSize(find.byKey(_row));
      expect(row.height, greaterThanOrEqualTo(48),
          reason: 'row is ${row.height}dp tall at ${size.width} wide');
      expect(row.width, size.width,
          reason: 'the row still spans the screen width at ${size.width}');
      expect(t.takeException(), isNull);
    }
  });

  testWidgets('control: the fixed 5.h box was under the minimum', (t) async {
    final c = _pump(t, const Size(320, 640));
    await t.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: Sizer(
          builder: (_, __, ___) =>
              const MaterialApp(home: Scaffold(body: _OldRow()))),
    ));
    await t.pump();
    final old = t.getSize(find.byType(ListView));
    expect(old.height, lessThan(48),
        reason: 'the control only means something while the old fixed box '
            'fails the 48dp floor; it measured ${old.height}dp');
  });

  testWidgets('the row scrolls, so the cut chip is an affordance', (t) async {
    final c = _pump(t, const Size(320, 640));
    await _show(t, c);

    final last = find.byType(ChoiceChip).last;
    final before = t.getRect(last);
    expect(before.right, greaterThan(320),
        reason: 'the row should overflow at 320 so there is something to scroll');

    await t.drag(find.byKey(_row), const Offset(-400, 0));
    await t.pumpAndSettle();

    final after = t.getRect(last);
    expect(after.left, lessThan(before.left),
        reason: 'the drag did not move the row: it is not scrollable');
    expect(after.right, lessThanOrEqualTo(320),
        reason: 'after scrolling the last chip should be inside the screen');
    expect(t.takeException(), isNull);
  });

  testWidgets('a tap 2dp inside the top edge still hits the chip', (t) async {
    final c = _pump(t, const Size(320, 640));
    await _show(t, c);

    final chip = t.getRect(find.byType(ChoiceChip).at(1));
    await t.tapAt(Offset(chip.center.dx, chip.top + 2));
    await t.pump();

    expect(c.read(discoverGenreChipProvider), _genres[0].id,
        reason: 'the top 2dp of the chip is inside the tap target');
  });

  testWidgets('the two-word label stays on one line at 320', (t) async {
    final c = _pump(t, const Size(320, 640));
    await _show(t, c);

    // Bring it into view first; it starts past the right edge.
    await t.drag(find.byKey(_row), const Offset(-400, 0));
    await t.pumpAndSettle();

    final label = find.text('Kids / Family');
    expect(label, findsOneWidget);
    // One line means the two-word label is exactly as tall as a one-word label;
    // a wrap would make it roughly twice as tall.
    final twoWord = t.getSize(label).height;
    final oneWord = t.getSize(find.text('Romance')).height;
    expect(twoWord, closeTo(oneWord, 0.5),
        reason: 'the two-word label wrapped: $twoWord tall against $oneWord '
            'for a one-word label');
    expect(twoWord, lessThan(t.getSize(find.byKey(_row)).height),
        reason: 'the label is taller than the row and would be clipped');
    expect(t.takeException(), isNull);
  });

  testWidgets('a larger text scale grows the row instead of clipping it',
      (t) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final c = ProviderContainer(overrides: [
      dramaGenresProvider.overrideWith((ref) async => _genres),
    ]);
    addTearDown(c.dispose);
    await t.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: Sizer(
        builder: (_, __, ___) => MaterialApp(
          home: MediaQuery.withClampedTextScaling(
            minScaleFactor: 2.0,
            maxScaleFactor: 2.0,
            child: const Scaffold(body: GenreFilterChips()),
          ),
        ),
      ),
    ));
    await t.pump(const Duration(milliseconds: 100));

    expect(t.getSize(find.byKey(_row)).height, greaterThanOrEqualTo(48));
    expect(t.takeException(), isNull);
    expect(find.text('Kids / Family'), findsOneWidget);
  });

  // Behaviour pinned by the extraction commit: the move out of
  // discover_content.dart changed nothing a user can see or tap.
  testWidgets('the row lists All plus the genres the provider returns',
      (t) async {
    // Two genres, so every chip is on screen: the pre-fix row built its chips
    // lazily and only laid out what fit.
    final shown = _genres.sublist(0, 2);
    final c = _pump(t, const Size(320, 640), genres: shown);
    await _show(t, c);

    expect(find.byKey(_row), findsOneWidget);
    expect(find.byType(ChoiceChip), findsNWidgets(shown.length + 1));
    expect(find.text('All'), findsOneWidget);
    for (final g in shown) {
      expect(find.text(g.name), findsOneWidget);
    }
    expect(t.takeException(), isNull);
  });

  testWidgets('tapping a genre chip selects it, and All clears it', (t) async {
    final c = _pump(t, const Size(320, 640));
    await _show(t, c);
    expect(c.read(discoverGenreChipProvider), isNull);

    await t.tap(find.byType(ChoiceChip).at(1));
    await t.pump();
    expect(c.read(discoverGenreChipProvider), _genres[0].id);

    await t.tap(find.byType(ChoiceChip).first);
    await t.pump();
    expect(c.read(discoverGenreChipProvider), isNull);
  });

  testWidgets('an empty catalogue draws nothing', (t) async {
    final c = _pump(t, const Size(320, 640), genres: const <GenreModel>[]);
    await _show(t, c);

    expect(find.byKey(_row), findsNothing);
    expect(find.byType(ChoiceChip), findsNothing);
  });
}
