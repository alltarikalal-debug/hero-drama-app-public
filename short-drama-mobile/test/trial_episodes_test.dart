import 'dart:convert';
import 'dart:io';

import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/services/api/mock_api.dart';
import 'package:flutter_test/flutter_test.dart';

/// The trial set: four catalogue entries over ten real, locally bundled
/// episodes, all from the verified-clean list. These tests pin the wiring so nothing silently falls back to the
/// sample clip, and so the bundled files stay in step with the catalogue.
///
/// Exception, owner-approved 2026-12-04 (wamid ...ACC4919EABB84EBE156A461DC493E2467A):
/// wolf-king-twins and war-god list TEN episodes each so the coin-lock flow is
/// reachable; episodes 4-10 have no bundled file and play the sample clip on
/// purpose, priced by the unlock ladder.
void main() {
  final series = (jsonDecode(
          File('assets/mock/series.json').readAsStringSync()) as List)
      .cast<Map<String, dynamic>>();
  final trial = series.where((s) => s['trialSet'] == true).toList();

  // Ten bundled files across four series (3 + 3 + 3 + 1); two series list
  // ten episodes each so episodes 4-10 exercise the lock flow.
  test('four trial entries, ten bundled episodes between them', () {
    expect(trial.length, 4);
    expect(kTrialEpisodeAssets.length, 10);
    var episodes = 0;
    for (final s in trial) {
      episodes += (s['totalEpisodes'] as num).toInt();
    }
    expect(episodes, 24);
  });

  test('the bundled files total exactly the verified 35,126,874 bytes', () {
    var bytes = 0;
    for (final asset in kTrialEpisodeAssets.values) {
      bytes += File(asset.substring('asset:'.length)).lengthSync();
    }
    expect(bytes, 35126874);
  });

  test('every bundled trial episode id resolves to its own bundled file', () {
    for (final s in trial) {
      final model = SeriesModel.fromJson(s);
      expect(model.trialSet, isTrue, reason: '${model.id} not marked as trial');
      final bundled = kTrialEpisodeAssets.keys
          .where((id) => id.startsWith('${s['id']}-ep'))
          .length;
      for (var n = 1; n <= bundled; n++) {
        final id = '${s['id']}-ep$n';
        final asset = localEpisodeAsset(id);
        expect(asset, isNotNull, reason: '$id has no bundled file');
        expect(asset, isNot(kSampleVideoUrl));
        expect(asset, startsWith('asset:assets/episodes/'));
        expect(File(asset!.substring('asset:'.length)).existsSync(), isTrue,
            reason: '$id points at a file that is not in the repo');
      }
      // Beyond the bundled files: no episode id may silently claim a file;
      // the lock-flow episodes play the sample clip instead.
      final total = (s['totalEpisodes'] as num).toInt();
      for (var n = bundled + 1; n <= total; n++) {
        expect(localEpisodeAsset('${s['id']}-ep$n'), isNull,
            reason: 'ep$n should fall back to the sample clip');
      }
    }
  });

  test('a non-trial episode still plays the sample clip', () {
    expect(localEpisodeAsset('some-synthetic-series-ep1'), isNull);
    expect(localEpisodeAsset('trial-war-god-ep4'), isNull);
  });

  test('the synthetic catalogue never claims to be the trial set', () {
    final synthetic = series.where((s) => s['trialSet'] != true);
    expect(synthetic.any((s) => s['id'].toString().startsWith('trial-')),
        isFalse);
    expect(trial.every((s) => s['id'].toString().startsWith('trial-')), isTrue);
  });

  test('the episodes folder is declared in pubspec', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec.contains('- assets/episodes/'), isTrue);
  });
}
