import 'package:drama_now/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'render_fonts.dart';

/// The ink survey's measuring instrument, in one place so it can be tested.
///
/// Four failures in one night came from this function reporting confidently and
/// wrongly: a 0.5 dp tolerance that flagged letterSpacing, a comparison against
/// the paragraph's own box instead of the clip the user looks through, and a
/// bound built in the child's local coordinates compared against ink in global
/// ones. Each was invisible from the list it produced.
///
/// So the instrument has its own test (`test/ink_survey_selftest_test.dart`),
/// which mounts known cases and asserts what the survey says about each. A
/// survey that fails its self-test has no business reporting a list.
List<String> inkFindings(WidgetTester t, String screen, Size size) {
  // A set: one paragraph reported twice is one finding. The exam caught the
  // duplicate, which is what the exam is for.
  final out = <String>{};
  final screenRect = Offset.zero & size;
  // A glyph's ink sits outside its box from font metrics and letterSpacing
  // alone: half the app's labels start at 0.6 dp, and a 0.5 dp tolerance
  // reported 216 "findings" at 320x640 that were the instrument, not the app.
  // 1.5 dp is above the metric noise and below anything a person can see.
  const tol = 1.5;
  for (final p in t.allRenderObjects.whereType<RenderParagraph>()) {
    final plain = p.text.toPlainText();
    if (plain.trim().isEmpty) continue;
    final boxes = p.getBoxesForSelection(
        TextSelection(baseOffset: 0, extentOffset: plain.length));
    if (boxes.isEmpty) continue;
    var ink = boxes.first.toRect();
    for (final b in boxes.skip(1)) {
      ink = ink.expandToInclude(b.toRect());
    }
    if (ink.width <= 0 || ink.height <= 0) continue;
    // The comparison is ink against the bounds the user actually looks
    // through: the nearest clipping ancestor, or the paragraph's own box when
    // the paragraph is its own clip. A tolerance on the paragraph's own box
    // answers "how much overhang do I forgive"; this answers "can the user see
    // it cut", which is the question that decides whether it is a defect.
    final clip = nearestClip(p);
    // What the user can see is the clip's rect intersected with the screen.
    // Without this, every row of a list below the fold reads as "bottom by 940
    // dp": the ink is outside the viewport's clip, and the viewport is on
    // screen, but the ink is not on screen at all and no scroll position shows
    // it as cut. 592 findings, most of them this.
    // Both rects are in global coordinates. The bound used to be built in the
    // child's local space and compared against global ink, which reported
    // "bottom by 513.2 dp" on a clip that contained the text: a bound at
    // -144,-547 against ink at 144,547 is the same place twice, in two spaces.
    final bound = clip == null
        ? (p.localToGlobal(Offset.zero) & p.size)
        : ((clip as RenderBox).localToGlobal(Offset.zero) & clip.size);
    final at = p.localToGlobal(Offset.zero);
    final global = Rect.fromLTRB(at.dx + ink.left, at.dy + ink.top,
        at.dx + ink.right, at.dy + ink.bottom);
    // The discriminator is whether the clip can be scrolled past, not whether
    // the ink overlaps the screen. A scroll viewport reveals its overflow: the
    // user scrolls and sees it, so ink outside it is never a defect - and a row
    // cut in half by the viewport's bottom edge is not one either, which is why
    // an overlap test was the wrong rule. A fixed box that cannot scroll
    // reveals nothing, so ink outside it is the defect this survey is for.
    if (clip != null && _isScrollViewport(clip)) continue;
    final visible = bound.intersect(screenRect);
    if (visible.isEmpty || !visible.overlaps(global)) continue;
    if (!bound.inflate(tol).contains(global.topLeft) ||
        !bound.inflate(tol).contains(global.bottomRight)) {
      final over = <String>[];
      if (global.left < bound.left - tol) {
        over.add('left by ${(bound.left - global.left).toStringAsFixed(1)} dp');
      }
      if (global.top < bound.top - tol) {
        over.add('top by ${(bound.top - global.top).toStringAsFixed(1)} dp');
      }
      if (global.right > bound.right + tol) {
        over.add('right by ${(global.right - bound.right).toStringAsFixed(1)} dp');
      }
      if (global.bottom > bound.bottom + tol) {
        over.add(
            'bottom by ${(global.bottom - bound.bottom).toStringAsFixed(1)} dp');
      }
      out.add('$screen | "$plain" | ink ${rectText(global)} | '
          'bound ${rectText(bound)} '
          '(${clip == null ? "own box" : "nearest clip"}) | '
          '${over.join(", ")} | '
          '${clip == null ? "clipped: no (box is not a clip)" : "clipped: yes"}');
    }
    // Ink outside the screen is only a defect if it could be seen: a paragraph
    // inside a clipping ancestor is clipped, and an overlay animated off-screen
    // is not painting at anyone.
    if (clip != null || inViewport(p)) continue;
    if (!screenRect.inflate(tol).contains(global.topLeft) ||
        !screenRect.inflate(tol).contains(global.bottomRight)) {
      out.add('$screen | "$plain" | ink ${rectText(global)} | '
          'bound ${rectText(screenRect)} (screen) | '
          'off the screen on a ${size.width.toInt()}x${size.height.toInt()} | '
          'clipped: no');
    }
  }
  // Controls: a button's own box off the screen is a control the user cannot
  // reach, even when its label happens to be legible.
  for (final e
      in find.byWidgetPredicate((w) => w is ButtonStyleButton).evaluate()) {
    final ro = e.renderObject;
    if (ro is! RenderBox || !ro.hasSize) continue;
    if (inViewport(ro)) continue;
    final r = ro.localToGlobal(Offset.zero) & ro.size;
    if (!screenRect.inflate(tol).contains(r.topLeft) ||
        !screenRect.inflate(tol).contains(r.bottomRight)) {
      out.add('$screen: a button paints off the screen at ${rectText(r)}');
    }
  }
  return out.toList();
}

