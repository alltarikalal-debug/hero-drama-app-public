// Item 142: the world picker strip scrolls sideways with nothing on screen
// saying so.
//
// On a 320-wide phone the compact layout shows the worlds as a horizontal
// strip: five 74 px cards plus four 8 px gaps need 402 px, so 130 px of the
// row sits off screen with no affordance. A card cut at the edge reads as a
// layout mistake rather than as "there is more this way".
//
// The strip now carries an edge fade and a chevron whenever its content is
// wider than the space it has.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/auth/login_screen.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/widgets/world_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _FakeAuth implements AuthActions {
  @override
  Future<void> signInEmail(String email, String password) async {}
  @override
  Future<void> registerEmail({
    required String name,
    required String email,
    required String password,
  }) async {}
  @override
  Future<bool> signInGoogle() async => true;
  @override
  Future<bool> signInApple() async => true;
  @override
  Future<bool> signInGuest() async => true;
  @override
  Future<bool> sendPasswordReset(String email) async => true;
}

Widget _harness(Locale locale) => ChangeNotifierProvider<CharacterService>(
      create: (_) => CharacterService(),
      child: MaterialApp(
        theme: ThemeData.dark(useMaterial3: true),
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: LoginScreen(actions: _FakeAuth()),
      ),
    );

void main() {
  for (final locale in const [Locale('en'), Locale('zh')]) {
    testWidgets('the strip says it continues at 320 wide (${locale.languageCode})',
        (t) async {
      t.view.physicalSize = const Size(320, 568);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.reset);

      await t.pumpWidget(_harness(locale));
      // The picker animates the companion, so pumpAndSettle never settles.
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 120));
        t.takeException();
      }

      final picker = find.byType(WorldPicker);
      expect(picker, findsOneWidget);

      // The strip really does overflow: five cards of 74 plus four 8 px gaps.
      final list = find.descendant(of: picker, matching: find.byType(Scrollable));
      expect(list, findsOneWidget, reason: 'no horizontal strip at 320 wide');
      final state = t.state<ScrollableState>(list);
      expect(state.position.maxScrollExtent, greaterThan(0),
          reason: 'the strip is expected to overflow at 320 wide');

      // And it says so.
      expect(find.byKey(const Key('world_picker_more')), findsOneWidget,
          reason: 'nothing on screen says the strip continues');

      // Scrolled to the end there is nothing past the edge, so the chevron and
      // its fade go away instead of pointing at a wall.
      state.position.jumpTo(state.position.maxScrollExtent);
      await t.pump();
      expect(find.byKey(const Key('world_picker_more')), findsNothing,
          reason: 'the strip still promises more at its end');

      // Scrolled back, it returns.
      state.position.jumpTo(0);
      await t.pump();
      expect(find.byKey(const Key('world_picker_more')), findsOneWidget,
          reason: 'the affordance did not come back when the strip returned');
    });
  }
}
