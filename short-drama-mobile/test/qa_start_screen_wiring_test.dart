// ignore_for_file: avoid_print
// The two halves of "a QA run that names a screen actually opens it".
//
// `QA_START_SCREEN=games` was a dead switch: QaStartScreen existed and nothing
// mounted it, so every run that named a screen landed on Discover and the
// harness tapped coordinates on a screen it never reached (runs 47945518468
// and 47945529791, 2026-12-08). Two things have to hold for the define to mean
// anything, and both are pure functions so they can be checked here:
//
//  1. the entry decision turns a named screen into the QA screen route, and
//  2. the screen name maps to the shell tab the harness expects.
//
// What these cannot prove is that main.dart passes the defines into the entry
// decision: a dart-define cannot be set on the test runner. That last link is
// proven on an emulator run, and the run is dispatched with the fix.
import 'package:drama_now/qa/qa_boot.dart';
import 'package:drama_now/qa/qa_start_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a QA boot that names a screen opens the QA screen route', () {
    expect(qaEntryFor(), '',
        reason: 'no define means the normal splash entry');
    expect(qaEntryFor(startScreen: 'games'), kQaScreenRoute,
        reason: 'a named screen has to reach the widget that mounts it');
    expect(qaEntryFor(startRoute: '/login'), '/login');
    expect(qaEntryFor(startScreen: 'games', startRoute: '/login'), '/login',
        reason: 'a named route is the more specific request');
  });

  test('every screen the harness can name reaches the tab it means', () {
    expect(qaStartScreenIndex('discover'), 0);
    expect(qaStartScreenIndex('shorts'), 1);
    expect(qaStartScreenIndex('rewards'), 2);
    expect(qaStartScreenIndex('my_list'), 3);
    expect(qaStartScreenIndex('profile'), 4);
    expect(qaStartScreenIndex('games'), 5);
    expect(qaStartScreenIndex('arena'), isNull,
        reason: 'arena is a screen of its own, not a shell tab');
    expect(qaStartScreenIndex('player'), isNull,
        reason: 'the player is resolved from the catalogue, not a tab');
  });
}
