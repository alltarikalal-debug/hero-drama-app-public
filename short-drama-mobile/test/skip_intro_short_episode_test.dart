// The Skip Intro button on episodes shorter than the skip target.
//
// Live config has skip_intro_to_seconds 75 and skip_intro_window_seconds 90.
// Several episodes are shorter than 75 seconds - he-s-already-married episode 1
// is 34, credit-of-trust is 73, mate-mine is 69 - and the button used to be
// decided by playback position alone. On those, the button appeared on the
// first frame, and tapping it sought to 75 seconds on a 34-second clip: the
// viewer was left staring at a finished player.
//
// These cases pin the rule: there has to be something left to skip to.

import 'package:drama_now/presentation/drama/episode_player_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const window = 90;
  const target = 75;

  group('shouldOfferSkipIntro', () {
    test('a normal episode at the start offers the button', () {
      expect(
        shouldOfferSkipIntro(
          featureOn: true,
          positionSeconds: 0,
          windowSeconds: window,
          targetSeconds: target,
          durationSeconds: 120,
        ),
        isTrue,
      );
    });

    test('a 34-second episode never offers it', () {
      for (final pos in [0, 5, 20, 33]) {
        expect(
          shouldOfferSkipIntro(
            featureOn: true,
            positionSeconds: pos,
            windowSeconds: window,
            targetSeconds: target,
            durationSeconds: 34,
          ),
          isFalse,
          reason: 'the skip target is past the end of a 34 s clip at $pos s',
        );
      }
    });

    test('an episode exactly one second past the target still hides it', () {
      // 76 s clip, 75 s target: seeking would leave one frame.
      expect(
        shouldOfferSkipIntro(
          featureOn: true,
          positionSeconds: 0,
          windowSeconds: window,
          targetSeconds: target,
          durationSeconds: 76,
        ),
        isFalse,
      );
    });

    test('a clip two seconds past the target offers it', () {
      expect(
        shouldOfferSkipIntro(
          featureOn: true,
          positionSeconds: 0,
          windowSeconds: window,
          targetSeconds: target,
          durationSeconds: 77,
        ),
        isTrue,
      );
    });

    test('past the window or past the target, no button', () {
      expect(
        shouldOfferSkipIntro(
          featureOn: true,
          positionSeconds: 91,
          windowSeconds: window,
          targetSeconds: target,
          durationSeconds: 200,
        ),
        isFalse,
      );
      expect(
        shouldOfferSkipIntro(
          featureOn: true,
          positionSeconds: 75,
          windowSeconds: window,
          targetSeconds: target,
          durationSeconds: 200,
        ),
        isFalse,
      );
    });

    test('the feature flag off means no button, whatever the durations', () {
      expect(
        shouldOfferSkipIntro(
          featureOn: false,
          positionSeconds: 0,
          windowSeconds: window,
          targetSeconds: target,
          durationSeconds: 200,
        ),
        isFalse,
      );
    });
  });
}
