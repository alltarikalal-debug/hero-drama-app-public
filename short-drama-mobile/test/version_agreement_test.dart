// The ZIP and the APK ship as one build, so they have to state one version.
// Nothing in the tree asserted that before this test: the places were bumped
// together by rule and by memory. scripts/check-wiring.mjs compares the same
// strings, but no workflow runs it, and it also carries an unrelated red (two
// ads keys), so a green suite never depended on any of this.
//
// The legacy Cloudflare build (server/) is archived on branch
// archive/server-cloudflare, tag archive-server-1.1.10, and is no longer in
// this tree, so it is compared only when it is present. Reading it
// unconditionally made this test throw on a missing file the moment the archive
// landed - a broken test, not a version disagreement.
//
// Read from the files, not from a copy of the value: a test that hardcodes the
// version would have to be edited in the same commit that bumps it, which is
// the drift it is meant to catch.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('pubspec, the API and the archived server state one version', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final m = RegExp(r'^version:\s*(\S+)', multiLine: true).firstMatch(pubspec);
    expect(m, isNotNull, reason: 'pubspec.yaml has no version line');
    final version = m!.group(1)!;
    expect(RegExp(r'^\d+\.\d+\.\d+\+\d+$').hasMatch(version), isTrue,
        reason: 'version "$version" is not name+build, e.g. 1.1.12+38');

    final paths = ['../backend/src/routes.js'];
    // Present only on the archive branch; absent from this tree by design.
    if (File('../server/src/routes.js').existsSync()) {
      paths.add('../server/src/routes.js');
    }

    for (final path in paths) {
      final src = File(path).readAsStringSync();
      final v = RegExp(r"APP_VERSION = '([^']+)'").firstMatch(src);
      expect(v, isNotNull, reason: '$path has no APP_VERSION');
      expect(v!.group(1), version,
          reason: '$path states ${v.group(1)} but pubspec.yaml states $version. '
              'Bump the three together or the ZIP and the APK disagree.');
    }

    // The CHANGELOG is the document a reviewer reads to learn what is in this
    // build, so its current heading has to name this build. A heading that lags
    // the app is a document that describes a different version.
    final changelog = File('../CHANGELOG.md').readAsStringSync();
    final heading = RegExp(r'^## (\d+\.\d+\.\d+\+\d+)$', multiLine: true)
        .allMatches(changelog)
        .map((m) => m.group(1))
        .toList();
    expect(heading, isNotEmpty,
        reason: 'CHANGELOG.md has no "## name+build" heading');
    expect(heading.first, version,
        reason: 'CHANGELOG.md opens with ${heading.first} but pubspec.yaml '
            'states $version.');
  });
}
