// ignore_for_file: avoid_print  // these render tests print progress to the CI log on purpose
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/presentation/app_settings/widgets/sign_in_options_bottom_sheet.dart';
import 'package:drama_now/theme/app_theme.dart';

import 'support/render_fonts.dart';

Future<void> _shot(WidgetTester t, GlobalKey k, String path) async {
  final b = k.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final img = await b.toImage(pixelRatio: 2);
  final d = await img.toByteData(format: ui.ImageByteFormat.png);
  File(path).writeAsBytesSync(d!.buffer.asUint8List());
}

Widget _harness(Size size, double scale, GlobalKey key) => RepaintBoundary(
      key: key,
      child: MaterialApp(
      theme: AppTheme.darkTheme,
      home: MediaQuery(
        data: MediaQueryData(
            size: size, devicePixelRatio: 1.0, textScaler: TextScaler.linear(scale)),
        child: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: SignInOptionsBottomSheet(
              onGoogle: () {},
              onApple: () {},
              onEmail: () {},
              googleLoadingListenable: ValueNotifier<bool>(false),
              appleLoadingListenable: ValueNotifier<bool>(false),
            ),
          ),
        ),
      ),
    ));

void main() {
  setUpAll(() async => loadRenderFonts());
  for (final c in [
    [const Size(320, 568), 2.0, '320x568_2.0'],
    [const Size(320, 640), 1.0, '320x640_1.0'],
  ]) {
    final size = c[0] as Size;
    final scale = c[1] as double;
    final tag = c[2] as String;
    testWidgets('signin options $tag', (tester) async {
      // The sheet sizes itself with the sizer package's .w / .h extensions,
      // which read a global that the app sets at startup. Without this the
      // harness dies on a late field before it measures anything.
      SizerUtil.setScreenSize(
        BoxConstraints.tightFor(width: size.width, height: size.height),
        size.width > size.height ? Orientation.landscape : Orientation.portrait,
      );
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final key = GlobalKey();
      await tester.pumpWidget(_harness(size, scale, key));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      var widest = 0.0;
      var over = '';
      void walk(Element e) {
        final ro = e.renderObject;
        if (ro is RenderBox && ro.hasSize) {
          final o = ro.localToGlobal(Offset.zero);
          if (o.dx + ro.size.width > size.width + 0.5) {
            over = '${e.widget.runtimeType} '
                '${ro.size.width.toStringAsFixed(1)} at ${o.dx.toStringAsFixed(1)}';
          }
          if (ro.size.width > widest && e.widget is Text) widest = ro.size.width;
        }
        e.visitChildren(walk);
      }
      walk(tester.element(find.byType(SignInOptionsBottomSheet)));
      for (final e in find.byType(Text).evaluate()) {
        final t = e.widget as Text;
        final r = tester.getRect(find.byWidget(t));
        print('SIGNIN $tag text "${t.data}" '
            '${r.width.toStringAsFixed(1)}x${r.height.toStringAsFixed(1)} '
            'x${r.left.toStringAsFixed(1)}..${r.right.toStringAsFixed(1)}');
      }
      print('SIGNIN $tag exception=${tester.takeException()} overflow=$over');
      // runAsync, or this hangs forever. toImage encodes on the engine's own
      // thread and completes outside the fake clock a widget test runs on; an
      // awaited encode inside the test zone never resumes. It cost two 10
      // minute job timeouts on 813c1c7 - one test per shard - before anyone
      // read the log closely enough to see the test had printed its
      // measurements and then stopped, which is the signature of a hang after
      // the assertions rather than a failure in them.
      await tester.runAsync(() => _shot(tester, key, '/tmp/signin_$tag.png'));
    });
  }
}
