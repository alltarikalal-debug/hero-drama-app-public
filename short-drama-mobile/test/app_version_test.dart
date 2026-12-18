// Defect 111: the About block's fallback version was the literal '1.0.4',
// four releases behind the build. It is now kAppVersionFallback, and this test
// makes the three-place version rule cover it: a bump that misses this file
// fails here instead of shipping a stale About screen.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/core/app_version.dart';

void main() {
  test('the fallback version matches pubspec', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final m = RegExp(r'^version:\s*(\S+)$', multiLine: true).firstMatch(pubspec);
    expect(m, isNotNull, reason: 'pubspec has no version line');
    expect(kAppVersionFallback, m!.group(1));
  });

  test('nothing hardcodes an old version in the legal screens', () {
    final src = File('lib/presentation/legal/legal_screens.dart').readAsStringSync();
    expect(RegExp(r"'1\.0\.\d'").hasMatch(src), isFalse,
        reason: 'the About block must not fall back to a literal version');
    expect(src.contains('kAppVersionFallback'), isTrue);
  });
}
