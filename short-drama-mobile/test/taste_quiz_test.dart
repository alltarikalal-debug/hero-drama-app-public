import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:drama_now/presentation/drama/taste_quiz.dart';
import 'package:drama_now/services/character/character_service.dart';

void main() {
  testWidgets('quiz: 5 answers, result, choose applies the world', (t) async {
    SharedPreferences.setMockInitialValues({});
    final svc = CharacterService();
    await t.runAsync(() => svc.ready);
    await t.pumpWidget(ChangeNotifierProvider.value(value: svc, child: const MaterialApp(home: TasteQuizScreen())));
    for (var i = 0; i < 5; i++) {
      expect(find.byKey(const Key('quiz_question')), findsOneWidget);
      await t.tap(find.byKey(Key('quiz_fengyu_$i')));
      await t.pump();
    }
    expect(find.byKey(const Key('quiz_result')), findsOneWidget);
    await t.tap(find.byKey(const Key('quiz_choose')));
    await t.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
    await t.pump(const Duration(milliseconds: 500));
    expect(svc.choice, 'viper');
    await t.pump(const Duration(seconds: 3));
  });
}
