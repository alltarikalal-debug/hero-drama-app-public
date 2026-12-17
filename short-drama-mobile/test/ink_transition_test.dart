import 'package:drama_now/widgets/ink_transition.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('pushing a page uses the ink reveal and completes', (t) async {
    await t.pumpWidget(MaterialApp(
      theme: ThemeData(pageTransitionsTheme: kInkPageTransitions, platform: TargetPlatform.android),
      home: Builder(
          builder: (c) => Scaffold(
                body: TextButton(
                    onPressed: () => Navigator.of(c).push(MaterialPageRoute(
                        builder: (_) => const Scaffold(body: Text('second')))),
                    child: const Text('go')),
              )),
    ));
    await t.tap(find.text('go'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byType(ClipPath), findsWidgets);
    await t.pumpAndSettle();
    expect(find.text('second'), findsOneWidget);
  });
}
