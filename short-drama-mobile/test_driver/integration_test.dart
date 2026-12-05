// Host-side writer for device screenshots taken by integration_test.
//
// The app runs FLAG_SECURE, so `adb exec-out screencap` returns a black frame
// for anything the app protects. takeScreenshot() with
// convertFlutterSurfaceToImage() captures the Flutter surface inside the
// process, which the window flag does not blank, and this driver writes the
// bytes to disk on the host so the workflow can upload them as artifacts.
import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

Future<void> main() async {
  await integrationDriver(
    onScreenshot: (String name, List<int> bytes,
        [Map<String, Object?>? args]) async {
      final file = File('screenshots/$name.png');
      file.parent.createSync(recursive: true);
      file.writeAsBytesSync(bytes);
      // A one-line index the artifact carries next to the images, so a reader
      // does not have to guess what each frame is.
      File('screenshots/index.txt').writeAsStringSync(
        '${file.path} ${bytes.length} bytes\n',
        mode: FileMode.append,
      );
      return true;
    },
  );
}
