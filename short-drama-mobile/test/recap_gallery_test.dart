import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:drama_now/presentation/character/recap_gallery_screen.dart';

void main() {
  testWidgets('recap with no seals says so; gallery tab empty state', (t) async {
    SharedPreferences.setMockInitialValues({});
    await t.runAsync(() async {
      await t.pumpWidget(const MaterialApp(home: RecapGalleryScreen()));
      await Future.delayed(const Duration(seconds: 2));
    });
    for (var i = 0; i < 5; i++) { await t.pump(const Duration(milliseconds: 200)); }
    expect(find.byKey(const Key('recap_line')), findsOneWidget);
    await t.tap(find.text('Scene gallery'));
    for (var i = 0; i < 10; i++) { await t.pump(const Duration(milliseconds: 100)); }
    expect(find.byKey(const Key('gallery_empty')), findsOneWidget);
  });
}
