// The player's toast never covers the player's own scrubber.
//
// Run 47954196085: the "Almost over, do not rush off." line fired at the right
// moment on the right episode and covered the whole progress line - the toast
// box ran y 564..614 on a 640 tall screen and the scrubber sits at y 600..618,
// so only the elapsed and remaining labels survived outside the toast's rounded
// ends. The toast is now placed above the scrubber's own measured top edge while
// the controls are up, and the app's one placement is untouched everywhere else.
//
// What is tested here, and what is not:
//  * playerToastBottomOffset: the rule, at 1.0 and at 2.0, including the case
//    where the scrubber sits low enough that the old margin would have covered
//    it. This is the geometry that used to be wrong.
//  * the toast honours that offset: the real toast widget, placed over a box at
//    the scrubber's measured position, does not intersect it at 1.0 or 2.0.
//  * the app's one placement is unchanged when no offset is passed.
// The player's own wiring - scrubber key, helper, toast call - is not exercised
// here: the player's video controller does not initialise in this harness, so
// the scrubber widget is never built in a widget test. The device frame is what
// proves the wiring, and it is the frame that found the defect.
import 'package:drama_now/presentation/drama/episode_player_screen.dart';
import 'package:drama_now/widgets/top_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The scrubber's box as the device frame measured it: 320x640, the row at
/// y 600..618. It is the same box at 1.0 and at 2.0 - the row is anchored from
/// the bottom, so a larger text scale makes the toast taller, not the row
/// higher.
const Rect _deviceScrubber = Rect.fromLTRB(13, 600, 307, 618);
const Size _device = Size(320, 640);

void main() {
  test('the offset clears the scrubber top at 1.0 and at 2.0', () {
    for (final scale in [1.0, 2.0]) {
      final offset = playerToastBottomOffset(
          seekRowTop: _deviceScrubber.top, screenHeight: _device.height);
      // The toast's bottom edge sits this far above the bottom of the screen,
      // and the scrubber's top edge is 40 up: anything at or above 40 clears.
      // ignore: avoid_print
      print('TOASTOFFSET ${scale}x offset=${offset.toStringAsFixed(1)} '
          'scrubber top from bottom='
          '${(_device.height - _deviceScrubber.top).toStringAsFixed(1)}');
      expect(offset, greaterThan(_device.height - _deviceScrubber.top),
          reason: 'the toast would land on the scrubber at ${scale}x');
      // The old placement was 24 + inset, which is under the scrubber's top
      // edge on this screen - that is the defect this pins.
      expect(24.0, lessThan(_device.height - _deviceScrubber.top),
          reason: 'the old margin already cleared the scrubber, so this screen '
              'cannot show the defect');
    }
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('the toast does not intersect the scrubber at ${scale}x',
        (t) async {
      t.view.physicalSize = _device;
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData().copyWith(
              size: _device, textScaler: TextScaler.linear(scale)),
          child: Scaffold(
            body: Stack(children: [
              // Stands in for the scrubber row, at the box the frame measured.
              Positioned.fromRect(
                rect: _deviceScrubber,
                child: const ColoredBox(
                    color: Colors.white24, child: SizedBox.expand()),
              ),
            ]),
          ),
        ),
      ));
      final offset = playerToastBottomOffset(
          seekRowTop: _deviceScrubber.top, screenHeight: _device.height);
      showAppToastInfo(t.element(find.byType(Scaffold)), 'Almost over, do not rush off.',
          bottomOffset: offset);
      await t.pump(const Duration(milliseconds: 400));
      final toast = t.getRect(find.byKey(const Key('app_toast')));
      // ignore: avoid_print
      print('TOASTCLEAR ${scale}x scrubber=${_deviceScrubber.top.toStringAsFixed(1)}'
          '..${_deviceScrubber.bottom.toStringAsFixed(1)} '
          'toast=${toast.top.toStringAsFixed(1)}..${toast.bottom.toStringAsFixed(1)}');
      expect(toast.overlaps(_deviceScrubber), isFalse,
          reason: 'the toast $toast covers the scrubber $_deviceScrubber at '
              '${scale}x');
      expect(toast.top, greaterThanOrEqualTo(0.0),
          reason: 'the toast is off the top of the screen at ${scale}x');
    });
  }

  testWidgets('the same toast keeps its one placement elsewhere', (t) async {
    t.view.physicalSize = _device;
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: const Scaffold(body: SizedBox.expand())));
    showAppToastInfo(t.element(find.byType(Scaffold)), 'hello');
    await t.pump(const Duration(milliseconds: 400));
    final toast = t.getRect(find.byKey(const Key('app_toast')));
    // 24 above the bottom inset, the app's placement on every screen that does
    // not own the space down there. A player-only fix must not move this.
    expect(toast.bottom, closeTo(_device.height - 24, 1.0),
        reason: 'the generic toast moved: ${toast.bottom} on ${_device.height}');
  });
}
