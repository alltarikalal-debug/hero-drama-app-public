import 'package:drama_now/models/drama/sponsor_model.dart';
import 'package:drama_now/presentation/drama/widgets/sponsor_strip.dart';
import 'package:drama_now/providers/drama/drama_providers.dart';
import 'package:drama_now/services/api/mock_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

/// A sponsor as a real server sends one: a name, a logo on a host, a link.
const _real = SponsorModel(
  id: 'sp-1',
  name: 'Acme Bank',
  logoUrl: 'https://cdn.example.com/acme.png',
  linkUrl: 'https://acme.example.com',
);

Future<void> _show(WidgetTester t, List<SponsorModel> sponsors) async {
  t.view.physicalSize = const Size(320, 568);
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  final c = ProviderContainer(overrides: [
    sponsorsProvider.overrideWith((ref, key) async => sponsors),
  ]);
  addTearDown(c.dispose);
  await t.pumpWidget(UncontrolledProviderScope(
    container: c,
    child: Sizer(
      builder: (_, __, ___) =>
          const MaterialApp(home: Scaffold(body: SponsorStrip())),
    ),
  ));
  await t.pump(const Duration(milliseconds: 100));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the offline demo payload ships no sponsors', () async {
    SharedPreferences.setMockInitialValues({});
    final m = MockApi.instance;
    await m.ensureLoaded();
    final res = m.respond('GET', '/sponsors', {})!;
    final list = (res['data'] as Map)['sponsors'] as List;
    expect(list, isEmpty,
        reason: 'the demo payload must not carry invented brands');
  });

  testWidgets('with no sponsors the strip paints nothing and reserves no height',
      (t) async {
    await _show(t, const []);
    expect(find.textContaining('Sponsored'), findsNothing);
    expect(find.text('赞助商'), findsNothing);
    expect(find.byType(ListView), findsNothing);
    expect(t.getSize(find.byType(SponsorStrip)), Size.zero);
  });

  testWidgets('a sponsor with a real logo renders', (t) async {
    await _show(t, const [_real]);
    expect(find.text('Sponsored by'), findsOneWidget);
    expect(find.byKey(const ValueKey('sponsor-sp-1')), findsOneWidget);
    expect(t.getSize(find.byType(SponsorStrip)).height, greaterThan(0));
  });

  testWidgets('a sponsor with no logo is not drawn as a wordmark', (t) async {
    await _show(t, const [SponsorModel(id: 'sp-2', name: 'No Logo Ltd')]);
    expect(find.textContaining('Sponsored'), findsNothing);
    expect(find.byKey(const ValueKey('sponsor-sp-2')), findsNothing);
    expect(t.getSize(find.byType(SponsorStrip)), Size.zero);
  });
}
