import 'package:flutter_test/flutter_test.dart';
import 'package:drama_now/services/festivals.dart';

void main() {
  test('festival windows', () {
    expect(festivalFor(DateTime(2027, 2, 6))?.greeting(), 'Happy New Year');
    expect(festivalFor(DateTime(2027, 2, 3))?.id, 'spring27');
    expect(festivalFor(DateTime(2027, 2, 14)), null);
    expect(festivalFor(DateTime(2027, 9, 16))?.id, 'mid27');
    expect(festivalFor(DateTime(2026, 12, 1)), null);
  });
}
