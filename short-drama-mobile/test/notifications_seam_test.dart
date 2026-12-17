// The notifications screen against a list the test knows the shape of.
//
// The screen's unread behaviour (the action exists, the action clears every
// row) could only be tested against whatever the bundled payload happened to
// hold. MockApi now takes a payload override before it loads: an injection
// point any caller can use, with no test-shaped branch in shipping code.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/notifications/notifications_screen.dart';
import 'package:drama_now/services/api/mock_api.dart';
import 'package:drama_now/services/drama/drama_service.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'support/render_fonts.dart';

Map<String, dynamic> _item(String id, {bool read = false}) => {
      'id': id,
      'userId': 'u-test',
      'type': 'system',
      'title': 'Row $id',
      'body': 'Body $id',
      'imageUrl': null,
      'payload': null,
      'readAt': read ? '2026-12-01T00:00:00.000Z' : null,
      'createdAt': '2026-12-05T00:00:00.000Z',
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadRenderFonts);

  late int unreadBefore;
  late int rowsBefore;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    // Two unread and one already read, injected before the mock loads. The
    // load is real I/O, so it happens here and not inside a test body, where
    // the fake clock would never let it finish.
    MockApi.overridePayload('notifications', {
      'items': [
        _item('a'),
        _item('b'),
        _item('c', read: true),
      ],
    });
    await MockApi.instance.ensureLoaded();
    final before =
        (await DramaService.instance.fetchNotifications()).valueOrNull;
    rowsBefore = before?.length ?? -1;
    unreadBefore = before?.where((n) => n.isUnread).length ?? -1;
  });

  testWidgets('a known unread list: the action exists and clears every row',
      (t) async {
    expect(rowsBefore, 3,
        reason: 'the screen is not reading the injected payload');
    expect(unreadBefore, 2);

    const size = Size(320, 568);
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    final l10n = lookupAppLocalizations(const Locale('en'));
    await t.pumpWidget(Sizer(
      builder: (_, __, ___) => MediaQuery(
        data: const MediaQueryData(
            size: size, textScaler: TextScaler.linear(1.0)),
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const NotificationsScreen(),
        ),
      ),
    ));
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)));
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }

    for (final id in <String>['a', 'b', 'c']) {
      expect(find.text('Row $id'), findsOneWidget,
          reason: 'row $id from the injected payload is not on screen');
    }
    // The action is an icon now, so the words live in its semantics label.
    // Finding it by the label rather than by text keeps this test about the
    // seam - a tap that clears every row - instead of about the action's shape.
    final action = find.bySemanticsLabel(l10n.notificationsMarkAllRead);
    expect(action, findsOneWidget,
        reason: 'two rows are unread and there is no mark-all-read action');

    await t.tap(action);
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)));
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }

    expect(find.bySemanticsLabel(l10n.notificationsMarkAllRead), findsNothing,
        reason: 'the action is still offered with nothing unread');
    expect(find.text('Row a'), findsOneWidget,
        reason: 'mark-all-read lost rows');
    expect(find.text('Row c'), findsOneWidget,
        reason: 'mark-all-read lost rows');
  });
}
