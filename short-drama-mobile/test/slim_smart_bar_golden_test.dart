// INST-13: a rendered proof of the collapsed bar at 360 logical pixels, the
// width the owner's phone reports. The widget tests pin the balance, the tap
// and the target size; this one pins what the row actually looks like, which
// is the part a size assertion cannot answer.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

import 'package:drama_now/presentation/main_tabs/main_tabs.dart';

void main() {
  testWidgets('collapsed smart bar at 360 px wide', (tester) async {
    tester.view.physicalSize = const Size(360, 60);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      Sizer(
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
                balance: 1250,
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
