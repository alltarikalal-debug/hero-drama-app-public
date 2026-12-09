import 'dart:convert';
import 'dart:io';

import 'package:drama_now/services/api/mock_payload_zh.dart';
import 'package:flutter_test/flutter_test.dart';

/// The trial payload is what a Chinese viewer actually reads: the titles, the
/// taglines, the genre names, the mission board, the notifications. The l10n
/// layer cannot translate any of it, because it is data, so every one of those
/// strings ships a Chinese variant and this file is the guard that the
/// variants are real, complete, and never disturb the English build.
///
/// A failure names the entry and the string. Fix it by adding the `Zh` twin in
/// `assets/mock/<file>.json`, or - for a string that must stay Latin because it
/// is a brand - by adding it to [_latinOnlyBrands] on purpose.

const _files = ['series', 'rewards', 'notifications', 'home', 'genres'];

/// Strings allowed to render with no Chinese in them on a Chinese screen
/// because they are brands. Empty today: "HERO DRAMA" and "Pro" are l10n keys
/// rather than payload, and every payload string that carries the brand
/// carries it inside a Chinese sentence ("给 HERO DRAMA 评分").
const _latinOnlyBrands = <String>{};

final _cjk = RegExp(r'[\u3400-\u9fff]');

dynamic _payload(String name) =>
    jsonDecode(File('assets/mock/$name.json').readAsStringSync());

dynamic _copy(dynamic value) => jsonDecode(jsonEncode(value));

void _expectChinese(String where, Object? value) {
  expect(value, isA<String>(), reason: '$where is missing from the payload');
  final s = (value as String).trim();
  expect(s, isNotEmpty, reason: '$where is empty');
  expect(
    _latinOnlyBrands.contains(s) || _cjk.hasMatch(s),
    isTrue,
    reason:
        '$where reads "$s" on a Chinese screen. Give it a Zh variant in '
        'the payload, or add it to _latinOnlyBrands if it is a brand.',
  );
}

void main() {
  test('series: every string a Chinese viewer reads is Chinese', () {
    final list = _payload('series') as List;
    localizeZhPayload(list);
    for (final s in list.cast<Map>()) {
      for (final field in const ['title', 'synopsis', 'tagline', 'genreName']) {
        _expectChinese('series/${s['id']}.$field', s[field]);
      }
      final genre = s['genre'];
      if (genre is Map) {
        _expectChinese('series/${s['id']}.genre.name', genre['name']);
      }
    }
  });

  test('home: the section headers are Chinese alone, not bilingual', () {
    final list = _payload('home') as List;
    localizeZhPayload(list);
    for (final sec in list.cast<Map>()) {
      _expectChinese('home/${sec['id']}.title', sec['title']);
      expect(
        '${sec['title']}'.contains('/'),
        isFalse,
        reason:
            'home/${sec['id']}.title still carries an English half: '
            '"${sec['title']}". The zh header is the Chinese alone.',
      );
      if (sec['subtitle'] != null) {
        _expectChinese('home/${sec['id']}.subtitle', sec['subtitle']);
        expect(
          '${sec['subtitle']}'.contains('/'),
          isFalse,
          reason:
              'home/${sec['id']}.subtitle still carries an English half: '
              '"${sec['subtitle']}".',
        );
      }
    }
  });

  test('genres: the payload names the genres the way the chips do', () {
    final payload = _payload('genres') as Map;
    localizeZhPayload(payload);
    for (final g in (payload['genres'] as List).cast<Map>()) {
      _expectChinese('genres/${g['id']}.name', g['name']);
      _expectChinese('genres/${g['id']}.description', g['description']);
    }
    // A chip and the genre it opens must not name the same genre differently,
    // so the payload carries the same words as the app's genre map.
    expect(
      {
        for (final g in (payload['genres'] as List).cast<Map>())
          g['slug']: g['name'],
      },
      {
        'revenge': '复仇',
        'suspense': '悬疑',
        'kids-family': '亲子',
        'werewolf': '狼人',
      },
    );
  });

  test('rewards: every task and mission reads in Chinese', () {
    final payload = _payload('rewards') as Map;
    localizeZhPayload(payload);
    for (final group in const ['tasks', 'missions']) {
      for (final t in (payload[group] as List).cast<Map>()) {
        _expectChinese('rewards/$group/${t['slug']}.title', t['title']);
        _expectChinese(
          'rewards/$group/${t['slug']}.description',
          t['description'],
        );
      }
    }
  });

  test('notifications: every title and body reads in Chinese', () {
    final payload = _payload('notifications') as Map;
    localizeZhPayload(payload);
    for (final n in (payload['items'] as List).cast<Map>()) {
      _expectChinese('notifications/${n['id']}.title', n['title']);
      _expectChinese('notifications/${n['id']}.body', n['body']);
    }
  });

  test('every Zh variant says something the English did not', () {
    for (final name in _files) {
      for (final map in _maps(_payload(name))) {
        for (final entry in map.entries.toList()) {
          final key = '${entry.key}';
          if (!key.endsWith('Zh') || entry.value is! String) continue;
          final english = map[key.substring(0, key.length - 2)];
          if (english is! String) continue;
          // A field that is already Chinese (the Chinese title of a Chinese
          // series) legitimately repeats itself in its Zh twin.
          if (_cjk.hasMatch(english)) continue;
          final zh = (entry.value as String).trim();
          expect(
            zh,
            isNot(english),
            reason: '$name: $key repeats the English "$english"',
          );
          expect(
            _cjk.hasMatch(zh),
            isTrue,
            reason: '$name: $key has no Chinese in it: "$zh"',
          );
        }
      }
    }
  });

  test(
    'an entry with no Chinese variant keeps its English, never invents one',
    () {
      final payload = [
        {
          'id': 'future-series',
          'title': 'A Title With No Chinese',
          'genreName': 'Urban',
        },
      ];
      localizeZhPayload(payload);
      expect(payload.first['title'], 'A Title With No Chinese');
      expect(payload.first['genreName'], 'Urban');
    },
  );

  test('the English build reads the payload the file contains', () {
    for (final name in _files) {
      final original = _payload(name);

      final en = _copy(original);
      expect(
        localizePayloadFor(en, 'en'),
        isFalse,
        reason: '$name: the English path must not write anything',
      );
      expect(
        jsonEncode(en),
        jsonEncode(original),
        reason: '$name: the English payload changed',
      );

      // Any language the interface does not speak is English too.
      final other = _copy(original);
      expect(localizePayloadFor(other, 'es'), isFalse);
      expect(
        jsonEncode(other),
        jsonEncode(original),
        reason: '$name: a non-Chinese pick changed the payload',
      );

      // The Chinese path does change it, or the overlay is dead code.
      final zh = _copy(original);
      expect(localizePayloadFor(zh, 'zh'), isTrue, reason: '$name');
      expect(jsonEncode(zh), isNot(jsonEncode(original)), reason: '$name');
    }
  });
}

/// Every map anywhere in [node], so the variant guard walks the nesting too.
Iterable<Map> _maps(dynamic node) sync* {
  if (node is Map) {
    yield node;
    for (final value in node.values) {
      yield* _maps(value);
    }
  } else if (node is List) {
    for (final value in node) {
      yield* _maps(value);
    }
  }
}
