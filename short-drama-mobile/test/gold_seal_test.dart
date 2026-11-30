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
    expect(SealBook.titleFor(5), '初出茅庐');
    expect(SealBook.titleFor(10), '小有名气');
    expect(SealBook.titleFor(500), '一代剧神');
  });

  testWidgets('stamp shows then finishes', (t) async {
    var done = 0;
    await t.pumpWidget(MaterialApp(
        home: Scaffold(body: GoldSealStamp(title: '初出茅庐', onDone: () => done++))));
    await t.pump(const Duration(milliseconds: 50));
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('全剧终'), findsOneWidget);
    expect(find.textContaining('初出茅庐'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
    expect(done, 1);
  });
}
