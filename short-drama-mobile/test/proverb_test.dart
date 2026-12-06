import 'package:flutter_test/flutter_test.dart';
import 'package:drama_now/presentation/splash_screen/splash_screen.dart';

void main() {
  test('proverb is stable per day', () {
    final d = DateTime(2026, 11, 30);
    expect(loadingProverb(d), loadingProverb(d));
    expect(kLoadingProverbs.every((p) => p.$1.trim().isNotEmpty && p.$2.trim().isNotEmpty), true);
  });
}
