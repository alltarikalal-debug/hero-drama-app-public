// INST-8: the player's recovery surfaces.
//
// PlaybackErrorOverlay is the one widget the player shows for a failed load, a
// 401, and a mid-playback stream failure. These tests pin the three variants
// and their wiring, so a copy or CTA regression in any of them fails here:
//   - load failure  -> "Retry" reloads (player-retry);
//   - 401           -> "Sign in" routes to the login gate (player-signin-cta),
//                      never a retry loop against a dead token;
//   - stream failure -> the copy tells the viewer their place is saved and
//                      retry resumes, and the CTA is still a retry.
// Back is present in all three.
//
// NOTE: this file imports the player screen, so it cannot compile until the
// integration tree compiles (see the base-tree report). Written against
// fdb27f9; unverified until then.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

import 'package:drama_now/presentation/drama/episode_player_screen.dart';

void main() {
  int retries = 0;
  int signIns = 0;
  int backs = 0;

  setUp(() {
    retries = 0;
    signIns = 0;
    backs = 0;
  });

  Future<void> pumpOverlay(
    WidgetTester tester, {
    required bool needsSignIn,
    String? title,
    String? message,
  }) async {
    await tester.pumpWidget(Sizer(
      builder: (_, __, ___) => MaterialApp(
        home: Scaffold(
          body: PlaybackErrorOverlay(
            needsSignIn: needsSignIn,
            title: title,
            message: message,
            onRetry: () => retries++,
            onSignIn: () => signIns++,
            onBack: () => backs++,
          ),
        ),
      ),
    ));
    await tester.pump();
  }

  group('load failure', () {
    testWidgets('offers a retry, not a sign-in', (tester) async {
      await pumpOverlay(tester, needsSignIn: false);

      expect(find.text("Couldn't load this episode"), findsOneWidget);
      expect(find.text('Check your connection and try again.'),
          findsOneWidget);
      expect(find.byIcon(Icons.cloud_off_rounded), findsOneWidget);
      expect(find.byIcon(Icons.lock_rounded), findsNothing);
      expect(find.byKey(const ValueKey('player-retry')), findsOneWidget);
      expect(find.byKey(const ValueKey('player-signin-cta')), findsNothing);
      expect(find.text('Retry'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('player-retry')));
      await tester.pump();
      expect(retries, 1);
      expect(signIns, 0);
    });

    testWidgets('back is available and wired', (tester) async {
      await pumpOverlay(tester, needsSignIn: false);

      await tester.tap(find.text('Back'));
      await tester.pump();
      expect(backs, 1);
    });
  });

  group('sign-in required (401)', () {
    testWidgets('asks for sign-in and routes there, never retries',
        (tester) async {
      await pumpOverlay(tester, needsSignIn: true);

      expect(find.text('Sign in to watch'), findsOneWidget);
      expect(find.text('You need to sign in before this episode can play.'),
          findsOneWidget);
      expect(find.byIcon(Icons.lock_rounded), findsOneWidget);
      expect(find.byIcon(Icons.cloud_off_rounded), findsNothing);
      expect(find.byKey(const ValueKey('player-signin-cta')), findsOneWidget);
      expect(find.byKey(const ValueKey('player-retry')), findsNothing);
      expect(find.text('Sign in'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('player-signin-cta')));
      await tester.pump();
      expect(signIns, 1);
      expect(retries, 0);
    });
  });

  group('mid-playback stream failure', () {
    testWidgets('says the place is saved and retries from there',
        (tester) async {
      await pumpOverlay(
        tester,
        needsSignIn: false,
        title: 'Connection interrupted',
        message:
            'The stream stopped unexpectedly. Your place is saved — retry to continue where you left off.',
      );

      expect(find.text('Connection interrupted'), findsOneWidget);
      expect(
          find.text(
              'The stream stopped unexpectedly. Your place is saved — retry to continue where you left off.'),
          findsOneWidget);
      expect(find.text("Couldn't load this episode"), findsNothing);
      expect(find.byKey(const ValueKey('player-retry')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('player-retry')));
      await tester.pump();
      expect(retries, 1);
      expect(signIns, 0);
    });

    testWidgets('an override never turns the retry into a sign-in',
        (tester) async {
      await pumpOverlay(
        tester,
        needsSignIn: false,
        title: 'Connection interrupted',
      );

      expect(find.byKey(const ValueKey('player-signin-cta')), findsNothing);
      expect(find.text('Sign in to watch'), findsNothing);
    });
  });
}
