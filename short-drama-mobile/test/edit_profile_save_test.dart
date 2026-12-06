// Defect 106: at 320 and 412 the edit-profile screen had no save control on
// screen - the only one was at the end of the form, below the fold, so a viewer
// who changed the name had to scroll to find out how to keep it.
//
// The bar now carries a save action as well as the form-end button. This pins
// that the bar's action is inside the screen at both widths without scrolling.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/models/user/user_model.dart';
import 'package:drama_now/presentation/account/edit_profile_screen.dart';

void main() {
  UserModel user() => UserModel(
        id: 'u1',
        uid: 'u1',
        displayName: 'Tarik',
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 1),
      );

  for (final w in const [320.0, 412.0]) {
    testWidgets('save is on screen without scrolling at $w', (t) async {
      t.view.physicalSize = Size(w, 640);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(Sizer(
        builder: (_, __, ___) => MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: EditProfileScreen(user: user()),
        ),
      ));
      await t.pump();

      final action = find.byKey(const ValueKey('edit_save_action'));
      expect(action, findsOneWidget,
          reason: 'the bar must carry a save at $w');
      final rect = t.getRect(action);
      expect(rect.top, greaterThanOrEqualTo(0));
      expect(rect.bottom, lessThanOrEqualTo(640),
          reason: 'the save action must be inside the screen, not scrolled away');
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 5));
    });
  }
}
