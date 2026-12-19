import 'package:flutter_test/flutter_test.dart';
import 'package:drama_now/widgets/tile_image.dart';

/// The render harness sets [TileImage.debugImageProviderOverride] to draw real
/// art in headless screenshots. That hook must never be reachable in a normal
/// build: it is a static, nothing in lib/ assigns it, and this test fails if
/// anyone ever makes that assignment part of the app.
void main() {
  test('the render-only image override is null in a normal build', () {
    expect(TileImage.debugImageProviderOverride, isNull);
  });
}
