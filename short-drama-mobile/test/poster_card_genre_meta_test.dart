// Item 109: on a genre listing every card repeated the genre that is the
// screen's own title. The card keeps the genre everywhere else; the listing
// turns it off. This asserts both directions, so the flag cannot pass by
// suppressing the atom everywhere.
import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/presentation/drama/widgets/series_poster_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

SeriesModel _series() => SeriesModel.fromJson(const {
      'id': 'w',
      'slug': 'w',
      'title': 'Werewolf',
      'coverImageUrl': 'asset:assets/posters/p0001.jpg',
      'totalEpisodes': 10,
      'genreName': 'Werewolf',
    });

Widget host({required bool showGenre}) => MaterialApp(
      home: Sizer(
        builder: (_, __, ___) => Scaffold(
          body: Center(
            child: SeriesPosterCard(
                series: _series(), width: 120, showGenre: showGenre),
          ),
        ),
      ),
    );

String metaText(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(posterMetaKey)).data ?? '';

void main() {
  testWidgets('a genre listing drops the genre from the card meta',
      (tester) async {
    await tester.pumpWidget(host(showGenre: false));
    await tester.pump(const Duration(milliseconds: 50));

    final meta = metaText(tester);
    expect(meta, isNot(contains('Werewolf')),
        reason: 'the card still repeats the screen title: "$meta"');
    expect(meta, contains('10'),
        reason: 'the episode count is the line that does carry information: '
            '"$meta"');
  });

  testWidgets('everywhere else the card still shows the genre',
      (tester) async {
    await tester.pumpWidget(host(showGenre: true));
    await tester.pump(const Duration(milliseconds: 50));

    final meta = metaText(tester);
    expect(meta, contains('Werewolf'),
        reason: 'the flag leaked into the default card: "$meta"');
  });
}
