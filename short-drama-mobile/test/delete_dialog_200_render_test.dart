import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/presentation/account/delete_account_dialog.dart';

import 'support/render_fonts.dart';

Widget _harness(Size size, double scale) => MaterialApp(
      theme: ThemeData.dark(useMaterial3: true),
      home: MediaQuery(
        data: MediaQueryData(
            size: size, devicePixelRatio: 1.0, textScaler: TextScaler.linear(scale)),
        child: Builder(
          builder: (ctx) => Scaffold(
            body: Center(
              child: ElevatedButton(
                key: const Key('open_delete'),
                onPressed: () => DeleteAccountDialog.show(ctx,
                    onConfirm: (p) async {}, showPasswordField: true),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );

String _b(RenderObject? ro) {
  if (ro is! RenderBox) return 'n/a';
  final o = ro.localToGlobal(Offset.zero);
  return '${ro.size.width.toStringAsFixed(1)}x${ro.size.height.toStringAsFixed(1)}'
      ' at ${o.dx.toStringAsFixed(1)},${o.dy.toStringAsFixed(1)}';
}

/// Largest box in the subtree = the padded tap target.
String _target(WidgetTester t, Finder f) {
  var best = <double>[0, 0];
  void walk(Element e) {
    final ro = e.renderObject;
    if (ro is RenderBox && ro.hasSize && ro.size.width * ro.size.height > best[0] * best[1]) {
      best = [ro.size.width, ro.size.height];
    }
    e.visitChildren(walk);
  }
  f.evaluate().first.visitChildren(walk);
  final ro = f.evaluate().first.renderObject;
  final painted = ro is RenderBox ? _b(ro) : 'n/a';
  return 'painted=$painted target=${best[0].toStringAsFixed(1)}x${best[1].toStringAsFixed(1)}';
}

void main() {
  setUpAll(() async => loadRenderFonts());

  for (final c in [
    [const Size(320, 640), 1.0, '320x640@1.0'],
    [const Size(320, 568), 2.0, '320x568@2.0'],
  ]) {
    final size = c[0] as Size;
    final scale = c[1] as double;
    final tag = c[2] as String;
    testWidgets('delete dialog $tag', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(_harness(size, scale));
      await tester.pump();
      await tester.tap(find.byKey(const Key('open_delete')));
      await tester.pumpAndSettle();

      print('DIALOG $tag dialog=${_b(find.byType(AlertDialog).evaluate().first.renderObject)}');
      print('DIALOG $tag field=${_b(find.byKey(const ValueKey('delete_confirm_field')).evaluate().first.renderObject)}');
      final confirm = find.byKey(const ValueKey('delete_confirm_button'));
      print('DIALOG $tag confirm ${_target(tester, confirm)}');
      final cancel = find.widgetWithText(TextButton, 'Cancel');
      print('DIALOG $tag cancel ${_target(tester, cancel)}');
      // Is the confirm button inside the viewport?
      final r = tester.getRect(confirm);
      print('DIALOG $tag confirm_rect=${r.left.toStringAsFixed(1)},${r.top.toStringAsFixed(1)}..${r.right.toStringAsFixed(1)},${r.bottom.toStringAsFixed(1)} in_view=${r.bottom <= size.height && r.top >= 0}');
      print('DIALOG $tag exception=${tester.takeException()}');
      // Can the body be scrolled to reach every field?
      final sc = find.descendant(
          of: find.byType(SingleChildScrollView), matching: find.byType(Scrollable));
      if (sc.evaluate().isNotEmpty) {
        await tester.drag(sc.first, const Offset(0, -240));
        await tester.pumpAndSettle();
        final fr = tester.getRect(find.byKey(const ValueKey('delete_confirm_field')));
        final pr = tester.getRect(find.byKey(const ValueKey('delete_password_field')));
        print('DIALOG $tag after_scroll field=${fr.top.toStringAsFixed(1)}..${fr.bottom.toStringAsFixed(1)} '
            'password=${pr.top.toStringAsFixed(1)}..${pr.bottom.toStringAsFixed(1)} '
            'all_in_view=${fr.top >= 0 && pr.bottom <= size.height}');
      } else {
        print('DIALOG $tag after_scroll no scrollable found');
      }
      await tester.pump(const Duration(milliseconds: 200));
    });
  }
}
