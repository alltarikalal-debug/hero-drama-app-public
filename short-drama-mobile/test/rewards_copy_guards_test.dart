// Guards for the ad-money copy and the toast placement.
//
// Three findings from the design lane, each one a sentence the app said to a
// viewer who had just given it two minutes of attention:
//
// 1. A viewer who watched a whole rewarded ad and then had the credit call drop
//    was told "Ad not available, try again later", which blames the ad for a
//    payment that failed. The credit-failure path has its own string now, and
//    the no-ad path keeps the old one.
// 2. "Pick for me" carried 角色推荐 in Chinese, which is "character
//    recommendation", a different sentence. It is 帮我选.
// 3. The app's toast was anchored a fixed screenHeight - 160 from the top,
//    which is where a screen's own top card is. It is placed at the bottom now,
//    once, for every call site.
//
// These are source and ARB guards rather than widget tests: the wording and the
// placement are the artefacts, and a widget test of the credit-failure path
// would need the ad SDK to fail on cue.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final en = jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync())
      as Map<String, dynamic>;
  final zh = jsonDecode(File('lib/l10n/app_zh.arb').readAsStringSync())
      as Map<String, dynamic>;
  final rewards = File('lib/presentation/drama/rewards_content.dart')
      .readAsStringSync();
  final hub = File('lib/presentation/drama/daily_hub.dart').readAsStringSync();
  final toast = File('lib/widgets/top_toast.dart').readAsStringSync();

  test('the credit-failure sentence exists, in both languages', () {
    expect(en['rewardsAdCreditFailed'], 'The coins did not arrive. Try again.');
    expect(zh['rewardsAdCreditFailed'], '金币未到账，请重试');
    // The no-ad sentence still has to be there and still has to blame the ad.
    expect(en['rewardsAdUnavailable'], 'Ad not available, try again later');
  });

  // This guard used to assert the rewarded-ad copy in rewards_content.dart:
  // the no-ad sentence on one branch, the credit-failure sentence on the other.
  // Both branches went with the ad SDK, and this build shows no rewarded ads,
  // so the guard now asserts the opposite - that no ad copy is reachable from
  // the rewards screen at all. The ARB strings stay, and the both-languages
  // test above still checks they are intact for any build that does show ads.
  test('no ad copy is reachable from the rewards screen', () {
    expect('l10n.rewardsAdUnavailable'.allMatches(rewards).length, 0,
        reason: 'the rewards screen tells the viewer an ad is unavailable, so '
            'an ad path is back in a build that ships without ads');
    expect('l10n.rewardsAdCreditFailed'.allMatches(rewards).length, 0,
        reason: 'the rewarded-ad credit-failure path is back');
  });

  test('Pick for me is 帮我选, not a character recommendation', () {
    // The sentence moved from a zt() pair in the hub to the l10n key the hub
    // reads, so the guard follows it: the Chinese is in the ARB, the hub names
    // the key, and neither language calls it a character recommendation.
    expect(zh['dailyHubPickForMe'], '帮我选');
    expect(en['dailyHubPickForMe'], 'Pick for me');
    expect(hub.contains('l10n.dailyHubPickForMe'), isTrue,
        reason: 'the daily hub no longer draws the Pick for me button');
    expect(zh['dailyHubPickForMe'], isNot(contains('角色推荐')));
    expect(hub.contains('角色推荐'), isFalse,
        reason: 'the button reads "character recommendation" again');
  });

  test('there is one way to put a message on screen, and it is the bottom', () {
    // The overlay variant was a second implementation in the same top band: a
    // Positioned card at topPadding + 12 that grew downward, measured worse
    // than the snack bar (it covered the coin balance at 100 percent, not just
    // 200). It is deleted, not patched, so there is no second placement to
    // drift back into the top band.
    expect(toast.contains('OverlayEntry'), isFalse,
        reason: 'an overlay toast is back');
    expect(toast.contains('topPadding'), isFalse,
        reason: 'something in the toast still measures itself from the top');
    expect(toast.contains('useOverlay'), isFalse,
        reason: 'the useOverlay switch is back');
  });

  test('the toast is placed at the bottom, with no top arithmetic', () {
    final start = toast.indexOf('void showAppToast(');
    final end = toast.indexOf('void showAppToastSuccess(');
    expect(start, greaterThan(-1));
    expect(end, greaterThan(start));
    final body = toast.substring(start, end);
    expect(body.contains('screenHeight'), isFalse,
        reason: 'the toast still measures the screen to place itself from the '
            'top');
    expect(body.contains('bottomInset'), isTrue,
        reason: 'the toast does not use the bottom inset');
    expect(body.contains('SnackBarBehavior.floating'), isTrue,
        reason: 'the toast is not a floating snack bar any more, so Scaffold '
            'no longer lifts it above the bottom navigation');
  });
}
