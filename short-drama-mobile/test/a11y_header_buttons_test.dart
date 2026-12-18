// Accessibility for the header's icon buttons: the bell and the gear are on
// every tab, were tappable with no name, and the unread badge was a separate
// node announcing a bare number beside them.
import 'package:drama_now/widgets/header_glass_chip.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

Widget host(Widget child) {
  return MaterialApp(
    home: Sizer(builder: (context, _, __) => Scaffold(body: Center(child: child))),
  );
}

void main() {
  testWidgets('a header button announces its name and its count',
      (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(host(SizedBox(
      width: 48,
      height: 48,
      child: HeaderGlassIconButton(
        isDark: false,
        icon: Icons.notifications_outlined,
        semanticLabel: 'Notifications',
        semanticValue: '3',
        onTap: () {},
      ),
    )));
    await tester.pump(const Duration(milliseconds: 20));

    final node = tester.getSemantics(find.byType(HeaderGlassIconButton));
    expect(node.label, 'Notifications');
    expect(node.value, '3',
        reason: 'the unread count belongs to the bell, not to a bare number '
            'in a separate node');
    expect(node.hasFlag(SemanticsFlag.isButton), isTrue);
    handle.dispose();
  });

  testWidgets('a header button without a label still exposes its tap target',
      (tester) async {
    // The other header buttons (the coin chip, the PRO pill) keep working; the
    // wrapper must not swallow their hit area.
    final handle = tester.ensureSemantics();
    var taps = 0;
    await tester.pumpWidget(host(SizedBox(
      width: 48,
      height: 48,
      child: HeaderGlassIconButton(
        isDark: false,
        icon: Icons.settings_rounded,
        onTap: () => taps++,
      ),
    )));
    await tester.pump(const Duration(milliseconds: 20));
    await tester.tap(find.byType(HeaderGlassIconButton));
    expect(taps, 1);
    handle.dispose();
  });
}
