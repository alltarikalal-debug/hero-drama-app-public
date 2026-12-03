import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/presentation/auth/login_screen.dart';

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

Widget _harness() => MaterialApp(
      theme: ThemeData.dark(useMaterial3: true),
      home: LoginScreen(actions: _FakeAuth()),
      routes: {
        '/home': (_) => const Scaffold(body: Text('HOME')),
        '/legal/terms': (_) => const Scaffold(body: Text('TERMS')),
        '/legal/privacy': (_) => const Scaffold(body: Text('PRIVACY')),
      },
    );

/// The owner's first-release rule: guest, email and Google only. Everything
/// else stays in the code but is not drawn, and a provider switched on in the
/// dashboard comes back without any code change.
void main() {
  setUp(() => HeroConfig.apply(null));
  tearDown(() => HeroConfig.apply(null));

  test('the documented defaults are guest, email and Google', () {
    expect(HeroConfig.loginDefaults['guest'], isTrue);
    expect(HeroConfig.loginDefaults['email'], isTrue);
    expect(HeroConfig.loginDefaults['google'], isTrue);
    for (final p in ['apple', 'wechat', 'qq', 'weibo', 'douyin']) {
      expect(HeroConfig.loginDefaults[p], isFalse, reason: '$p is off');
      expect(HeroConfig.loginEnabled(p), isFalse, reason: '$p is off');
    }
  });

  testWidgets('default login screen shows guest, email and Google only',
      (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_harness());
    await tester.pump();

    // Shown.
    expect(find.byKey(const Key('auth_email_field')), findsOneWidget);
    expect(find.byKey(const Key('auth_sign_in_button')), findsOneWidget);
    expect(find.byKey(const Key('auth_google_button')), findsOneWidget);
    expect(find.byKey(const Key('auth_guest_button')), findsOneWidget);

    // Hidden: Apple and the Chinese providers, with no dimmed tiles left over.
    expect(find.byKey(const Key('auth_apple_button')), findsNothing);
    expect(find.byKey(const Key('auth_cn_row')), findsNothing);
    for (final p in ['wechat', 'qq', 'weibo', 'douyin']) {
      expect(find.byKey(Key('auth_${p}_button')), findsNothing, reason: p);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('a provider switched on in the dashboard appears again',
      (tester) async {
    HeroConfig.apply({
      'login': {
        'appleEnabled': true,
        'wechatEnabled': true,
        'qqEnabled': true,
        'weiboEnabled': true,
        'douyinEnabled': true,
      },
    });

    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_harness());
    await tester.pump();

    expect(find.byKey(const Key('auth_apple_button')), findsOneWidget);
    expect(find.byKey(const Key('auth_cn_row')), findsOneWidget);
    for (final p in ['wechat', 'qq', 'weibo', 'douyin']) {
      expect(find.byKey(Key('auth_${p}_button')), findsOneWidget, reason: p);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('turning everything off leaves a clean screen, not a dead end',
      (tester) async {
    HeroConfig.apply({
      'login': {
        'guestEnabled': false,
        'emailEnabled': false,
        'googleEnabled': false,
      },
    });

    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_harness());
    await tester.pump();

    expect(find.byKey(const Key('auth_email_field')), findsNothing);
    expect(find.byKey(const Key('auth_google_button')), findsNothing);
    expect(find.byKey(const Key('auth_guest_button')), findsNothing);
    // The "or" divider has nothing under it, so it must not be drawn either.
    expect(find.text('or'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
