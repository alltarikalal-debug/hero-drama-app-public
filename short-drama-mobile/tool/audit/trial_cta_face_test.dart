// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:drama_now/presentation/trial/trial_screen.dart';
import 'package:drama_now/theme/app_theme.dart';
import '../../test/support/render_fonts.dart';

void main() {
  setUpAll(() async => loadRenderFonts());
  testWidgets('cta face', (t) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1.0;
    await t.pumpWidget(MaterialApp(
        theme: AppTheme.darkTheme, home: TrialScreen(now: DateTime(2026, 12, 5))));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    final f = find.text('Start the 7-day trial');
    if (f.evaluate().isEmpty) { print('TRIAL missing ex=${t.takeException()}'); return; }
    final rp = f.evaluate().first.renderObject! as RenderParagraph;
    print('TRIAL family=${rp.text.style?.fontFamily} size=${rp.text.style?.fontSize} box=${rp.size.width}x${rp.size.height}');
    print('TRIAL ex=${t.takeException()}');
  });
}
