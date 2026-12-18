import 'package:drama_now/presentation/drama/widgets/player/caption_overlay.dart';
import 'package:drama_now/services/night_mode_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The subtitle background is an option he asked for, so it has to be two real
/// states rather than a setting that draws the same thing twice: on is the dark
/// pill, off is bare text with a shadow. The shadow is part of the test because
/// white-on-white over a bright frame is the reason the pill existed.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<Container> pill(WidgetTester t, {required bool background}) async {
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: CaptionOverlay(
            text: 'A line of dialogue', fontSize: 16, background: background),
      ),
    ));
    return t.widget<Container>(find.ancestor(
        of: find.text('A line of dialogue'),
        matching: find.byType(Container)).first);
  }

  testWidgets('background on: the dark pill', (t) async {
    final box = await pill(t, background: true);
    final d = box.decoration as BoxDecoration?;
    expect(d?.color, isNotNull, reason: 'the pill lost its background');
    final text = t.widget<Text>(find.text('A line of dialogue'));
    expect(text.style?.shadows, isNull,
        reason: 'a shadow under a pill is noise');
  });

  testWidgets('background off: no pill, but a shadow so the words survive',
      (t) async {
    final box = await pill(t, background: false);
    final d = box.decoration as BoxDecoration?;
    expect(d?.color, isNull, reason: 'the background is off and still paints');
    final text = t.widget<Text>(find.text('A line of dialogue'));
    expect(text.style?.shadows, isNotNull,
        reason: 'white text with no pill and no shadow disappears over a '
            'bright frame');
    expect(text.style!.shadows!, isNotEmpty);
    // The outline, not just a glow: four small offset shadows that draw an
    // edge, plus the soft one. A single centred shadow leaves white text
    // legible but edgeless over a light scene.
    final diagonal = text.style!.shadows!
        .where((sh) => sh.offset.dx != 0 && sh.offset.dy != 0)
        .length;
    expect(diagonal, 4,
        reason: 'the bare caption needs an outline on all four sides, and the '
            'offsets must stay small enough not to smear a joined script');
    expect(text.style!.shadows!.length, 5,
        reason: 'four outline sides plus the one soft glow that carries the '
            'text over a busy frame');
  });

  test('the preference defaults to off and survives a change', () async {
    SharedPreferences.setMockInitialValues({});
    final s = NightModeService.instance;
    await s.load();
    expect(s.captionBackground, isFalse,
        reason: 'the owner asked for captions with no box on them; the pill is '
            'now the opt-in, not the default');
    await s.setCaptionBackground(false);
    expect(s.captionBackground, isFalse);
    final p = await SharedPreferences.getInstance();
    expect(p.getBool('caption_background'), isFalse);
    await s.setCaptionBackground(true);
    expect(p.getBool('caption_background'), isTrue);
  });
}