String rectText(Rect r) =>
    '${r.left.toStringAsFixed(1)},${r.top.toStringAsFixed(1)} '
    '${r.width.toStringAsFixed(1)}x${r.height.toStringAsFixed(1)}';

/// The nearest ancestor that clips its child, or null when nothing does.
RenderObject? nearestClip(RenderObject o) {
  var p = o.parent;
  var guard = 0;
  while (p != null && guard++ < 200) {
    if (p is RenderClipRect ||
        p is RenderClipRRect ||
        p is RenderClipPath ||
        p is RenderClipOval) {
      return p;
    }
    p = p.parent;
  }
  return null;
}

/// Whether this clip is the scroll viewport itself (or its own clip layer),
/// rather than a fixed box that happens to sit inside a scrolling page.
bool _isScrollViewport(RenderObject clip) {
  RenderObject? o = clip;
  for (var i = 0; i < 3 && o != null; i++) {
    if (o is RenderViewport || o is RenderShrinkWrappingViewport) return true;
    o = o.parent;
  }
  return false;
}

/// Whether this render object sits inside a scroll viewport.
bool inViewport(RenderObject o) {
  var p = o.parent;
  var guard = 0;
  while (p != null && guard++ < 200) {
    if (p is RenderViewport || p is RenderShrinkWrappingViewport) return true;
    p = p.parent;
  }
  return false;
}

