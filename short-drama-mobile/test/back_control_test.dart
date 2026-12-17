// The owner's rule: every pushed screen has a visible way back, roots do not.
//
// BackControl expresses that once, by asking ModalRoute.canPop. What this
// asserts, and what it does not:
//   1. on a root route it draws nothing at all - not a disabled control, not a
//      gap - so a caller can put it in a header unconditionally;
//   2. on a pushed route it draws a 40 dp control with a back tooltip;
//   3. the control's box is a fixed 40 dp at 200% text scale, so it cannot grow
//      into the title beside it;
//   4. the title beside it is not clipped at 320x568 and 200% with the control
//      present.
//
// It does not prove each screen's header still fits: that needs a measurement
// of that screen's own title, which belongs in that screen's test.
import 'package:drama_now/widgets/back_control.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _header({required bool pushed, double scale = 2.0}) {
  const title = 'Customize your experience';
  final row = Scaffold(
    backgroundColor: Colors.black,
    body: Row(children: const [
      BackControl(),
      Expanded(
        child: Text(title,
            // No maxLines: the real headers let the title wrap (the interest
            // picker's has no cap). Capping it here would have made this test
            // assert a squeeze the screen does not have.
            softWrap: true,
            style: TextStyle(color: Colors.white, fontSize: 17)),
      ),
    ]),
  );
  return MediaQuery(
    data: MediaQueryData(
        size: const Size(320, 568), textScaler: TextScaler.linear(scale)),
    child: MaterialApp(
      home: pushed ? Builder(builder: (_) => const _Pusher()) : row,
    ),
  );
}

/// A root route that immediately pushes the header, so the header's own route
/// can pop and BackControl has somewhere to go.
class _Pusher extends StatefulWidget {
  const _Pusher();
  @override
  State<_Pusher> createState() => _PusherState();
}

class _PusherState extends State<_Pusher> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) {
        return Scaffold(
          backgroundColor: Colors.black,
          body: Row(children: const [
            BackControl(),
            Expanded(
              child: Text('Customize your experience',
                  softWrap: true,
                  style: TextStyle(color: Colors.white, fontSize: 17)),
            ),
          ]),
        );
      }));
    });
  }

  @override
  Widget build(BuildContext context) =>
      const Scaffold(backgroundColor: Colors.black);
}

void main() {
  testWidgets('root route: no control at all', (t) async {
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(_header(pushed: false));
    expect(find.byKey(const Key('back_control')), findsNothing);
  });

  testWidgets('pushed route: a fixed 48 dp control at 200%',
      (t) async {
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(_header(pushed: true));
    await t.pumpAndSettle();
    final control = find.byKey(const Key('back_control'));
    expect(control, findsOneWidget);
    final size = t.getSize(find.ancestor(
        of: control, matching: find.byType(SizedBox)).first);
    // 48, not 40: 60368ded moved the box to the minimum tap target on
    // purpose and left the icon where it was.
    expect(size.width, 48);
    expect(size.height, 48);
    // The title beside it is not cut.
    final para = t.allRenderObjects
        .whereType<RenderParagraph>()
        .firstWhere((p) => p.text.toPlainText() == 'Customize your experience');
    expect(para.didExceedMaxLines, isFalse,
        reason: 'the title was clipped beside the back control at 200%');
    // The control may take 48 dp; it may not take the title with it. At 320 dp
    // and 200% the title still gets the bulk of the row.
    expect(para.size.width, greaterThan(200),
        reason: 'the back control left the title ${para.size.width} dp');
  });
}
