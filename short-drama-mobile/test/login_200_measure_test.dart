import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/presentation/auth/login_screen.dart';

import 'support/render_fonts.dart';

class _FakeAuth implements AuthActions {
  @override
  Future<void> signInEmail(String email, String password) async {}
  @override
  Future<void> registerEmail({
    required String name,
    required String email,
    required String password,
  }) async {}
  @override
  Future<bool> signInGoogle() async => true;
  @override
  Future<bool> signInApple() async => true;
  @override
  Future<bool> signInGuest() async => true;
  @override
  Future<bool> sendPasswordReset(String email) async => true;
}

Widget _harness(Size size, double scale) => MaterialApp(
      theme: ThemeData.dark(useMaterial3: true),
      home: MediaQuery(
        data: MediaQueryData(
          size: size,
          devicePixelRatio: 1.0,
          textScaler: TextScaler.linear(scale),
        ),
        child: LoginScreen(actions: _FakeAuth()),
      ),
    );

String _box(RenderObject? ro) {
  if (ro is! RenderBox) return 'not-a-box';
  final o = ro.localToGlobal(Offset.zero);
  return '${ro.size.width.toStringAsFixed(1)}x${ro.size.height.toStringAsFixed(1)} '
      'at ${o.dx.toStringAsFixed(1)}..${(o.dx + ro.size.width).toStringAsFixed(1)}';
}

void main() {
  setUpAll(() async => loadRenderFonts());

  for (final c in [
    [const Size(320, 640), 1.0],
    [const Size(320, 568), 2.0],
    [const Size(412, 892), 2.0],
  ]) {
    final size = c[0] as Size;
    final scale = c[1] as double;
    final tag = '${size.width.toInt()}x${size.height.toInt()}@$scale';
    testWidgets('measure $tag', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(_harness(size, scale));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      // Ancestor chain of the Google button, nearest first.
      final chain = <Element>[];
      tester
          .element(find.byKey(const Key('auth_google_button')))
          .visitAncestorElements((e) {
        chain.add(e);
        return chain.length < 26;
      });
      for (var i = 0; i < chain.length; i++) {
        print('LOGIN $tag up[$i] ${chain[i].widget.runtimeType} '
            '${_box(chain[i].renderObject)}');
      }

      // Anything painted wider than the viewport.
      void visit(Element e) {
        final ro = e.renderObject;
        if (ro is RenderBox && ro.hasSize) {
          final o = ro.localToGlobal(Offset.zero);
          if (o.dx + ro.size.width > size.width + 0.5 || o.dx < -0.5) {
            print('LOGIN $tag OUT ${e.widget.runtimeType} ${_box(ro)}');
          }
        }
        e.visitChildren(visit);
      }

      final root = tester.element(find.byType(LoginScreen));
      root.visitChildren(visit);
      print('LOGIN $tag exception=${tester.takeException()}');
    });
  }
}
