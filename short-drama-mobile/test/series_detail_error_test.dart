// Item 115: a failed series detail has to reach the viewer.
//
// riverpod 3 retries a failed provider automatically, and through every retry
// the state is AsyncLoading with the previous error attached. AsyncValue.when
// without skipLoadingOnReload/skipLoadingOnRefresh maps that to the loading
// branch, so the error view was never built: the viewer sat on a spinner that
// never ended, on the screen where they have already picked a show.
//
// This is the test that would have caught it. It fails on the old code (the
// screen shows a spinner) and passes with the flags plus the real error view.
import 'package:drama_now/presentation/drama/series_detail_screen.dart';
import 'package:drama_now/providers/drama/drama_providers.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/widgets/network_state_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

Widget host() {
  return ProviderScope(
    overrides: [
      // A provider that fails immediately: exactly the case the audit measured,
      // where the failure is fast and the retry is what hides it.
      seriesDetailProvider.overrideWith(
          (ref, seriesId) async => throw StateError('series request failed')),
    ],
    child: p.ChangeNotifierProvider<CharacterService>(
      create: (_) => CharacterService(),
      child: Sizer(
        builder: (_, __, ___) => const MaterialApp(
            home: SeriesDetailScreen(seriesId: 'missing')),
      ),
    ),
  );
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('a failed series detail shows the error view, not a spinner',
      (tester) async {
    await tester.pumpWidget(host());
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      tester.takeException();
    }

    expect(find.byType(NetworkStateView), findsOneWidget,
        reason: 'the failure never reached the screen: the viewer is on the '
            'loading branch while riverpod retries');
    expect(find.byType(CircularProgressIndicator), findsNothing,
        reason: 'a spinner is still drawn where the error belongs');
  });

  testWidgets('the error view offers a retry', (tester) async {
    await tester.pumpWidget(host());
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      tester.takeException();
    }

    final view = tester.widget<NetworkStateView>(find.byType(NetworkStateView));
    expect(view.onRetry, isNotNull,
        reason: 'the series page error is a dead end with no way to try again');
  });
}
