// INST-13: a rendered proof of the collapsed bar at 360 logical pixels, the
// width the owner's phone reports. The widget tests pin the balance, the tap
// and the target size; this one pins what the row actually looks like, which
// is the part a size assertion cannot answer.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sizer/sizer.dart';

import 'package:drama_now/models/user/user_model.dart';
import 'package:drama_now/presentation/main_tabs/main_tabs.dart';
import 'package:drama_now/providers/app/user_provider.dart';

void main() {
  testWidgets('collapsed smart bar at 360 px wide', (tester) async {
    tester.view.physicalSize = const Size(360, 60);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // The bar's coin chip reads the account from UserProvider now, so the bar
    // needs one. 1250 is the number the golden was cut with.
    final account = UserProvider.withProfile(UserModel.fromApi(
      <String, dynamic>{'id': 'guest-1', 'coinBalance': 1250},
      firebaseUid: 'guest',
    ));

    await tester.pumpWidget(
      ChangeNotifierProvider<UserProvider>.value(
        value: account,
        child: Sizer(
          builder: (context, _, __) => MaterialApp(
            debugShowCheckedModeBanner: false,
            home: Scaffold(
              backgroundColor: Colors.black,
              body: SizedBox(
                height: 44,
                child: const SlimSmartBar(
                  title: 'Discover',
                  progress: null,
                  isDark: true,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    await expectLater(
      find.byType(SlimSmartBar),
      matchesGoldenFile('goldens/slim_smart_bar_360.png'),
    );
  });
}
