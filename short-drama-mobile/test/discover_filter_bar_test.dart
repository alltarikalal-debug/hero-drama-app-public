// Item 7: the duration / language / status filter bar over catalogue results.
//
// The rules themselves are pure and covered by test/mood_rows_test.dart. This
// covers the half a viewer touches: the chips are on screen above the results,
// tapping one narrows the posters underneath, and a filter combination that
// matches nothing says so instead of leaving an empty gap.
import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/presentation/drama/discover_content.dart';
import 'package:drama_now/presentation/drama/widgets/series_poster_card.dart';
import 'package:drama_now/providers/drama/drama_providers.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

SeriesModel series({
  required String id,
  required int episodes,
  String language = 'en',
  bool completed = true,
}) =>
    SeriesModel(
      id: id,
      slug: id,
      title: 'Title $id',
      totalEpisodes: episodes,
      language: language,
      isCompleted: completed,
    );

// 5 min, 76 min, 190 min at the measured 76 s average episode.
final short = series(id: 'short', episodes: 4);
final medium = series(id: 'medium', episodes: 60);
final long = series(id: 'long', episodes: 150);

Widget host(List<SeriesModel> items) {
  return ProviderScope(
    overrides: [
      discoverGenreChipProvider.overrideWith((ref) => 'g1'),
      categorySeriesSortedProvider.overrideWith((ref, key) async => items),
      homeFeedProvider.overrideWith((ref) async => []),
    ],
    // Home mounts the companion banner, which reads CharacterService through
    // the provider package.
    child: p.ChangeNotifierProvider<CharacterService>(
      create: (_) => CharacterService(),
      child: Sizer(
        builder: (_, __, ___) =>
            const MaterialApp(home: Scaffold(body: DiscoverContent())),
      ),
    ),
  );
}

Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('the filter bar sits above the catalogue results', (tester) async {
    tester.view.physicalSize = const Size(2400, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(host([short, medium, long]));
    await settle(tester);

    expect(find.byKey(const Key('genre_results')), findsOneWidget);
    expect(find.byKey(const Key('filter_chips')), findsOneWidget);
    expect(find.byType(SeriesPosterCard), findsNWidgets(3));
  });

  testWidgets('choosing a length narrows the posters underneath', (tester) async {
    tester.view.physicalSize = const Size(2400, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(host([short, medium, long]));
    await settle(tester);

    await tester.tap(find.text('≤ 1 hour'));
    await tester.pumpAndSettle();
    // Only the 5-minute series fits inside an hour.
    expect(find.byType(SeriesPosterCard), findsOneWidget);
    expect(find.text('Title short'), findsOneWidget);

    await tester.tap(find.text('≤ 2 hours'));
    await tester.pumpAndSettle();
    expect(find.byType(SeriesPosterCard), findsNWidgets(2));

    await tester.tap(find.text('Length: any'));
    await tester.pumpAndSettle();
    expect(find.byType(SeriesPosterCard), findsNWidgets(3));
  });

  // The chips live in a horizontal list, so a chip past the right edge is not
  // built at all; this test needs the whole row on screen to tap Status/EN/ZH.
  testWidgets('status and language chips narrow the results too', (tester) async {
    tester.view.physicalSize = const Size(2400, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final releasing = series(id: 'releasing', episodes: 4, completed: false);
    final chinese = series(id: 'chinese', episodes: 4, language: 'zh');
    await tester.pumpWidget(host([short, releasing, chinese]));
    await settle(tester);

    await tester.tap(find.text('Complete'));
    await tester.pumpAndSettle();
    expect(find.byType(SeriesPosterCard), findsNWidgets(2));

    await tester.tap(find.text('ZH'));
    await tester.pumpAndSettle();
    expect(find.byType(SeriesPosterCard), findsOneWidget);
    expect(find.text('Title chinese'), findsOneWidget);
  });

  testWidgets('a filter combination that matches nothing says so',
      (tester) async {
    tester.view.physicalSize = const Size(2400, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(host([long]));
    await settle(tester);

    await tester.tap(find.text('≤ 1 hour'));
    await tester.pumpAndSettle();
    expect(find.byType(SeriesPosterCard), findsNothing);
    expect(find.text('No series match these filters'), findsOneWidget);
  });
}
