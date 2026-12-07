// The ink survey's own exam, as a test file of its own.
//
// Four failures in one night, all of them the instrument: a 0.5 dp tolerance
// that flagged letterSpacing noise, a comparison against the paragraph's own box
// instead of the clip the user looks through, a bound in local coordinates
// compared against ink in global ones (1543 findings, all wrong), and a compile
// error that stopped it running at all.
//
// The cases live in test/support/ink_survey.dart, so the survey itself can run
// the same exam first and refuse to report a list if it fails. This file is the
// same exam, runnable on its own.
import 'package:flutter_test/flutter_test.dart';

import 'support/ink_survey.dart';

void main() {
  testWidgets('the instrument is wrong on purpose and right about being wrong',
      (t) async {
    await surveySelfTest(t);
  });
}
