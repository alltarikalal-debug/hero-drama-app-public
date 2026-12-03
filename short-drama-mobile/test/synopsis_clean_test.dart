import 'package:drama_now/models/drama/series_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('production notes are stripped from the synopsis', () {
    expect(
        cleanSynopsis(
            'Trial: source episode EP002 only; EP001 was not usable. Horror, mystery. Trial set: 1 bundled episode(s) play offline.'),
        'Horror, mystery.');
    expect(
        cleanSynopsis(
            'English werewolf romance. Trial set: 3 bundled episode(s) play offline.'),
        'English werewolf romance.');
    expect(cleanSynopsis('Trial set: 3 bundled episode(s) play offline.'), isNull);
    expect(cleanSynopsis('A real blurb. Second sentence!'),
        'A real blurb. Second sentence!');
    expect(cleanSynopsis(null), isNull);
  });
}
