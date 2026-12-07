// Defect 96: the Shorts tab's loading state was a bare spinner on black - no
// words, and if the first page never came back it stayed that way forever with
// no way to try again.
//
// Now the spinner has a label, and the first page is waited on with a limit:
// when the limit passes, the tab shows the network state with its retry instead
// of spinning. This drives both: limit zero forces the timeout on the real
// widget, and the retry then loads with the limit back to normal.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'package:drama_now/presentation/drama/shorts_content.dart';
import 'package:drama_now/services/api/mock_api.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await MockApi.instance.ensureLoaded();
  });

  testWidgets('the loading state says what it is doing', (t) async {
    ShortsContent.firstLoadLimit = const Duration(seconds: 12);
    addTearDown(() => ShortsContent.firstLoadLimit = const Duration(seconds: 12));
    await t.pumpWidget(ProviderScope(
        child: Sizer(
            builder: (_, __, ___) => const MaterialApp(
                home: Scaffold(body: ShortsContent())))));
    await t.pump();
    expect(find.byKey(const ValueKey('shorts-loading-label')), findsOneWidget,
        reason: 'a spinner with no words is the defect');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 30));
  });

  testWidgets('a first page that never lands offers a retry', (t) async {
    ShortsContent.firstLoadLimit = Duration.zero;
    addTearDown(() => ShortsContent.firstLoadLimit = const Duration(seconds: 12));
    await t.pumpWidget(ProviderScope(
        child: Sizer(
            builder: (_, __, ___) => const MaterialApp(
                home: Scaffold(body: ShortsContent())))));
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));

    expect(find.byKey(const ValueKey('shorts-loading-label')), findsNothing,
        reason: 'the tab must stop waiting rather than spin forever');
    expect(find.byKey(const ValueKey('network_retry_button')), findsOneWidget,
        reason: 'the timeout state must offer a retry');

    ShortsContent.firstLoadLimit = const Duration(seconds: 12);
    await t.tap(find.byKey(const ValueKey('network_retry_button')));
    for (var i = 0; i < 20; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await t.pump(const Duration(milliseconds: 40));
    }
    expect(find.byKey(const ValueKey('network_retry_button')), findsNothing,
        reason: 'the retry must actually load the feed');
    t.takeException();
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 30));
  });
}
