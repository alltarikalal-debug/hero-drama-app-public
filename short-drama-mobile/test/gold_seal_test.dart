import 'package:drama_now/core/zt.dart';
import 'package:drama_now/widgets/gold_seal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('one seal per series, title every 5', () async {
    SharedPreferences.setMockInitialValues({});
    expect(await SealBook.award('a'), isTrue);
    expect(await SealBook.award('a'), isFalse);
    expect((await SealBook.all()).length, 1);
    expect(SealBook.titleFor(4), isNull);
    expect(SealBook.titleFor(5), 'Rookie');
    expect(SealBook.titleFor(10), 'Rising star');
    expect(SealBook.titleFor(500), 'Drama legend');
  });

  // The titles used to be resolved from the process-wide ZT.code, so a title
  // asked for while the global said 'en' came back English on a Chinese phone.
  // This cell leaves the global at English on purpose: a title still reading
  // the global answers 'Rookie' to every line below and fails here.
  test('the seal titles follow the locale they are handed, not the global', () {
    ZT.code = 'en';
    expect(SealBook.titleFor(5), 'Rookie',
        reason: 'the fallback is the global, and the global is English here');
    expect(SealBook.titleFor(5, localeName: 'zh'), '初出茅庐');
    expect(SealBook.titleFor(10, localeName: 'zh'), '小有名气');
    expect(SealBook.titleFor(15, localeName: 'zh'), '剧坛行者');
    expect(SealBook.titleFor(20, localeName: 'zh'), '追剧达人');
    expect(SealBook.titleFor(25, localeName: 'zh'), '一代剧神');
    expect(SealBook.titleFor(5, localeName: 'en'), 'Rookie');
    expect(SealBook.titleFor(4, localeName: 'zh'), isNull,
        reason: 'no title before five seals, in either language');
  });

  testWidgets('stamp shows then finishes', (t) async {
    var done = 0;
    await t.pumpWidget(MaterialApp(
        home: Scaffold(body: GoldSealStamp(title: 'Rookie', onDone: () => done++))));
    await t.pump(const Duration(milliseconds: 50));
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('The End'), findsOneWidget);
    expect(find.textContaining('Rookie'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
    expect(done, 1);
  });
}
