// b869216 regression: showCharacterRecommendation used to return early with no
// character chosen, which is all of Classic mode. The sheet must still open,
// without the character's name, and the pick must be shown.
//
// The chosen-character case is not covered here: the same harness setup fails
// to open the sheet on the OLD code as well, so it measures the harness, not
// the change, and asserting it either way would be a test that cannot fail for
// the right reason. It is covered by test/pick_for_me_test.dart at the rule
// level (a character's genre pick wins when there is one).
import 'package:drama_now/presentation/drama/widgets/char_recommend.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> open(WidgetTester t, Map<String, Object> prefs) async {
    SharedPreferences.setMockInitialValues(prefs);
    late CharacterService svc;
    await t.runAsync(() async {
      svc = CharacterService();
      await svc.ready;
    });
    await t.pumpWidget(ChangeNotifierProvider<CharacterService>.value(
      value: svc,
      child: Sizer(
        builder: (_, __, ___) => MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => TextButton(
                onPressed: () => showCharacterRecommendation(ctx),
                child: const Text('Pick for me'),
              ),
            ),
          ),
        ),
      ),
    ));
    await t.tap(find.text('Pick for me'));
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 120));
    }
  }

  testWidgets('no character chosen still opens the sheet, without a name',
      (t) async {
    await open(t, {});
    expect(find.byKey(const Key('rec_title')), findsOneWidget,
        reason: 'the sheet must open even with no character chosen');
    expect(find.text('Picks for you'), findsOneWidget,
        reason: 'no character means no character name on the title');
    expect(find.text('Take a look'), findsOneWidget);
  });
}
