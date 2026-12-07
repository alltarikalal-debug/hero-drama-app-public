// The bubble cadence comes from the dashboard, not only from the build.
//
// The server carries `bubbles.checkSeconds` (default 15, bounded 5 to 600) and
// the app read only the compile-time AppKnobs.bubbleCheckSeconds, so a value
// set in the dashboard never reached the phone. The knob is the fallback now.
//
// Fails on the pre-fix tree: there was no getter at all, so a test could not
// ask the question - and the cadence was 15 whatever the config said.
import 'package:drama_now/core/app_knobs.dart';
import 'package:drama_now/services/app_config_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the dashboard value wins over the knob', () {
    AppConfigService.instance.applyBubblesForTest({'checkSeconds': 30});
    expect(AppConfigService.instance.bubbleCheckSeconds, 30);
  });

  test('the knob is the fallback when the config has no value', () {
    AppConfigService.instance.applyBubblesForTest({});
    expect(AppConfigService.instance.bubbleCheckSeconds,
        AppKnobs.bubbleCheckSeconds);
  });

  test('the dashboard bounds are enforced on this side too', () {
    AppConfigService.instance.applyBubblesForTest({'checkSeconds': 2});
    expect(AppConfigService.instance.bubbleCheckSeconds, 5,
        reason: 'a 2-second roll is a roll per frame');
    AppConfigService.instance.applyBubblesForTest({'checkSeconds': 900});
    expect(AppConfigService.instance.bubbleCheckSeconds, 600,
        reason: 'ten minutes is the dashboard ceiling');
  });
}
