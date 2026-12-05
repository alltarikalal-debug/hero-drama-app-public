// Defect 121: the About dialog printed the version and the build swapped in
// both languages - "版本 36（构建 1.1.10）" - because the generated method is
// settingsAboutVersion(String build, String version) and the call site passed
// (info.version, info.buildNumber).
//
// Both arguments are Strings, so the compiler cannot see this and the l10n
// method cannot either. Two checks, both of which fail on the swap:
//   1. the generated methods put each argument in its own slot, and
//   2. the call site passes buildNumber first.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/l10n/app_localizations_en.dart';
import 'package:drama_now/l10n/app_localizations_zh.dart';

void main() {
  test('the l10n slots: build first, version second', () {
    // 38 is a build number, 1.1.12 is a version. They cannot be confused here
    // because each one is a different shape.
    expect(AppLocalizationsEn().settingsAboutVersion('38', '1.1.12'),
        contains('Version 1.1.12 (build 38)'));
    expect(AppLocalizationsZh().settingsAboutVersion('38', '1.1.12'),
        contains('版本 1.1.12（构建 38）'));
  });

  test('the About call site passes buildNumber first', () {
    final src = File('lib/presentation/app_settings/app_settings.dart')
        .readAsStringSync();
    final call = RegExp(r'l10n\.settingsAboutVersion\(([^)]*)\)').firstMatch(src);
    expect(call, isNotNull, reason: 'the About dialog call site is gone');
    final args = call!.group(1)!.split(',').map((a) => a.trim()).toList();
    expect(args, ['info.buildNumber', 'info.version'],
        reason: 'the generated method is (build, version); passing '
            '(version, buildNumber) prints them swapped, which is defect 121');
  });
}
