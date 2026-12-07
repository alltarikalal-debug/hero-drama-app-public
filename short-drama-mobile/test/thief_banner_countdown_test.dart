// Defect 118: the warning banner put its minutes inside one sentence
// ("The Coin Thief arrives in 40 min. Stay in the app."), so at 320 the ellipsis
// ate the time and the banner lost the only thing it exists to say.
//
// The lead is now a fixed phrase and the time is drawn in its own right-hand
// slot, the same slot the active phase gives its clock. This asserts the number
// is in that slot and not in the ellipsized text.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/core/zt.dart';
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/thief/thief_card.dart';
import 'package:drama_now/services/thief/coin_thief.dart';
import 'package:drama_now/services/thief/thief_runtime.dart';

void main() {
  tearDown(() => ThiefRuntime.instance.state.value = null);

  for (final w in const [320.0, 412.0]) {
    testWidgets('the warning banner keeps its minutes at $w', (t) async {
      t.view.physicalSize = Size(w, 640);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      ThiefRuntime.instance.state.value = ThiefState(
          phase: ThiefPhase.warning,
          needed: 3,
          spawnAt: DateTime.now().add(const Duration(minutes: 40)));
      await t.pumpWidget(MaterialApp(
          home: Scaffold(
              body: Column(children: [ThiefBanner(onTap: () {})]))));
      await t.pump();

      final countdown = find.byKey(const ValueKey('thief-banner-countdown'));
      expect(countdown, findsOneWidget);
      final label = t.widget<Text>(countdown).data ?? '';
      expect(RegExp(r'\d').hasMatch(label), isTrue,
          reason: 'the slot must carry the minutes, not the prose');

      // and the prose is the fixed lead, so there is nothing for the ellipsis
      // to take: the number is not in it
      final lead = t.widget<Text>(find.text('Coin Thief arrives in'));
      expect(RegExp(r'\d').hasMatch(lead.data ?? ''), isFalse);

      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 30));
    });
  }

  for (final w in const [320.0, 412.0]) {
    for (final lang in const ['zh', 'en']) {
      testWidgets('the active banner never cuts its timestamp at $w $lang',
          (t) async {
        ZT.code = lang;
        t.view.physicalSize = Size(w, 640);
        t.view.devicePixelRatio = 1.0;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        final strike = DateTime.now().add(const Duration(minutes: 20));
        ThiefRuntime.instance.state.value = ThiefState(
            phase: ThiefPhase.active,
            progress: 1,
            needed: 3,
            remaining: const Duration(minutes: 20),
            strikeAt: strike);
        await t.pumpWidget(MaterialApp(
            locale: Locale(lang),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(body: Column(children: [ThiefBanner(onTap: () {})]))));
        await t.pump();

        final countdown = find.byKey(const ValueKey('thief-banner-countdown'));
        expect(countdown, findsOneWidget);
        final slot = t.widget<Text>(countdown);
        expect(RegExp(r'^\d{1,2}:\d{2}$').hasMatch(slot.data ?? ''), isTrue,
            reason: 'the pinned slot carries the strike time itself');

        // the sentence must not carry a time at all: nothing for the ellipsis
        // to cut
        final message = t.widget<Text>(find.byKey(const ValueKey('thief-banner-message')));
        expect(RegExp(r'\d{1,2}:\d{2}').hasMatch(message.data ?? ''), isFalse,
            reason: 'a timestamp inside the ellipsized sentence is the defect');

        // and the pinned slot fits on the banner
        final banner = t.getRect(find.byType(ThiefBanner));
        final slotRect = t.getRect(countdown);
        expect(slotRect.right, lessThanOrEqualTo(banner.right));
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 30));
      });
    }
  }
}
