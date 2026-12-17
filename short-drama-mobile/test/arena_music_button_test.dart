import 'package:drama_now/presentation/arena/arena_lobby_screen.dart';
import 'package:drama_now/presentation/arena/arena_screen.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/widgets/music_mute_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The Arena screens carry their own sound switch, so the floating music button
/// must stay out of them. `hiddenByRoute` covers the normal path (the Arena is
/// pushed above the tabs), but a QA boot that starts on an Arena screen has
/// nothing above the tabs, and the button landed in the Arena header row
/// (screen pass still N_a_2, 1.1.9g).
void main() {
  Future<CharacterService> pumpArena(WidgetTester t, Widget home) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final cs = CharacterService();
    await cs.ready;
    if (cs.current == null) await cs.choose('thunder');
    await t.pumpWidget(MultiProvider(
      providers: [ChangeNotifierProvider<CharacterService>.value(value: cs)],
      child: MaterialApp(home: home),
    ));
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
    return cs;
  }

  testWidgets('the floating music button stays out of the Arena hub',
      (t) async {
    MusicMuteButton.hiddenByScreen.value = false;
    await pumpArena(t, const ArenaScreen());
    expect(MusicMuteButton.hiddenByScreen.value, isTrue,
        reason: 'the floating music button stayed over the Arena hub');
    await t.pumpWidget(const MaterialApp(home: SizedBox()));
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
    expect(MusicMuteButton.hiddenByScreen.value, isFalse,
        reason: 'leaving the Arena left the button hidden everywhere');
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('the floating music button stays out of a QA-booted lobby',
      (t) async {
    MusicMuteButton.hiddenByScreen.value = false;
    await pumpArena(t, const ArenaLobbyScreen());
    expect(MusicMuteButton.hiddenByScreen.value, isTrue,
        reason: 'the floating music button sat in the lobby header row');
    await t.pumpWidget(const MaterialApp(home: SizedBox()));
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
    expect(MusicMuteButton.hiddenByScreen.value, isFalse);
    await t.pump(const Duration(seconds: 1));
  });

  test('the hold is a count: one screen closing keeps the other covered', () {
    MusicMuteButton.hiddenByScreen.value = false;
    MusicMuteButton.holdForScreen();
    MusicMuteButton.holdForScreen();
    MusicMuteButton.releaseForScreen();
    expect(MusicMuteButton.hiddenByScreen.value, isTrue,
        reason: 'one release uncovered the button while a screen still held it');
    MusicMuteButton.releaseForScreen();
    expect(MusicMuteButton.hiddenByScreen.value, isFalse);
    // An extra release cannot drive the count below zero and stick.
    MusicMuteButton.releaseForScreen();
    expect(MusicMuteButton.hiddenByScreen.value, isFalse);
  });
}
