// The shared toast has to resolve from a navigator-level context.
//
// The coin-bubble money messages are raised from appNavigatorKey.currentContext
// rather than from a screen's context, because a bubble can fire while the
// viewer is on any tab. That context is the Navigator's own, so the question is
// whether ScaffoldMessenger is reachable from it: MaterialApp puts the
// messenger above the Navigator, and the messenger shows in whichever Scaffold
// is current. The old overlay variant did not need a messenger at all, so this
// was never proved while the overlay was carrying those three callers.
//
// If this ever fails, the shared call needs a messenger it can reach from a
// navigator-level context, and the money messages go quiet.

import 'package:drama_now/core/app_navigator.dart';
import 'package:drama_now/widgets/top_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a toast raised from the navigator context lands on the screen',
      (t) async {
    t.view.physicalSize = const Size(412, 900);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);

    await t.pumpWidget(MaterialApp(
      navigatorKey: appNavigatorKey,
      home: const Scaffold(body: Center(child: Text('screen'))),
    ));

    final ctx = appNavigatorKey.currentContext;
    expect(ctx, isNotNull,
        reason: 'the navigator has no context to raise a message from');

    showAppToastInfo(ctx!, 'finish to collect');
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));

    expect(find.text('finish to collect'), findsOneWidget,
        reason: 'the toast raised from the navigator context never landed');
    final box = t.getRect(find.byType(SnackBar));
    // ignore: avoid_print
    print('NAV CONTEXT TOAST: $box on a 412x900 screen');
    expect(box.top, greaterThan(450),
        reason: 'the toast landed in the top band: $box');
    expect(box.bottom, lessThanOrEqualTo(900),
        reason: 'the toast is off the bottom of the screen: $box');

    await t.pumpWidget(const SizedBox());
  });
}
