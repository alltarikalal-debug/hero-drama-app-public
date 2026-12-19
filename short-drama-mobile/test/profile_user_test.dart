// INST-10 Wave 1, batch 2: Profile.
//
// The profile page is a view over one user object: who they are, how they
// signed in, whether they are a member, and until when. These tests pin the
// two payload shapes the app has to read (the web API's camelCase profile and
// the snake_case fallback), the defaults that must not turn a guest into a
// member, and the sign-in label shown under the name.

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/models/user/user_model.dart';
import 'package:drama_now/presentation/account/account_helpers.dart';

UserModel user({
  bool isAnonymous = false,
  bool isPro = false,
  String? email = 'viewer@example.com',
  String? expiry,
}) =>
    UserModel(
      id: 'u1',
      uid: 'f1',
      email: email,
      displayName: 'Tester',
      isAnonymous: isAnonymous,
      isPro: isPro,
      coinBalance: 0,
      subscriptionExpirationDate: expiry,
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 1),
    );

void main() {
  group('who signed in', () {
    final en = lookupAppLocalizations(const Locale('en'));
    test('no user and a guest both read as Guest', () {
      expect(providerLabel(null, en), 'Guest');
      expect(providerLabel(user(isAnonymous: true), en), 'Guest');
    });

    test('a signed-in user with an email reads as Email', () {
      expect(providerLabel(user(), en), 'Email');
    });

    test('a signed-in user without an email falls back to Guest', () {
      expect(providerLabel(user(email: null), en), 'Guest');
    });

    test('the badge follows the page language', () {
      final zh = lookupAppLocalizations(const Locale('zh'));
      expect(providerLabel(null, zh), '游客');
      expect(providerLabel(user(isAnonymous: true), zh), '游客');
      expect(providerLabel(user(), zh), '邮箱');
    });
  });

  group('membership', () {
    test('a member is a VIP and keeps the expiry the server sent', () {
      final u = user(isPro: true, expiry: '2027-03-04T00:00:00.000Z');
      expect(u.isVip, isTrue);
      expect(u.isPro, isTrue);
      expect(u.subscriptionExpirationDate, '2027-03-04T00:00:00.000Z');
      expect(DateTime.tryParse(u.subscriptionExpirationDate!), isNotNull,
          reason: 'the expiry the profile chip formats must parse');
    });

    test('a free user is not a VIP and has no expiry', () {
      final u = user();
      expect(u.isVip, isFalse);
      expect(u.subscriptionExpirationDate, isNull);
    });
  });

  group('reading the web profile', () {
    test('a full camelCase payload is read field for field', () {
      final u = UserModel.fromApi({
        'id': 'u9',
        // Retired by the API: the caller supplies the Firebase uid instead.
        'firebaseUid': 'fb9',
        'email': 'a@b.c',
        'name': 'Aya',
        'image': 'avatar.png',
        'isGuest': false,
        'isPro': true,
        'coinBalance': 42,
        'autoplayNext': false,
        'videoQuality': 'hd',
        'notificationsEnabled': false,
        'locale': 'ar',
        'createdAt': '2026-02-03T04:05:06.000Z',
        'linkedAt': '2026-02-04T04:05:06.000Z',
      });
      expect(u.id, 'u9');
      expect(u.uid, 'u9',
          reason: 'no firebaseUid in the body any more: the id is the fallback');
      expect(UserModel.fromApi({'id': 'u9'}, firebaseUid: 'fb9').uid, 'fb9',
          reason: 'the caller-passed uid still wins');
      expect(u.displayName, 'Aya');
      expect(u.photoUrl, 'avatar.png');
      expect(u.isAnonymous, isFalse);
      expect(u.isPro, isTrue);
      expect(u.coinBalance, 42);
      expect(u.autoplayNext, isFalse);
      expect(u.videoQuality, 'hd');
      expect(u.notificationsEnabled, isFalse);
      expect(u.locale, 'ar');
      expect(u.createdAt, DateTime.parse('2026-02-03T04:05:06.000Z'));
      expect(u.updatedAt, DateTime.parse('2026-02-04T04:05:06.000Z'));
    });

    test('an empty payload reads as a guest with the safe defaults', () {
      final u = UserModel.fromApi({'id': 'u9'});
      expect(u.uid, 'u9', reason: 'no firebase uid falls back to the id');
      expect(u.isAnonymous, isTrue);
      expect(u.isPro, isFalse);
      expect(u.coinBalance, 0);
      expect(u.autoplayNext, isTrue);
      expect(u.videoQuality, 'auto');
      expect(u.notificationsEnabled, isTrue);
      expect(u.displayName, isNull);
    });

    test('the snake_case fallback reads the same fields', () {
      final u = UserModel.fromJson({
        'id': 'u3',
        'uid': 'fb3',
        'display_name': 'Nour',
        'photo_url': 'n.png',
        'is_anonymous': false,
        'is_pro': true,
        'coin_balance': 7,
        'autoplay_next': false,
        'video_quality': 'sd',
        'notifications_enabled': false,
        'created_at': '2026-01-02T00:00:00.000Z',
        'updated_at': '2026-01-03T00:00:00.000Z',
      });
      expect(u.uid, 'fb3');
      expect(u.displayName, 'Nour');
      expect(u.photoUrl, 'n.png');
      expect(u.isAnonymous, isFalse);
      expect(u.isPro, isTrue);
      expect(u.coinBalance, 7);
      expect(u.autoplayNext, isFalse);
      expect(u.videoQuality, 'sd');
      expect(u.notificationsEnabled, isFalse);
    });

    test('a camelCase payload with a name is routed through the API reader',
        () {
      final u = UserModel.fromJson({
        'id': 'u4',
        'name': 'Sam',
        'isGuest': true,
        'coinBalance': 5,
      });
      expect(u.displayName, 'Sam');
      expect(u.isAnonymous, isTrue);
      expect(u.coinBalance, 5);
      expect(u.uid, 'u4');
    });

    test('the written-back json carries the profile fields and no null device',
        () {
      final json = UserModel.fromApi({'id': 'u5', 'name': 'K'}).toJson();
      expect(json['displayName'], 'K');
      expect(json.containsKey('deviceId'), isFalse);
      expect(json['isAnonymous'], isTrue);
    });
  });
}
