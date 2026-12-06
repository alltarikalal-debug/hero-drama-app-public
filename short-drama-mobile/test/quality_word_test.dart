// Defect 125: the quality sheet's top row and the top-bar quality chip used
// l10n.playerOriginal, the audio word (原声, "original sound"), so a Chinese
// viewer read 原声 / 720p / 1080p in a list about video quality.
//
// The quality surfaces now use playerOriginalQuality (原画 / "Original
// quality"), and playerOriginal stays with the dub and caption sheets, where the
// word is about audio and is right. This asserts the two are different strings
// and that neither quality surface resolves to the audio one.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/l10n/app_localizations_en.dart';
import 'package:drama_now/l10n/app_localizations_zh.dart';

void main() {
  test('the quality word is not the audio word', () {
    final en = AppLocalizationsEn();
    final zh = AppLocalizationsZh();
    expect(en.playerOriginalQuality, isNot(en.playerOriginal));
    expect(zh.playerOriginalQuality, isNot(zh.playerOriginal));
    expect(zh.playerOriginalQuality, '原画');
    expect(zh.playerOriginal, '原声');
    expect(en.playerOriginalQuality, 'Original quality');
  });

  test('the quality surfaces do not use playerOriginal', () {
    final src = File('lib/presentation/drama/episode_player_screen.dart')
        .readAsStringSync();
    // The chip line and the sheet row are the two quality surfaces. Each must
    // carry playerOriginalQuality; playerOriginal may appear only on the dub
    // and caption rows.
    expect(RegExp(r'_qualityLabel == .Original. \? l10n\.playerOriginalQuality')
        .hasMatch(src), isTrue,
        reason: 'the top-bar quality chip must use the quality word');
    expect(RegExp(r'label: [^\n]*\.playerOriginalQuality').hasMatch(src), isTrue,
        reason: 'the quality sheet row must use the quality word');
    final originalUses = RegExp(r'\.playerOriginal\b').allMatches(src).length;
    // ignore: avoid_print
    print('playerOriginal uses=$originalUses');
    expect(originalUses, greaterThanOrEqualTo(2),
        reason: 'the dub and caption sheets still use the audio word');
  });
}
