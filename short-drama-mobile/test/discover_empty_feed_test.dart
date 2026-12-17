// Item 114: Home with an empty feed has to say something.
//
// Every child of the Home list except the sections themselves is fixed chrome
// (play button, task card, arena entry, genre chips, sponsor strip), so with
// zero sections the list ended after the chrome and the viewer got a few
// hundred pixels of nothing with no word. This asserts the empty branch says
// "Nothing here yet", and that it is absent as soon as there is one section.
import 'package:drama_now/models/drama/content_type.dart';
import 'package:drama_now/models/drama/home_section_model.dart';
import 'package:drama_now/presentation/drama/discover_content.dart';
import 'package:drama_now/providers/drama/drama_providers.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:provider/provider.dart' as p;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

Widget host(List<HomeSectionModel> sections) {
  return ProviderScope(
    overrides: [
      homeFeedProvider.overrideWith((ref) async => sections),
    ],
    // Home mounts the companion banner, which reads CharacterService through
    // the provider package; without it the screen throws before the empty
    // branch is reached and the test would be measuring the harness.
    child: p.ChangeNotifierProvider<CharacterService>(
      create: (_) => CharacterService(),
      child: Sizer(
        builder: (_, __, ___) =>
            const MaterialApp(home: Scaffold(body: DiscoverContent())),
      ),
    ),
  );
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  testWidgets('an empty feed tells the viewer instead of showing blank space',
      (tester) async {
    await tester.pumpWidget(host(const []));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Nothing here yet'), findsOneWidget,
        reason: 'Home with zero sections rendered no word to the viewer');
  });

  testWidgets('the empty line is gone once there is a section',
      (tester) async {
    await tester.pumpWidget(host([
      const HomeSectionModel(
        id: 's1',
        slug: 's1',
        title: 'Because you watched',
        sectionType: SectionType.forYou,
        items: [],
      ),
    ]));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Nothing here yet'), findsNothing,
        reason: 'the empty line was drawn on a feed that has a section');
  });
}
