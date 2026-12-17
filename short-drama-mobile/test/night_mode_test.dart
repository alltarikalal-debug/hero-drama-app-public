import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:drama_now/services/night_mode_service.dart';

void main() {
  test('night mode scales captions only when on', () async {
    SharedPreferences.setMockInitialValues({});
    final n = NightModeService.instance;
    expect(n.scaled(20), 20);
    await n.setEnabled(true);
    expect(n.scaled(20), closeTo(27, 0.01));
    await n.setEnabled(false);
  });
}
