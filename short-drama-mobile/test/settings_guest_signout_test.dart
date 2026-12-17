// Item 139: the guest sign-out dialog in Settings was unreachable.
//
// app_settings.dart renders SettingsAnonAccountRow for a guest and
// _buildSignedUserIdRow only when signed in, and the sign-out row sits inside
// the isSigned branch. The guest warning dialog lived inside that row behind a
// further `if (userProvider.isAnonymous)`, so for a guest the row was not
// built at all and the dialog could never open: 52 lines of dead UI.
//
// A guest has no session to end, so the sign-in row is the right surface and
// the dialog is gone from both screens. The Profile screen's log-out button
// renders only when !isGuest (profile_content.dart), so _confirmLogout's guest
// branch was dead too, and the five guestLogout* strings with it. All of it is
// deleted from the code and from both ARBs.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  String src(String p) => File(p).readAsStringSync();

  test('the settings sign-out row has no guest dialog left', () {
    final s = src('lib/presentation/app_settings/app_settings.dart');
    expect(s.contains('if (userProvider.isAnonymous) {'), isFalse,
        reason: 'the dead block form is back inside the signed-in row');
    expect(s.contains('guestLogoutTitle'), isFalse,
        reason: 'the settings screen should not reference the guest warning');
  });

  test('the guest row is still the guest surface', () {
    final s = src('lib/presentation/app_settings/app_settings.dart');
    expect(s.contains('if (userProvider.isAnonymous) ...['), isTrue,
        reason: 'the anon account row must still render for a guest');
    expect(s.contains('SettingsAnonAccountRow'), isTrue);
  });

  test('the guest warning is gone from Profile and from both ARBs', () {
    final profile = src('lib/presentation/drama/profile_content.dart');
    expect(profile.contains('guestLogout'), isFalse,
        reason: 'the guest branch of _confirmLogout is dead: the log-out '
            'button renders only when !isGuest');
    for (final arb in const ['lib/l10n/app_en.arb', 'lib/l10n/app_zh.arb']) {
      for (final k in const [
        'guestLogoutTitle',
        'guestLogoutBody',
        'guestLogoutHint',
        'guestLogoutAnyway',
        'guestLogoutLink',
      ]) {
        expect(src(arb).contains('"$k"'), isFalse,
            reason: '$k is unreachable and must not stay in $arb');
      }
    }
  });
}
