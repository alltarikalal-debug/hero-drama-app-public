import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/presentation/drama/my_list_content.dart';
import 'package:drama_now/providers/drama/drama_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

SeriesModel _s(String id) => SeriesModel(
    id: id, slug: id, title: 'Title $id', coverImageUrl: 'https://x.test/a.jpg');

class _Saved extends Notifier<List<SeriesModel>> {
  @override
  List<SeriesModel> build() => const [];
  void set(List<SeriesModel> v) => state = v;
}

final _saved = NotifierProvider<_Saved, List<SeriesModel>>(_Saved.new);

Widget _app() => ProviderScope(
      overrides: [
        myListProvider.overrideWith((ref) async => ref.watch(_saved)),
        watchHistoryProvider.overrideWith((ref) async => const []),
      ],
      child: Sizer(
        builder: (_, __, ___) =>
            const MaterialApp(home: Scaffold(body: MyListContent())),
      ),
    );

// Sizer's sp scale inflates the tab labels in the test harness. Draining the
// exception queue here used to hide whatever else the frame threw, including a
// widget that never laid out. These tests assert that nothing was thrown; if a
// known harness overflow comes back, name that exception and assert it, do not
// empty the queue.
Future<void> _pump(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 50));
  expect(t.takeException(), isNull);
}

void main() {
  testWidgets('item already in the list: opens on My collection', (t) async {
    await t.binding.setSurfaceSize(const Size(1000, 1600));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(ProviderScope(
      overrides: [
        myListProvider.overrideWith((ref) async => [_s('a')]),
        watchHistoryProvider.overrideWith((ref) async => const []),
      ],
      child: Sizer(
          builder: (_, __, ___) =>
              const MaterialApp(home: Scaffold(body: MyListContent()))),
    ));
    await _pump(t);
    expect(find.text('Nothing watched yet'), findsNothing);
  });

  testWidgets('item added after the page was built: switches to collection',
      (t) async {
    await t.binding.setSurfaceSize(const Size(1000, 1600));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(_app());
    await _pump(t);
    expect(find.text('Nothing watched yet'), findsOneWidget);
    final scope = ProviderScope.containerOf(t.element(find.byType(MyListContent)));
    scope.read(_saved.notifier).set([_s('b')]);
    await _pump(t);
    expect(find.text('Nothing watched yet'), findsNothing);
  });

  testWidgets('a tab the user picked is not overridden', (t) async {
    await t.binding.setSurfaceSize(const Size(1000, 1600));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(_app());
    await _pump(t);
    await t.tap(find.text('RECENTLY WATCHED'));
    await t.pump();
    final scope = ProviderScope.containerOf(t.element(find.byType(MyListContent)));
    scope.read(_saved.notifier).set([_s('c')]);
    await _pump(t);
    expect(find.text('Nothing watched yet'), findsOneWidget);
  });
}
