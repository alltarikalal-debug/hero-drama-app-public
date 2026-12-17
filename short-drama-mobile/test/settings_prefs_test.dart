// INST-10 Wave 1, batch 2: Settings.
//
// Device-level settings live in SharedPreferences only and are read
// synchronously all over the app, so their defaults matter as much as their
// values: a fresh install must start with the screen kept awake, haptics on,
// app lock off, the Arena and companion cards showing, and the interest picker
// still to come. These tests pin the defaults, the round trip, and the one
// setting the shipping build deliberately refuses to change.

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:drama_now/services/home_prefs.dart';
import 'package:drama_now/services/interest_prefs.dart';
import 'package:drama_now/services/luxury_settings_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('device settings', () {
    test('a fresh install starts on the shipping defaults', () async {
      final s = LuxurySettingsService.forTest();
      await s.load();
      expect(s.isLoaded, isTrue);
      expect(s.keepScreenOn, isTrue);
      expect(s.hapticsEnabled, isTrue);
      expect(s.appLockEnabled, isFalse);
    });

    test('a toggle survives a reload', () async {
      final first = LuxurySettingsService.forTest();
      await first.load();
      await first.setKeepScreenOn(false);
      await first.setHapticsEnabled(false);
      await first.setAppLockEnabled(true);

      final second = LuxurySettingsService.forTest();
      await second.load();
      expect(second.keepScreenOn, isFalse);
      expect(second.hapticsEnabled, isFalse);
      expect(second.appLockEnabled, isTrue);
    });

    test('a toggle notifies its listeners', () async {
      final s = LuxurySettingsService.forTest();
      await s.load();
      var notifications = 0;
      s.addListener(() => notifications++);
      await s.setHapticsEnabled(false);
      expect(notifications, greaterThan(0));
    });

    test('the shipping build keeps screenshot protection on', () async {
      final s = LuxurySettingsService.forTest();
      await s.load();
      expect(LuxurySettingsService.protectionLocked, isTrue,
          reason: 'the shipping build must not let the user switch '
              'screenshot protection off');
      expect(s.protectionLevel, ProtectionLevel.wholeApp);
      await s.setProtectionLevel(ProtectionLevel.off);
      expect(s.protectionLevel, ProtectionLevel.wholeApp,
          reason: 'a locked build changed the protection level');
    });

    test('a stored setting is honoured on the next launch', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'luxury_keep_screen_on': false,
        'luxury_haptics': false,
        'luxury_app_lock': true,
      });
      final s = LuxurySettingsService.forTest();
      await s.load();
      expect(s.keepScreenOn, isFalse);
      expect(s.hapticsEnabled, isFalse);
      expect(s.appLockEnabled, isTrue);
    });
  });

  group('home cards', () {
    test('the Arena and companion cards show by default and can be hidden',
        () async {
      final prefs = HomePrefs.instance;
      await Future<void>.delayed(Duration.zero);
      expect(prefs.showArena.value, isTrue);
      expect(prefs.showCompanion.value, isTrue);

      await prefs.setArena(false);
      expect(prefs.showArena.value, isFalse);
      final stored = await SharedPreferences.getInstance();
      expect(stored.getBool('home_show_arena'), isFalse);

      await prefs.setCompanion(false);
      expect(prefs.showCompanion.value, isFalse);
      expect((await SharedPreferences.getInstance())
          .getBool('home_show_companion'), isFalse);

      await prefs.setArena(true);
      await prefs.setCompanion(true);
    });
  });

  group('the interest picker', () {
    test('a new viewer has not finished it and has picked nothing', () async {
      expect(await InterestPrefs.isDone(), isFalse);
      expect(await InterestPrefs.genres(), isEmpty);
      expect(await InterestPrefs.country(), isNull);
    });

    test('what was picked comes back, and the picker never returns',
        () async {
      await InterestPrefs.save(genres: ['Werewolf', 'Revenge'], country: 'eg');
      expect(await InterestPrefs.isDone(), isTrue);
      expect(await InterestPrefs.genres(), ['Werewolf', 'Revenge']);
      expect(await InterestPrefs.country(), 'eg');
    });
  });
}
