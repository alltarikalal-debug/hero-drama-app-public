import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:drama_now/services/cinema_mode_service.dart';

void main() {
  test('cinema mode persists and defaults off', () async {
    SharedPreferences.setMockInitialValues({});
    final c = CinemaModeService.instance;
    await c.load();
    expect(c.enabled, false);
    await c.setEnabled(true);
    expect((await SharedPreferences.getInstance()).getBool('cinema_mode'), true);
    await c.setEnabled(false);
  });
}