/// The instrument's own exam. Three cases, one of which must be flagged and two
/// of which must not, with the flagged one checked against rects this function
/// measures itself rather than against numbers the survey produced.
///
/// The survey runs this first and does not report a list if it fails.
Future<void> surveySelfTest(WidgetTester t) async {
  // Inter and Cinzel registered, dark theme mounted: an exam run in the default
  // test font calibrates a tolerance for a font that never paints.
  await loadRenderFonts();
  const size = Size(320, 568);

  Future<void> mount(Widget child) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1.0;
    await t.pumpWidget(MaterialApp(
      theme: AppTheme.darkTheme,
      home: Scaffold(
        backgroundColor: const Color(0xFF101010),
        body: Align(alignment: Alignment.topLeft, child: child),
      ),
    ));
    await t.pumpAndSettle();
  }

  // A: a label wider than its clip - must be flagged, with its real numbers.
  const cut = 'WWWWWWWWWWWW';
  await mount(const ClipRect(
    child: SizedBox(
      width: 60,
      height: 24,
      child: Align(
        alignment: Alignment.topLeft,
        child: Text(cut,
            maxLines: 1,
            softWrap: false,
            style: TextStyle(color: Colors.white, fontSize: 16)),
      ),
    ),
  ));
  final flagged = inkFindings(t, 'selftest', size);
  expect(flagged, hasLength(1),
      reason: 'the instrument did not flag a label cut by its clip: $flagged');
  final para = t.allRenderObjects
      .whereType<RenderParagraph>()
      .firstWhere((p) => p.text.toPlainText() == cut);
  final plain = para.text.toPlainText();
  final boxes = para.getBoxesForSelection(
      TextSelection(baseOffset: 0, extentOffset: plain.length));
  var r = boxes.first.toRect();
  for (final b in boxes.skip(1)) {
    r = r.expandToInclude(b.toRect());
  }
  final at = para.localToGlobal(Offset.zero);
  final ink = Rect.fromLTRB(
      at.dx + r.left, at.dy + r.top, at.dx + r.right, at.dy + r.bottom);
  final clipBox = t.renderObject<RenderBox>(find.byType(ClipRect));
  final clipRect = clipBox.localToGlobal(Offset.zero) & clipBox.size;
  expect(ink.right, greaterThan(clipRect.right + 1.5),
      reason: 'case A is not a cut: ink ${ink.right} clip ${clipRect.right}');
  expect(flagged.single, contains('right by '
      '${(ink.right - clipRect.right).toStringAsFixed(1)} dp'),
      reason: 'the finding does not carry the measured overflow: '
          '${flagged.single}');
  expect(flagged.single, contains('clipped: yes'));

  // A2: cut at the bottom, not the right. Every defect tonight was a bottom
  // edge - the CTA past 568, the stat line under it, the trial label past its
  // box, the chest strip - so an instrument proved only on the right edge
  // would have passed all four.
  const tall = 'Bottom';
  await mount(const ClipRect(
    child: SizedBox(
      width: 200,
      height: 8,
      child: Align(
        alignment: Alignment.topLeft,
        child: Text(tall,
            maxLines: 1,
            style: TextStyle(color: Colors.white, fontSize: 16)),
      ),
    ),
  ));
  final bottomCut = inkFindings(t, 'selftest', size);
  expect(bottomCut, hasLength(1),
      reason: 'a label cut at the bottom was not flagged: $bottomCut');
  expect(bottomCut.single, contains('bottom by'), reason: bottomCut.single);
  expect(bottomCut.single, contains('clipped: yes'));

  // A3: a rounded clip is a clip. Same label, ClipRRect instead of ClipRect.
  const round = 'WWWWWWWWWWWW';
  await mount(const ClipRRect(
    borderRadius: BorderRadius.all(Radius.circular(6)),
    child: SizedBox(
      width: 60,
      height: 24,
      child: Align(
        alignment: Alignment.topLeft,
        child: Text(round,
            maxLines: 1,
            softWrap: false,
            style: TextStyle(color: Colors.white, fontSize: 16)),
      ),
    ),
  ));
  final rounded = inkFindings(t, 'selftest', size);
  expect(rounded, hasLength(1),
      reason: 'a label cut by a rounded clip was not flagged: $rounded');
  expect(rounded.single, contains('nearest clip'));

  // D: a row inside a scroll viewport, below the fold. The ink is outside the
  // viewport's clip and the viewport is on screen, but the ink is not on screen
  // at all - no scroll position shows it cut. The first examined run reported
  // 592 findings, most of them this shape.
  await mount(SizedBox(
    height: 200,
    child: ListView(children: [
      for (var i = 0; i < 20; i++)
        SizedBox(
          height: 40,
          child: Text('row $i',
              style: const TextStyle(color: Colors.white, fontSize: 16)),
        ),
    ]),
  ));
  expect(inkFindings(t, 'selftest', size), isEmpty,
      reason: 'rows below the fold of a scroll view were reported as cuts');

  // E: a row cut in half by the bottom edge of a scroll viewport. Scrolling
  // reveals it, so it is not a defect - and an overlap-with-screen test would
  // still flag it, which is why the rule is about the clip, not the screen.
  await mount(SizedBox(
    height: 100,
    child: ListView(children: [
      const SizedBox(
        height: 80,
        child: Text('above',
            style: TextStyle(color: Colors.white, fontSize: 16)),
      ),
      const SizedBox(
        height: 80,
        child: Text('half cut by the edge',
            style: TextStyle(color: Colors.white, fontSize: 16)),
      ),
    ]),
  ));
  expect(inkFindings(t, 'selftest', size), isEmpty,
      reason: 'a row cut by the scroll viewport edge was reported as a cut');

  // B: letterSpacing overhang inside an unclipped box - must not be flagged.
  await mount(const SizedBox(
    width: 300,
    child: Text('Settings',
        style: TextStyle(
            color: Colors.white, fontSize: 16, letterSpacing: 0.6)),
  ));
  expect(inkFindings(t, 'selftest', size), isEmpty,
      reason: 'a fraction of overhang inside the box was reported');

  // C: a clipped paragraph off the screen - must not be flagged.
  await mount(Transform.translate(
    offset: const Offset(0, 900),
    child: const ClipRect(
      child: SizedBox(
        width: 120,
        height: 40,
        child: Text('Offscreen',
            style: TextStyle(color: Colors.white, fontSize: 16)),
      ),
    ),
  ));
  expect(inkFindings(t, 'selftest', size), isEmpty,
      reason: 'an overlay animated off screen was reported');
}
