// A Firebase config that cannot start must not cost the player the app.
//
// The build carries a real google-services.json, so this is not about
// placeholders: the same path runs whenever the key is wrong or revoked, the
// project is deleted, or the device is offline at boot. Firebase.initializeApp
// throws, AppBootstrap catches it, and the app has to reach its first screen
// anyway - this app is offline-first, and a blank screen at boot is the one
// failure no later fix can recover from.
//
// That property has been true since AppBootstrap was written and nothing
// asserted it, which is the difference between believing it and knowing it.
import 'package:drama_now/bootstrap.dart';
import 'package:drama_now/services/firebase/firebase_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// firebase_core's platform channel, failing the way a bad config fails.
const _firebaseCore = MethodChannel('plugins.flutter.io/firebase_core');

void _breakFirebase() {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_firebaseCore, (call) async {
    throw PlatformException(
      code: 'invalid-config',
      message: 'the Firebase config cannot be used',
    );
  });
  addTearDown(() => TestDefaultBinaryMessengerBinding.instance
      .defaultBinaryMessenger
      .setMockMethodCallHandler(_firebaseCore, null));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('bootstrap completes when Firebase cannot initialise', () async {
    _breakFirebase();
    // No throw, no rethrow, no waiting forever: the catch in AppBootstrap is
    // what makes the rest of the app possible.
    await AppBootstrap.ensureInitialized();
    expect(FirebaseService.isInitialized, isFalse,
        reason: 'Firebase reports initialised although its channel threw');
  });

  // NOT asserted here: that the app reaches its first screen when Firebase is
  // broken. A widget test cannot show it, because in this environment secure
  // storage, package_info and Firebase Auth have no platform behind them, so
  // the run cannot tell "Firebase is broken" from "the test has no plugins".
  // Attempted on 2026-12-07: the splash stayed put for 30 s and the log named
  // `Error initializing UserProvider: [core/no-app] No Firebase App
  // '[DEFAULT]' has been created`, which is a lead, not a measurement.
  // The device-level check belongs with the driven walk, where every plugin is
  // real. Do not turn this into a green by asserting a proxy here.
}
