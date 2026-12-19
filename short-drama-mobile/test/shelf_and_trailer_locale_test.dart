// Batch 3b, both languages side by side.
//
// The shelf title "Because you watched X" was built in code with the series name
// glued into an English sentence, which is the defect the home shelf titles had:
// Chinese puts the name in a different place, so the sentence has to be the
// translation's to arrange, not the code's. It is an ARB placeholder now, and so
// are the trial-set label's count and the chest toast's two halves.
//
// The screens themselves are guarded by chinese_strings_test's banned literals
// (the old code shapes cannot come back), and this test pins what each language
// actually says, including where the number or the name lands.

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final zh = lookupAppLocalizations(const Locale('zh'));

  test('the shelf names the series inside the sentence, in each language', () {
    expect(en.discoverBecauseYouWatched('The CEO'), 'Because you watched The CEO');
    expect(zh.discoverBecauseYouWatched('总裁'), '因为你看过 总裁');
    // The name is the caller's, in both: neither language hard-codes a position
    // the code has to guess.
    expect(en.discoverBecauseYouWatched('A'), isNot(zh.discoverBecauseYouWatched('A')));
  });

  test('the trial set is singular at one and plural above it, in English', () {
    expect(en.seriesTrialSet(1), 'Trial set: 1 bundled episode, plays offline');
    expect(en.seriesTrialSet(3), 'Trial set: 3 bundled episodes, plays offline');
    // Chinese does not agree with the number, and says the same thing for both.
    expect(zh.seriesTrialSet(1), '试看 · 本地试播集：1 集，离线可播');
    expect(zh.seriesTrialSet(3), '试看 · 本地试播集：3 集，离线可播');
  });

  test('the trailer copy and the chest toast read the same in both', () {
    expect(en.seriesTrailer, 'Trailer');
    expect(zh.seriesTrailer, '预告片');
    expect(en.trailerUnavailable, 'This trailer will not play right now');
    expect(zh.trailerUnavailable, '预告片暂时无法播放');
    // Two placeholders, and the double spaces the toast has always had.
    expect(en.playerChestToast('Coins', 20), 'Chest  Coins  +20');
    expect(zh.playerChestToast('金币', 20), '宝箱  金币  +20');
  });
}
