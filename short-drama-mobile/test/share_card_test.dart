import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drama_now/services/stamps.dart';
import 'package:drama_now/widgets/share_card.dart';

void main() {
  test('seal title every 5 seals', () {
    expect(sealTitle(0), '新客');
    expect(sealTitle(5), '常客');
    expect(sealTitle(10), '剧迷');
    expect(sealTitle(99), '大侠');
  });
  testWidgets('share card shows title, site and no overflow', (t) async {
    await t.pumpWidget(const MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: ShareCard(title: '测试剧', line: 'HERO DRAMA')))));
    expect(find.text('测试剧'), findsOneWidget);
    expect(find.text('www.herodramaapp.com'), findsOneWidget);
  });
}
