import 'dart:convert';
import 'dart:io';

import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/services/api/mock_api.dart';
import 'package:flutter_test/flutter_test.dart';

/// The trial set: six catalogue entries over ten real, locally bundled
/// episodes. These tests pin the wiring so nothing silently falls back to the
/// sample clip, and so the bundled files stay in step with the catalogue.
void main() {
  final series = (jsonDecode(
          File('assets/mock/series.json').readAsStringSync()) as List)
      .cast<Map<String, dynamic>>();
  final trial = series.where((s) => s['trialSet'] == true).toList();

  test('six trial entries, ten bundled episodes between them', () {
    expect(trial.length, 6);
    expect(kTrialEpisodeAssets.length, 10);
    var episodes = 0;
    for (final s in trial) {
      episodes += (s['totalEpisodes'] as num).toInt();
    }
    expect(episodes, 10);
  });

  test('every trial episode id resolves to its own bundled file', () {
    for (final s in trial) {
      final model = SeriesModel.fromJson(s);
      expect(model.trialSet, isTrue, reason: '${model.id} not marked as trial');
      final total = (s['totalEpisodes'] as num).toInt();
      for (var n = 1; n <= total; n++) {
        final id = '${s['id']}-ep$n';
        final asset = localEpisodeAsset(id);
        expect(asset, isNotNull, reason: '$id has no bundled file');
        expect(asset, isNot(kSampleVideoUrl));
        expect(asset, startsWith('asset:assets/episodes/'));
        expect(File(asset!.substring('asset:'.length)).existsSync(), isTrue,
            reason: '$id points at a file that is not in the repo');
      }
    }
  });

  test('a non-trial episode still plays the sample clip', () {
    expect(localEpisodeAsset('some-synthetic-series-ep1'), isNull);
    expect(localEpisodeAsset('trial-war-god-ep3'), isNull);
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
