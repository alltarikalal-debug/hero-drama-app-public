import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drama_now/presentation/drama/widgets/player/chapter_progress_bar.dart';

void main() {
  testWidgets('sword thumb paints without error', (t) async {
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: Center(child: SizedBox(width: 28, height: 12, child: CustomPaint(painter: SwordThumbPainter()))))));
    expect(find.byType(CustomPaint), findsWidgets);
  });
}
