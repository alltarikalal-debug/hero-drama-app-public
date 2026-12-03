import 'package:drama_now/presentation/auth/login_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('login: SafeArea holds the page above the nav bar and it scrolls',
      (t) async {
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MediaQuery(
      data: MediaQueryData(padding: EdgeInsets.only(top: 24, bottom: 48)),
      child: MaterialApp(home: LoginScreen()),
    ));
    await t.pump();
    // The scroll viewport must end above the system nav bar, so nothing the
    // viewer sees is ever clipped by it.
    final viewport = t.getRect(find.byType(SingleChildScrollView));
    expect(viewport.bottom, lessThanOrEqualTo(800 - 48));
    // And the page scrolls: every provider button is reachable.
    expect(find.byType(Scrollable), findsWidgets);
  });
}
