// Portrait everywhere, at every layer that can decide it.
//
// Three things can rotate this app and all three have to say portrait:
// Android's activity, iOS's supported-orientation list, and Flutter's own
// SystemChrome lock. The iOS list was the one that did not: it offered both
// landscapes, so the launch window and the first frame could come up sideways
// before the Dart lock took effect. It is portrait-only now, iPhone and iPad.
//
// The player is the usual suspect, so this also pins that it never asks for an
// orientation of its own: it goes immersive, which is system UI, not rotation.
//
// Run it alone with:
//   flutter test test/orientation_lock_test.dart

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String path) => File(path).readAsStringSync();

/// Every `.dart` under lib/, for the "nobody else unlocks it" case.
Iterable<File> _libDart() => Directory('lib')
    .listSync(recursive: true)
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'));

void main() {
  test('the Android activity is portrait', () {
    final manifest = _read('android/app/src/main/AndroidManifest.xml');
    final activity = RegExp(r'<activity[\s\S]*?>').allMatches(manifest).map((m) => m.group(0)!).toList();
    expect(activity, isNotEmpty, reason: 'the scanner must find the activity');
    final main = activity.firstWhere((a) => a.contains('MainActivity'));
    expect(main, contains('android:screenOrientation="portrait"'));
    expect(main, isNot(contains('landscape')));
  });

  test('iOS supports portrait and nothing else', () {
    final plist = _read('ios/Runner/Info.plist');
    for (final key in const [
      'UISupportedInterfaceOrientations',
      'UISupportedInterfaceOrientations~ipad',
    ]) {
      final at = plist.indexOf('<key>$key</key>');
      expect(at, greaterThan(-1), reason: '$key must be in the plist');
      final block = plist.substring(at, plist.indexOf('</array>', at));
      expect(block, contains('UIInterfaceOrientationPortrait'));
      expect(block, isNot(contains('Landscape')),
          reason: '$key still offers a landscape orientation');
      expect(block, isNot(contains('PortraitUpsideDown')),
          reason: '$key still allows an upside-down rotation');
    }
  });

  test('Flutter locks to portrait up, in one place', () {
    final main = _read('lib/main.dart');
    expect(main, contains('SystemChrome.setPreferredOrientations('));
    expect(main, contains('[DeviceOrientation.portraitUp]'));

    // A second call anywhere could unlock it again on a route of its own.
    final callers = <String>[];
    for (final f in _libDart()) {
      final text = f.readAsStringSync();
      if (text.contains('setPreferredOrientations')) callers.add(f.path);
    }
    expect(callers, ['lib/main.dart'],
        reason: 'the lock belongs in main and nowhere else: $callers');
  });

  test('the player never asks for an orientation', () {
    final player = _read('lib/presentation/drama/episode_player_screen.dart');
    expect(player, contains('SystemUiMode.immersiveSticky'),
        reason: 'fullscreen is the system UI mode, not a rotation');
    expect(player, isNot(contains('setPreferredOrientations')));
    expect(player, isNot(contains('DeviceOrientation')));
    // Nothing in the app lays out a landscape variant either.
    for (final f in _libDart()) {
      final text = f.readAsStringSync();
      expect(text, isNot(contains('Orientation.landscape')),
          reason: '${f.path} asks for landscape');
    }
  });
}
