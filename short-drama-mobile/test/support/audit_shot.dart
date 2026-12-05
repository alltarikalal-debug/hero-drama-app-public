import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// Write the frame for a human to look at, without gating the test on it.
///
/// These audit harnesses compared against PNGs in test/goldens_audit/, and that
/// directory is not in the repository: 44 files on the machine that made them,
/// zero in git, so on CI every comparison failed on a missing file whatever the
/// screen did. A gate that can only pass on one machine is not a gate, and it
/// teaches people to ignore the suite. The structural assertions in each
/// harness - no exception, the boxes, the hit targets - stay the gate; the
/// image is output.
/// Frames are opt-in: set AUDIT_FRAMES=1 to have them written. Capturing a
/// full-size image is slow enough here that doing it on every audit test made
/// the suite time out, which is the opposite of what a harness is for.
Future<void> writeAuditFrame(WidgetTester tester, String path) async {
  if (Platform.environment['AUDIT_FRAMES'] != '1') return;
  final view = tester.binding.renderViews.first;
  final layer = view.debugLayer! as OffsetLayer;
  final image = await layer.toImage(view.paintBounds, pixelRatio: 1);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  final file = File(path);
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync(bytes!.buffer.asUint8List());
  // ignore: avoid_print
  print('AUDIT frame $path');
}
