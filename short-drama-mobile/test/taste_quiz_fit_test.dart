// Defect 127: the taste quiz question was a bare Column inside the body, so at
// 320 the fifth answer was cut off by 12px and the quiz could not be finished
// after the first question.
//
// The question now scrolls. This asserts no overflow and that the last answer
// can be reached and tapped at 320 in both languages.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/core/zt.dart';
import 'package:drama_now/presentation/drama/taste_quiz.dart';

void main() {
  for (final lang in const ['en', 'zh']) {
    testWidgets('every answer is reachable at 320 $lang', (t) async {
      ZT.code = lang;
      t.view.physicalSize = const Size(320, 568);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.reset);
      await t.pumpWidget(const MaterialApp(home: TasteQuizScreen()));
      await t.pump(const Duration(milliseconds: 100));

      final question = find.byKey(const Key('quiz_question'));
      expect(question, findsOneWidget);

      // Five answers for question one; the last one is the one that was cut.
      final answers = find.byWidgetPredicate((w) =>
          w is OutlinedButton &&
          (w.key?.toString().contains('quiz_') ?? false));
      expect(answers.evaluate().length, greaterThanOrEqualTo(5),
          reason: 'the question must offer all five answers at 320');

      // Scroll to the last one and tap it: that is what a viewer could not do.
      final last = answers.last;
      await t.scrollUntilVisible(last, 80,
          scrollable: find.byType(Scrollable).first);
      await t.pump(const Duration(milliseconds: 100));
      await t.tap(last);
      await t.pump(const Duration(milliseconds: 100));
      expect(t.takeException(), isNull);
      // The quiz moved on: question two is showing.
      expect(find.textContaining('2 /'), findsOneWidget);
    });
  }
}
