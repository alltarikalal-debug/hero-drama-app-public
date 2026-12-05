import 'package:drama_now/models/drama/genre_model.dart';
import 'package:drama_now/presentation/drama/widgets/genre_filter_chips.dart';
import 'package:drama_now/providers/drama/drama_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

const _genres = [
  GenreModel(id: 'g1', slug: 'romance', name: 'Romance'),
  GenreModel(id: 'g2', slug: 'revenge', name: 'Revenge'),
  GenreModel(id: 'g3', slug: 'kids', name: 'Kids / Family'),
  GenreModel(id: 'g4', slug: 'ceo', name: 'CEO'),
];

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

// Behaviour of the row, pinned before it is moved out of discover_content.dart:
// the extraction is meant to change nothing a user can see or tap.
void main() {
  testWidgets('the row lists All plus the genres the provider returns',
      (t) async {
    // Two genres, so every chip is on screen: the old row built its chips
    // lazily and only laid out what fit.
    final shown = _genres.sublist(0, 2);
    final c = _pump(t, const Size(320, 640), genres: shown);
    await _show(t, c);

    expect(find.byKey(const Key('genre_chips')), findsOneWidget);
    expect(find.byType(ChoiceChip), findsNWidgets(shown.length + 1));
    expect(find.text('All'), findsOneWidget);
    for (final g in shown) {
      expect(find.text(g.name), findsOneWidget);
    }
    expect(t.takeException(), isNull);
  });

  testWidgets('tapping a genre chip selects it, and All clears it',
      (t) async {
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
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final c = ProviderContainer(overrides: [
      dramaGenresProvider.overrideWith((ref) async => const <GenreModel>[]),
    ]);
    addTearDown(c.dispose);
    await _show(t, c);

    expect(find.byKey(const Key('genre_chips')), findsNothing);
    expect(find.byType(ChoiceChip), findsNothing);
  });
}
