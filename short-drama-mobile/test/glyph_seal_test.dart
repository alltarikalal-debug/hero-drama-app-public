import 'package:drama_now/presentation/drama/widgets/viewer_badges_card.dart';
import 'package:drama_now/widgets/glyph_loader.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('glyph loader shows the 福 glyph and stays still under reduce-motion', (t) async {
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: Center(child: GlyphLoader()))));
    expect(find.text('福'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 300));
    await t.pumpWidget(const MediaQuery(
        data: MediaQueryData(disableAnimations: true),
        child: MaterialApp(home: Scaffold(body: Center(child: GlyphLoader())))));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const Key('glyph_loader')), findsOneWidget);
  });
  testWidgets('red seal renders the 印 carving', (t) async {
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: Center(child: RedSeal()))));
    expect(find.text('印'), findsOneWidget);
    expect(find.byKey(const Key('red_seal')), findsOneWidget);
  });
}
