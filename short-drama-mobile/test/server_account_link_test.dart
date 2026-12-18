// A guest who taps "Link account" must be able to become a real account.
//
// The row sits in Profile for exactly the people who would want it, so an
// error there is the app lying about a promise it made on the login screen
// ("Guest mode keeps progress on this device"). These
// tests pin the wiring that
// makes it true: a server guest is recognised as one, and the email sheet and
// the login screen go through AuthService.signInWithEmail / registerWithEmail,
// which take the guest to our own /auth/register (in-place upgrade, same row,
// same coins, same history) instead of Firebase.
//
// What is pinned here, and what is not:
//   - isServerGuest is false with no session and true after a server guest
//     session opens. On the code before this change the getter did not exist,
//     so this file would not compile - that is the failure, stated plainly
//     rather than dressed up.
//   - registerWithEmail and signInWithEmail complete against the bundled mock
//     (which answers /auth/register and /auth/login with the same
//     {tokens, user} shape the real server returns) and leave a saved session.
//   - the two screens call the routing methods and no longer call the
//     Firebase-only ones. This one is read from the source text, the way
//     scripts/check-wiring.mjs checks wiring, because the alternative is a
//     widget harness for a sheet that needs a Firebase user it cannot have.
//
// The in-place upgrade itself lives in the backend (POST /auth/register ->
// store.upgradeGuest) and is proven there, not here.

import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/services/api/token_store.dart';
import 'package:drama_now/services/auth/auth_service.dart';
import 'package:drama_now/services/firebase/remote_config_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    // The bundled library answers the auth routes the same way the server
    // does, which is what lets this run without a network.
    RemoteConfigService.offlineBundleOverride = true;
    setupFirebaseCoreMocks();
    try {
      await Firebase.initializeApp();
    } catch (_) {
      // No Firebase app is fine here: the paths under test must not need one.
    }
  });

  tearDownAll(() {
    RemoteConfigService.offlineBundleOverride = null;
  });

  Future<void> resetStore() async {
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
    await TokenStore.instance.load();
  }

  group('server guest detection', () {
    test('no session is not a server guest', () async {
      await resetStore();
      expect(AuthService.instance.isServerGuest, isFalse);
    });

    test('a server guest session is recognised as one', () async {
      await resetStore();

      final opened = await AuthService.instance.signInServerGuest();

      expect(opened, isTrue,
          reason: 'the bundled mock answers /auth/firebase for a guest');
      expect(AuthService.instance.isServerGuest, isTrue);
      expect(TokenStore.instance.accessToken, isNotNull);
      expect(TokenStore.instance.refreshToken, isNotNull);
      expect(TokenStore.instance.webUserId, isNotNull);
    });
  });

  group('email through our own server', () {
    test('registerWithEmail completes for a server guest', () async {
      await resetStore();
      expect(await AuthService.instance.signInServerGuest(), isTrue);

      final registered = await AuthService.instance.registerWithEmail(
        email: 'guest@example.com',
        password: 'hunter2hunter2',
      );

      expect(registered, isTrue);
      expect(AuthService.instance.webProfile, isNotNull);
      expect(TokenStore.instance.accessToken, isNotNull);
      expect(TokenStore.instance.webUserId, isNotNull);
    });

    test('signInWithEmail completes for a server guest', () async {
      await resetStore();
      expect(await AuthService.instance.signInServerGuest(), isTrue);

      final signedIn = await AuthService.instance.signInWithEmail(
        email: 'guest@example.com',
        password: 'hunter2hunter2',
      );

      expect(signedIn, isTrue);
      expect(TokenStore.instance.refreshToken, isNotNull);
    });
  });

  group('the screens use the routing methods', () {
    String sourceOf(String path) => File(path).readAsStringSync();

    test('the account sheet routes email through AuthService', () {
      final sheet = sourceOf(
          'lib/presentation/app_settings/widgets/email_auth_bottom_sheet.dart');

      expect(sheet, contains('AuthService.instance.signInWithEmail('));
      expect(sheet, contains('AuthService.instance.registerWithEmail('));
      expect(sheet, isNot(contains('signInWithEmailAndPassword(')),
          reason: 'the sheet must not go straight to Firebase: on the shipped '
              'key that is a 403 dressed up as a wrong password');
      expect(sheet, isNot(contains('signUpWithEmailAndPassword(')));
    });

    test('the login screen routes email through AuthService', () {
      final login = sourceOf('lib/presentation/auth/login_screen.dart');

      expect(login, contains('AuthService.instance.signInWithEmail('));
      expect(login, contains('AuthService.instance.registerWithEmail('));
      expect(login, isNot(contains('signInWithEmailAndPassword(')));
      expect(login, isNot(contains('signUpWithEmailAndPassword(')));
    });

    test('the login screen hides the federated buttons when Firebase refused',
        () {
      // A guest who reaches /login through Settings -> Sign Out was offered a
      // pinned, full-width Google button that could only produce an error: the
      // same Firebase flow, the same denied key. It is gated on the refusal
      // flag now, so the button exists exactly while it can work.
      final login = sourceOf('lib/presentation/auth/login_screen.dart');

      expect(login, contains('AuthService.instance.federatedSignInAvailable'));
      expect(login, contains("HeroConfig.loginEnabled('google') && _federated"));
      expect(login, contains("HeroConfig.loginEnabled('apple') && _federated"));
    });

    test('the account sheet hides the federated pills for a server guest', () {
      final profile = sourceOf('lib/presentation/drama/profile_content.dart');

      // Two conditions, both required: the provider can work at all (no
      // recorded Firebase refusal), and this session is not a server guest -
      // a guest has no Firebase user to link, so the pills could only fail.
      expect(
          profile,
          contains(
              'showFederated: AuthService.instance.federatedSignInAvailable'));
      expect(profile, contains('!AuthService.instance.isServerGuest'),
          reason: 'Google and Apple are Firebase flows; for a server guest '
              'they can only fail, so they are not offered');
    });
  });
}
