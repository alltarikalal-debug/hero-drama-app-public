import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/missions/missions_screen.dart';
import 'package:drama_now/services/missions/mission_board.dart';
import 'package:drama_now/services/missions/mission_catalog.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Audit item 2, the Missions banner sentence.
///
/// The headline used to be assembled in English inside the widget, so a Chinese
/// Missions screen read "Next: 1 episode in the peak hour today · +8 coins".
/// These tests pin both languages: English has to read exactly as it did, and
/// Chinese has to be Chinese all the way through, with no Latin left in it.

MissionStatus _st({
  required MissionMetric metric,
  required MissionScope scope,
  int target = 3,
  int progress = 2,
  int coins = 8,
}) =>
    MissionStatus(
      def: MissionDef(
        id: 'x',
        scope: scope,
        metric: metric,
        target: target,
        coins: coins,
        title: 't',
        description: 'd',
      ),
      progress: progress,
      claimed: false,
      claimKey: 'x',
    );

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final zh = lookupAppLocalizations(const Locale('zh'));

  test('the English sentence reads as it always did', () {
    expect(
        missionNextUpLine(
            en,
            _st(
                metric: MissionMetric.peakEpisodes,
                scope: MissionScope.daily,
                target: 1,
                progress: 0)),
        'Next: 1 episode in the peak hour today · +8 coins');
    expect(
        missionNextUpLine(
            en,
            _st(
                metric: MissionMetric.episodes,
                scope: MissionScope.weekly,
                target: 15,
                progress: 12)),
        'Next: 3 more episodes this week · +8 coins');
    expect(
        missionNextUpLine(
            en,
            _st(
                metric: MissionMetric.seriesFinished,
                scope: MissionScope.lifetime,
                target: 2,
                progress: 0)),
        'Next: 2 more series finished in total · +8 coins');
  });

  test('the Chinese sentence is Chinese for the audit frame case', () {
    final s = missionNextUpLine(
        zh,
        _st(
            metric: MissionMetric.peakEpisodes,
            scope: MissionScope.daily,
            target: 1,
            progress: 0));
    expect(s, contains('金币'), reason: s);
    expect(s, contains('集'), reason: s);
    expect(s, isNot(contains('Next')), reason: s);
    // ignore: avoid_print
    print('MISSIONS_ZH $s');
  });

  test('every metric and scope is localized in Chinese', () {
    for (final metric in MissionMetric.values) {
      for (final scope in MissionScope.values) {
        final s = missionNextUpLine(zh, _st(metric: metric, scope: scope));
        expect(RegExp(r'[A-Za-z]').hasMatch(s), isFalse,
            reason: '$metric/$scope left Latin in the Chinese sentence: $s');
        expect(s, contains('金币'), reason: '$metric/$scope: $s');
      }
    }
  });
}
