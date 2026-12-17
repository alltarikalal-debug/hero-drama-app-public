// Item 171: switching tabs from a page that shows the companion threw
// "setState() or markNeedsBuild() called when widget tree was locked".
// _CharacterPeekState.dispose wrote CharacterPeek.visible while the tree was
// unmounting, and the tabs listen to that notifier with a ValueListenableBuilder
// that is an ancestor of the peek. In release the write still landed on the
// notifier during unmount, so the reserved band kept its old value.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:drama_now/presentation/character/widgets/character_peek.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/widgets/bubble_keepout.dart';

Widget tabsLike(CharacterService svc, {required bool withPeek}) =>
    ChangeNotifierProvider.value(
      value: svc,
      child: MaterialApp(
        home: Scaffold(
          body: ValueListenableBuilder<bool>(
            valueListenable: CharacterPeek.visible,
            builder: (_, up, __) => AnimatedPadding(
              duration: Duration.zero,
              padding: EdgeInsets.only(bottom: up ? CharacterPeek.reservedHeight : 0),
              child: SizedBox(
                height: 300,
                child: withPeek
                    ? const PeekBand(
                        child: CharacterPeek(
                            line: 'Hi there', stay: Duration(seconds: 30)))
                    : const SizedBox(),
              ),
            ),
          ),
        ),
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('leaving a tab unmounts the companion with no locked-tree error',
      (t) async {
    SharedPreferences.setMockInitialValues(
        {'character_choice': CharacterService.all.first.id});
    final svc = CharacterService();
    await svc.choose(CharacterService.all.first.id);
    CharacterPeek.visible.value = false;

    await t.pumpWidget(tabsLike(svc, withPeek: true));
    await t.pump(const Duration(milliseconds: 800));
    expect(CharacterPeek.visible.value, isTrue,
        reason: 'the peek is on screen, so the tab has reserved the band');

    // The tab switch: the peek leaves the tree while the notifier's listener
    // is still an ancestor in that same frame.
    await t.pumpWidget(tabsLike(svc, withPeek: false));
    expect(t.takeException(), isNull,
        reason: 'writing the notifier during unmount is the 171 exception');
    await t.pump();
    expect(CharacterPeek.visible.value, isFalse,
        reason: 'the band must be released, not left reserved on the new tab');
    expect(BubbleKeepOut.hasPeekBand, isFalse);
  });
}
