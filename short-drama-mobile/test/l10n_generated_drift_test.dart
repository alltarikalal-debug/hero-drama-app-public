// The generated localizations and the ARB they come from.
//
// The generated Dart is checked in: no CI job runs gen-l10n, so a key can be
// added to the ARB files and never reach the class every call site reads. A
// call site usually catches that by failing to compile - but only when
// something calls the key. A key added for a later screen does not, and it
// reads as a finished string until the day someone uses it.
//
// This is the guard for that gap: every key in app_en.arb has to exist in the
// abstract class and in both language implementations. chinese_strings_test
// covers the other half - that each English key has a Chinese value, and that
// no Chinese value is left in Latin.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final en = jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync())
      as Map<String, dynamic>;
  final keys = en.keys.where((k) => !k.startsWith('@')).toList();

  const paths = <String>[
    'lib/l10n/app_localizations.dart',
    'lib/l10n/app_localizations_en.dart',
    'lib/l10n/app_localizations_zh.dart',
  ];

  test('the ARB parsed', () {
    expect(keys.length, greaterThan(500),
        reason: 'app_en.arb parsed to ${keys.length} keys, so this guard is '
            'reading the wrong file and every case below would pass vacuously');
  });

  for (final path in paths) {
    test('every ARB key is in ${path.split('/').last}', () {
      final src = File(path).readAsStringSync();
      final missing = <String>[
        for (final k in keys)
          if (!RegExp(r'\b' + RegExp.escape(k) + r'\b\s*(\(|=>|;)')
              .hasMatch(src))
            k,
      ];
      expect(missing, isEmpty,
          reason: 'these keys are in app_en.arb but not in $path: '
              '${missing.take(10).toList()}. The generated file is checked in '
              'and nothing regenerates it, so add the getter by hand, in the '
              'format the generator writes.');
    });
  }
}
