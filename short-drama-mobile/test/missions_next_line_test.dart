import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/missions/missions_screen.dart';
import 'package:drama_now/services/missions/mission_board.dart';
import 'package:drama_now/services/missions/mission_catalog.dart';
import 'package:drama_now/core/zt.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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

  // A duration printed inside a sentence split across a line at 320
  // ("11小" / "时41分"), so the header prints it in a clause of its own. This
  // is the check that the clause stays one line at the narrowest width, for
  // every shape a countdown takes.
  testWidgets('a countdown clause never wraps at 320', (t) async {
    ZT.code = 'zh';
    addTearDown(() => ZT.code = 'en');
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    for (final d in const [
      Duration(hours: 11, minutes: 41),
      Duration(days: 3, hours: 4),
      Duration(minutes: 12),
    ]) {
      final label = shortDuration(d);
      await t.pumpWidget(MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Center(
            child: SizedBox(
                width: 290,
                child: Text(zh.missionsResetsIn(label), maxLines: 1)),
          ),
        ),
      ));
      await t.pump();
      final rp = t.renderObject<RenderParagraph>(find.byType(RichText).last);
      // ignore: avoid_print
      print('DURATION $label overflowed=${rp.didExceedMaxLines} '
          'w=${rp.size.width.toStringAsFixed(1)} h=${rp.size.height.toStringAsFixed(1)}');
      expect(rp.didExceedMaxLines, isFalse,
          reason: 'the countdown clause needs more than one line at 320: $label');
    }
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
