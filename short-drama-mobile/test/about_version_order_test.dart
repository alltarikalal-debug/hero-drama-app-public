// Defect 121: the About dialog printed the version and the build swapped in
// both languages - "版本 36（构建 1.1.10）" - because the generated method took
// (build, version) and the call site passed (info.version, info.buildNumber).
//
// The ARB now declares the placeholders in reading order, so the generated
// method is settingsAboutVersion(String version, String build) and the call
// site passes version first. Both arguments are Strings, so the compiler
// cannot see a swap; two checks can:
//   1. each argument lands in its own slot, and
//   2. the call site passes version first.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/l10n/app_localizations_en.dart';
import 'package:drama_now/l10n/app_localizations_zh.dart';

void main() {
  test('the l10n slots: version first, build second', () {
    // 38 is a build number, 1.1.12 is a version. They cannot be confused here
    // because each one is a different shape.
    expect(AppLocalizationsEn().settingsAboutVersion('1.1.12', '38'),
        contains('Version 1.1.12 (build 38)'));
    expect(AppLocalizationsZh().settingsAboutVersion('1.1.12', '38'),
        contains('版本 1.1.12（构建 38）'));
  });

  test('the About call site passes version first', () {
    final src = File('lib/presentation/app_settings/app_settings.dart')
        .readAsStringSync();
    final call = RegExp(r'l10n\.settingsAboutVersion\(([^)]*)\)').firstMatch(src);
    expect(call, isNotNull, reason: 'the About dialog call site is gone');
    final args = call!.group(1)!.split(',').map((a) => a.trim()).toList();
    expect(args, ['info.version', 'info.buildNumber'],
        reason: 'the generated method is (version, build); passing '
            '(buildNumber, version) prints them swapped, which is defect 121');
  });
}
