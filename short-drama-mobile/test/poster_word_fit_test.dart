import 'package:drama_now/presentation/drama/widgets/series_poster_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// everyWordFits decides whether a poster title may use several lines. A title
// with a word wider than the card can only break that word, so it takes one
// line and an ellipsis instead. The survey's word-break gate measures the
// result on the real cards.
void main() {
  const style = TextStyle(fontSize: 16);
  const scaler = TextScaler.linear(2.0);

  test('a word wider than the box does not fit, whatever the other words do', () {
    expect(
        everyWordFits('Forsaken Heiress',
            style: style, maxWidth: 60, scaler: scaler),
        isFalse);
  });

  test('short words fit even when the sentence needs several lines', () {
    expect(
        everyWordFits('a b c d e f g h i j k l m n',
            style: style, maxWidth: 40, scaler: scaler),
        isTrue);
  });

  test('a Chinese title has no Latin words to break', () {
    expect(
        everyWordFits('重生之狼王的双胞胎',
            style: style, maxWidth: 20, scaler: scaler),
        isTrue);
  });
}
