// Device-level acceptance test: the app has to start on a real Android runtime,
// which no widget test proves. Run with: flutter test integration_test -d <device>
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:drama_now/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the app boots to a live widget tree without throwing', (tester) async {
    app.main();
    // Startup does network-touching work behind timeouts (Firebase 5s, app
    // config 4s), so give it time rather than asserting on the splash frame.
    Object? thrown;
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(seconds: 1));
      thrown = tester.takeException();
      if (thrown != null) break;
    }
    expect(thrown, isNull, reason: 'startup threw: $thrown');
    expect(find.byType(WidgetsApp), findsWidgets,
        reason: 'no app widget tree mounted after startup');
  });
}
