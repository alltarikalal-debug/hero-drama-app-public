// Item 11: the companion's in-episode lines.
//
// The words are data in both languages, keyed to fractions of the episode, and
// each moment is said at most once. These pin the selection and the ordering,
// including what happens when a viewer scrubs.
import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/core/zt.dart';
import 'package:drama_now/services/character/episode_moments.dart';

void main() {
  test('every moment has words in both languages', () {
    for (final m in EpisodeMoments.moments) {
      expect(m.zh, isNotEmpty, reason: '${m.id} has no Chinese line');
      expect(m.en, isNotEmpty, reason: '${m.id} has no English line');
      for (final l in m.en) {
        expect(l.trim(), isNotEmpty);
        // The lines have to be true of any episode: no series or character
        // names, which would be wrong for the other three series.
        expect(l.toLowerCase(), isNot(contains('trial-')));
      }
    }
  });

  test('the line follows the language of the screen', () {
    final zhBefore = ZT.code;
    addTearDown(() => ZT.code = zhBefore);

    ZT.code = 'en';
    expect(EpisodeMoments.line('opening'), isNotEmpty);
    expect(
        EpisodeMoments.line('opening', salt: 0),
        anyOf(EpisodeMoments.moments.first.en));

    ZT.code = 'zh';
    expect(EpisodeMoments.line('opening', salt: 0),
        anyOf(EpisodeMoments.moments.first.zh));
  });

  test('each moment is said once, in order', () {
    final t = MomentTracker();
    final said = <String>[];

    // Walk a normal playback through the whole episode.
    for (var p = 0.0; p <= 1.0; p += 0.01) {
      final line = t.poll(p);
      if (line != null && line.isNotEmpty) said.add(line);
    }

    expect(said.length, EpisodeMoments.moments.length,
        reason: 'one line per moment, no repeats');
    expect(t.said.length, EpisodeMoments.moments.length);
  });

  test('a seek to the end says one line, not four at once', () {
    final t = MomentTracker();
    final first = t.poll(0.95);
    expect(first, isNotNull);
    expect(t.poll(0.96), isNull);
    expect(t.said.length, EpisodeMoments.moments.length);
  });

  test('a seek backwards does not replay what was said', () {
    final t = MomentTracker();
    t.poll(0.4); // opening + turn
    expect(t.poll(0.1), isNull, reason: 'the opening was already said');
    expect(t.poll(0.5), isNull);
  });

  test('nothing is said at the very start or for a bad progress', () {
    final t = MomentTracker();
    expect(t.poll(0), isNull);
    expect(t.poll(-1), isNull);
    expect(t.poll(double.nan), isNull);
  });

  test('reset lets a new episode speak again', () {
    final t = MomentTracker();
    t.poll(0.95);
    t.reset();
    expect(t.poll(0.1), isNotNull);
  });
}
