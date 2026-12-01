import 'package:flutter_test/flutter_test.dart';
import 'package:drama_now/services/recommend.dart';

void main() {
  const all = [RecItem('1', 'Romance'), RecItem('2', 'Revenge'), RecItem('3', 'Revenge'), RecItem('4', 'Fantasy')];
  test('character picks its genre, skips finished', () {
    final d = DateTime(2026, 1, 1);
    expect(recommendFor('shenyue', all, {}, day: d), '1');
    expect({'2', '3'}.contains(recommendFor('huoling', all, {}, day: d)), true);
    expect(recommendFor('huoling', all, {'2'}, day: d), '3');
  });
  test('falls back to any unfinished, null when all done', () {
    expect(recommendFor('xuelian', all, {}, day: DateTime(2026, 1, 1)) != null, true);
    expect(recommendFor('xuelian', all, {'1', '2', '3', '4'}), null);
  });
  test('recap has emotions and no titles', () {
    final r = recapEmotions(all, {'2', '3', '1'});
    expect(r.first, ('Fierce', 2));
    expect(recapLine(r, 3), contains('Fierce'));
    expect(recapLine([], 0), contains('No stamps yet'));
  });
}
