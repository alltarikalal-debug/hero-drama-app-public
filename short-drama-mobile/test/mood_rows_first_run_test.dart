// A brand-new viewer has finished nothing, so the finished-driven shelf is
// correctly absent. The intent rows are what must fill that space: they are
// built from the catalogue alone, with no history input at all. This is the
// first-run case, proven on the bundled catalogue the shipped build runs on.
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:drama_now/services/api/mock_api.dart';
import 'package:drama_now/services/discovery/mood_rows.dart';
import 'package:drama_now/services/drama/drama_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await MockApi.instance.ensureLoaded();
  });

  test('a first-run viewer still gets populated intent rows', () async {
    final pool = (await DramaService.instance.fetchForYou(limit: 40)).requireValue;
    expect(pool, isNotEmpty, reason: 'the bundled catalogue has series');

    final rows = MoodRows.build(pool);
    expect(rows, isNotEmpty,
        reason: 'with nothing finished, these rows are the whole shelf');
    final ids = rows.map((r) => r.id).toList();
    expect(ids, contains('start_here'), reason: 'a first-run viewer needs a place to begin');
    expect(ids, contains('top_ten'));
    for (final row in rows) {
      expect(row.series, isNotEmpty);
      expect(row.series.length, lessThanOrEqualTo(20));
    }
  });
}
