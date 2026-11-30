import 'package:flutter_test/flutter_test.dart';
import 'package:drama_now/presentation/splash_screen/splash_screen.dart';

void main() {
  test('proverb is stable per day and Chinese', () {
    final d = DateTime(2026, 11, 30);
    expect(loadingProverb(d), loadingProverb(d));
    expect(kLoadingProverbs.every((p) => RegExp(r'^[\u4e00-\u9fff，]+$').hasMatch(p)), true);
  });
}
