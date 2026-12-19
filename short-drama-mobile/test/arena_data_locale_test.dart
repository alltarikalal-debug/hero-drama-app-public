// The arena's data layer carries both languages, and a pure function cannot ask
// a widget tree which one to speak.
//
// That is the trade the arena data makes on purpose: the cast's names, the tea
// houses, the emotes and the two sentence-returning functions hold both halves,
// and the screens read the one the tree is in. The failure this invites is the
// quiet one: seasonTier() returning 'Jade' inside a Chinese tree, which no call
// site would notice and no screenshot review reliably catches. So both sentences
// are asserted in both languages here, directly.

import 'package:drama_now/core/zt.dart';
import 'package:drama_now/services/arena/arena_social.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => ZT.code = 'en');

  test('seasonTier speaks the language it is asked for', () {
    ZT.code = 'en';
    expect(seasonTier(1600), 'Jade');
    expect(seasonTier(900), 'Gold');
    expect(seasonTier(400), 'Silver');
    expect(seasonTier(10), 'Bronze');
    // The tree's locale, not the process default: a zh screen with ZT.code
    // left at 'en' still gets the Chinese tier.
    ZT.code = 'en';
    expect(seasonTier(1600, localeName: 'zh'), '玉');
    expect(seasonTier(1600, localeName: 'en'), 'Jade');
    ZT.code = 'zh';
    expect(seasonTier(1600), '玉');
    expect(seasonTier(900), '金');
    expect(seasonTier(400), '银');
    expect(seasonTier(10), '铜');
  });

  test('houseMilestone speaks the language it is asked for', () {
    ZT.code = 'en';
    expect(houseMilestone(TeaHouse.goal), 'Goal reached');
    expect(houseMilestone(260), 'Over halfway');
    expect(houseMilestone(10), 'In progress');
    ZT.code = 'en';
    expect(houseMilestone(TeaHouse.goal, localeName: 'zh'), '目标达成');
    expect(houseMilestone(TeaHouse.goal, localeName: 'en'), 'Goal reached');
    ZT.code = 'zh';
    expect(houseMilestone(TeaHouse.goal), '目标达成');
    expect(houseMilestone(260), '已过半');
    expect(houseMilestone(10), '进行中');
  });

  test('the cast and the tea houses take the language they are handed', () {
    // The global stays at English, so a list that reads it instead of the
    // parameter answers English to both halves and fails here.
    ZT.code = 'en';
    final en = friendNames();
    final enHouse = teaHouses().first.name;
    expect(friendNames(localeName: 'zh').first, isNot(en.first));
    expect(teaHouses(localeName: 'zh').first.name, isNot(enHouse));
    expect(friendNames(localeName: 'en').first, en.first);
    expect(emotes().length, 4);
    expect(gifts().length, 2);
    expect(emotes(localeName: 'zh').length, 4);
  });
}
