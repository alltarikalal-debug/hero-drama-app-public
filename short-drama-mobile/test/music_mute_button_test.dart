import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:drama_now/services/media/audio_service.dart';
import 'package:drama_now/widgets/music_mute_button.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('one tap mutes and unmutes music; hidden in player', (t) async {
    SharedPreferences.setMockInitialValues({});
    final a = AudioService();
    a.releaseSplash();
    await t.pump(const Duration(seconds: 3));
    await t.pumpWidget(MaterialApp(
        home: Stack(children: const [MusicMuteButton()])));
    await t.pump();
    expect(find.byKey(const ValueKey('music-mute-button')), findsOneWidget);
    expect(a.musicMuted, isFalse);
    await t.tap(find.byKey(const ValueKey('music-mute-button')));
    await t.pump();
    expect(a.musicMuted, isTrue);
    expect(find.byIcon(Icons.music_off_rounded), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('music-mute-button')));
    await t.pump();
    expect(a.musicMuted, isFalse);
    a.enterPlayer();
    await t.pump();
    expect(find.byKey(const ValueKey('music-mute-button')), findsNothing);
    await t.pump(const Duration(seconds: 3));
  });
}
