// Device-level acceptance test: the app has to start on a real Android runtime,
// which no widget test proves. Run with: flutter test integration_test -d <device>
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:drama_now/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // app.main() installs production globals - the custom error widget and the
  // Crashlytics error handler. Production is entitled to them; a live test is
  // not, and the framework fails the next test in the process when one is left
  // changed ("The value of ErrorWidget.builder was changed by the test"). Save
  // and restore, rather than removing what production set.
  // Restoring in tearDown is too late: the framework checks ErrorWidget.builder
  // at the end of the test body, inside the binding, before tearDown callbacks
  // run. So the restore has to happen before the body returns, and it has to
  // happen on the failure path too - otherwise one red test poisons the next.
  Future<void> withProductionGlobalsRestored(Future<void> Function() body) async {
    final savedErrorWidgetBuilder = ErrorWidget.builder;
    final savedOnError = FlutterError.onError;
    try {
      await body();
    } finally {
      ErrorWidget.builder = savedErrorWidgetBuilder;
      FlutterError.onError = savedOnError;
    }
  }

  testWidgets('the app boots to a live widget tree without throwing', (tester) async {
    await withProductionGlobalsRestored(() async {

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
  });
}
