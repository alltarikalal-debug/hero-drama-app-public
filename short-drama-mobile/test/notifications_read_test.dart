// The bell's count has to fall when a notification is read, and a tapped
// notification has to open the thing it is about. Both were broken: the mock
// served a fixed "unread" number that nothing could change, and a payload of
// "tab:rewards" parsed to no target at all.

import 'package:drama_now/models/drama/notification_model.dart';
import 'package:drama_now/services/api/mock_api.dart';
import 'package:drama_now/services/drama/drama_service.dart';
import 'package:drama_now/services/notification_deep_link.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await MockApi.instance.ensureLoaded();
  });

  Future<int> unread() async =>
      (await DramaService.instance.fetchUnreadNotificationCount()).requireValue;

  Future<List<UserNotificationModel>> list() async =>
      (await DramaService.instance.fetchNotifications()).requireValue;

  test('reading one notification lowers the count by one', () async {
    final before = await unread();
    expect(before, greaterThan(0), reason: 'the bundled list starts unread');
    final items = await list();
    final first = items.firstWhere((n) => n.isUnread);
    await DramaService.instance.markNotificationRead(first.id);
    expect(await unread(), before - 1);
  });

  test('a read notification comes back read, not unread', () async {
    final items = await list();
    final first = items.firstWhere((n) => n.isUnread);
    await DramaService.instance.markNotificationRead(first.id);
    final after = await list();
    final again = after.firstWhere((n) => n.id == first.id);
    expect(again.isUnread, isFalse);
  });

  test('reading everything clears the badge', () async {
    await DramaService.instance.markAllNotificationsRead();
    expect(await unread(), 0);
    // The header's badge listens to this, so it moves without a reload.
    expect(MockApi.unreadFeed.value, 0);
  });

  test('a tab target parses, and a payload without one still has a target', () {
    expect(NotificationDeepLink.parse('tab:rewards'), ('tab', 'rewards'));
    expect(NotificationDeepLink.parse('series:trial-war-god'),
        ('series', 'trial-war-god'));

    UserNotificationModel make(Map<String, dynamic>? payload, {String type = 'welcome'}) =>
        UserNotificationModel(
          id: 'n',
          userId: 'u',
          type: type,
          title: 't',
          createdAt: DateTime(2026, 12, 6),
          payload: payload,
        );

    // The bundled welcome notification is about the coins: it opens the wallet.
    expect(NotificationDeepLink.targetFor(make({'deepLink': 'tab:rewards'})),
        'tab:rewards');
    // One with no payload at all still goes somewhere sensible for its type.
    expect(NotificationDeepLink.targetFor(make(null)), 'tab:rewards');
    // A series notification opens that series.
    expect(
        NotificationDeepLink.targetFor(make(
            {'contentType': 'series', 'contentId': 'trial-war-god'})),
        'series:trial-war-god');
  });

  test('every bundled notification carries a target that parses', () async {
    for (final n in await list()) {
      final target = NotificationDeepLink.targetFor(n);
      expect(target, isNotNull, reason: '${n.id} would drop a tap');
      expect(NotificationDeepLink.parse(target!), isNotNull,
          reason: '${n.id} carries "$target", which opens nothing');
    }
  });
}
