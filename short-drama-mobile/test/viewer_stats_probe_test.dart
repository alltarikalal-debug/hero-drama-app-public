import 'package:drama_now/presentation/drama/widgets/viewer_badges_card.dart';
import 'package:drama_now/services/api/mock_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

/// The level-card stats line must not hide numbers. A Spacer in the row split
/// the leftover with the Flexible, so "0 episodes · 0 series · 0 min"
/// ellipsized while half the card sat empty (tester still, run 47219441771);
/// and even with the full row it does not fit one line at 360dp, so it wraps
/// onto two lines instead of clipping. This probe fails on both old layouts
/// and passes on the wrap fix.
void main() {
  testWidgets('level stats line is not squeezed by the level title', (t) async {
    SharedPreferences.setMockInitialValues({});
    await MockApi.instance.ensureLoaded();
    t.view.physicalSize = const Size(360, 740);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(Sizer(builder: (context, orientation, deviceType) {
      return MaterialApp(
        theme: ThemeData.dark(),
        home: const Scaffold(
          body: SingleChildScrollView(child: ViewerBadgesCard()),
        ),
      );
    }));
    await t.pumpAndSettle();

    final stats = find.text('0 episodes · 0 series · 0 min');
    expect(stats, findsOneWidget);
    final widget = t.widget<Text>(stats);
    expect(widget.overflow, isNot(TextOverflow.ellipsis),
        reason: 'stats must wrap, never ellipsize');
    final rp = t.renderObject<RenderParagraph>(stats);
    final lineHeight = rp.preferredLineHeight;
    // Full text laid out without overflow: at 360dp it needs two lines.
    expect(rp.size.height, greaterThanOrEqualTo(lineHeight * 2 - 0.5),
        reason: 'stats should wrap to two lines at 360dp, not clip');
  });
}
