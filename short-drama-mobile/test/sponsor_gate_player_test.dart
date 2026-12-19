import 'package:drama_now/models/drama/sponsor_model.dart';
import 'package:drama_now/presentation/drama/widgets/sponsor_strip.dart';
import 'package:drama_now/presentation/drama/widgets/sponsor_watermark.dart';
import 'package:drama_now/providers/drama/drama_providers.dart';
import 'package:flutter/material.dart';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

/// The player and the watermark sit on the same empty payload the Home strip
/// does, so a brand we invented cannot reach a viewer through either of them.
class _Playhead extends ChangeNotifier {
  void tick() => notifyListeners();
}

Future<ProviderContainer> _mount(WidgetTester t, Widget child) async {
  t.view.physicalSize = const Size(320, 568);
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  final c = ProviderContainer(overrides: [
    sponsorsProvider.overrideWith((ref, key) async => const <SponsorModel>[]),
  ]);
  addTearDown(c.dispose);
  await t.pumpWidget(UncontrolledProviderScope(
    container: c,
    child: Sizer(builder: (_, __, ___) => MaterialApp(home: Scaffold(body: child))),
  ));
  await t.pump(const Duration(milliseconds: 100));
  return c;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the player strip reserves no height when the payload is empty',
      (t) async {
    await _mount(t, const SponsorStrip(playerSeriesId: 'p:1'));
    expect(t.getSize(find.byType(SponsorStrip)), Size.zero);
    expect(find.byType(ListView), findsNothing);
    expect(find.byType(Image), findsNothing);
    expect(find.textContaining('Sponsored'), findsNothing);
  });

  testWidgets('the watermark paints nothing across the playhead', (t) async {
    final playhead = _Playhead();
    addTearDown(playhead.dispose);
    var seconds = 0;
    await _mount(
      t,
      SponsorWatermark(
        providerKey: 'p:1',
        listenable: playhead,
        positionOf: () => Duration(seconds: seconds),
      ),
    );
    for (final s in [0, 2, 5, 12, 40]) {
      seconds = s;
      playhead.tick();
      await t.pump(const Duration(milliseconds: 50));
      expect(find.byType(Image), findsNothing, reason: 'playhead ${s}s');
      expect(find.byType(SponsorWatermark), findsOneWidget);
      expect(t.getSize(find.byType(SponsorWatermark)), Size.zero,
          reason: 'playhead ${s}s');
    }
  });

  test('no invented brand image is left on disk or in the asset list', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec.contains('assets/sponsors'), isFalse,
        reason: 'the sponsors asset directory must not be registered');
    for (final n in [1, 2, 3, 4, 5]) {
      expect(File('assets/sponsors/sponsor_$n.png').existsSync(), isFalse,
          reason: 'sponsor_$n.png must not ship');
    }
  });
}
