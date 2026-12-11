import 'package:drama_now/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'render_fonts.dart';

/// Words the layout breaks in the middle: "DISC/OVER", "SHOR/TS".
///
/// Nothing else in this file can see them. A word wrapped inside a box that is
/// too narrow for it throws no overflow and paints no ink outside anything, so
/// the 200% survey reported the bottom navigation clean (0 findings, CI run
/// 48272024265) while a real device at font_scale 2.0 painted DISC/OVER,
/// SHOR/TS, REWA/RDS, PROFI/LE and GAME/S.
///
/// The question is asked of the paragraph's own layout: take each run of Latin
/// letters or digits and ask where its glyphs sit. If they sit on more than one
/// line, the word was broken. CJK has no spaces and breaks anywhere by design,
/// so only ASCII words count. A paragraph cut by maxLines has no boxes for the
/// hidden text, which is the ellipsis question, not this one.
List<String> wordBreakFindings(WidgetTester t, String screen) {
  final out = <String>{};
  final word = RegExp(r"[A-Za-z0-9]{2,}");
  for (final p in t.allRenderObjects.whereType<RenderParagraph>()) {
    if (!p.attached || !p.hasSize) continue;
    final plain = p.text.toPlainText();
    if (plain.trim().isEmpty) continue;
    for (final m in word.allMatches(plain)) {
      final boxes = p.getBoxesForSelection(
          TextSelection(baseOffset: m.start, extentOffset: m.end));
      if (boxes.length < 2) continue;
      final tops = boxes.map((b) => b.top).toList()..sort();
      if (tops.last - tops.first <= 1.0) continue;
      out.add("$screen: '${m.group(0)}' broken across ${boxes.length} lines in a "
          "${p.constraints.maxWidth.toStringAsFixed(1)} dp paragraph, "
          "${rectText(_painted(p))}");
    }
  }
  return out.toList();
}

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

/// The ink the glyphs paint, ignoring the advance of whitespace.
///
/// getBoxesForSelection returns a box that includes the advance of a space at
/// the end of a line, so a paragraph that wraps after a space reports as wider
/// than the glyphs it paints. The gate read that as a 5.9 dp overflow on "Skip
/// forward or back 10 seconds" at 320x640 200%; the painted ink ended 3.5 dp
/// inside the box. Measured in pixels before this rule was written, and the
/// rule exists so the next reader does not have to repeat it.
Rect? glyphInk(RenderParagraph p, String plain) {
  Rect? out;
  Rect? boxAt(int i) {
    final b = p.getBoxesForSelection(
        TextSelection(baseOffset: i, extentOffset: i + 1));
    return b.isEmpty ? null : b.first.toRect();
  }

  for (var i = 0; i < plain.length; i++) {
    if (plain[i].trim().isEmpty) continue;
    var r = boxAt(i);
    if (r == null) continue;
    // A glyph whose box runs into the whitespace after it takes that space's
    // advance with it. The painted glyph ends where the space starts, so the
    // box is clamped to the space's own left edge when the two share a line.
    if (i + 1 < plain.length && plain[i + 1].trim().isEmpty) {
      final next = boxAt(i + 1);
      if (next != null && (next.top - r.top).abs() < 0.5 && next.left < r.right) {
        r = Rect.fromLTRB(r.left, r.top, next.left, r.bottom);
      }
    }
    out = out == null ? r : out.expandToInclude(r);
  }
  return out;
}

/// True when the glyphs paint outside [bound], whitespace excluded.
bool paintsOutside(RenderParagraph p, String plain, Rect bound, double tol,
    {bool checkX = true, bool checkY = true}) {
  final glyphs = glyphInk(p, plain);
  if (glyphs == null) return false;
  final g = _painted(p, glyphs);
  final b = bound.inflate(tol);
  if (checkX && (g.left < b.left || g.right > b.right)) return true;
  if (checkY && (g.top < b.top || g.bottom > b.bottom)) return true;
  return false;
}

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
    // The bound is the box the user looks through, and only counts as a cut
    // where it cannot be scrolled past. Two relationships decide that, and the
    // first version of this got both wrong:
    //   - a clipping box *between* the paragraph and its scroll viewport is a
    //     fixed box. Scrolling moves the box with the text, so the cut is
    //     permanent: report it.
    //   - a clipping box *outside* the viewport is the page frame, and the
    //     viewport edge is the fold. Scrolling reveals the ink, so overflow
    //     along the scroll axis is a list being a list. Overflow across the
    //     scroll axis is still permanent - a vertical list cannot scroll
    //     sideways - so that is reported against the viewport's rect.
    final anc = _ancestryOf(p);
    final vpBox = anc.viewport is RenderBox && (anc.viewport! as RenderBox).hasSize
        ? anc.viewport! as RenderBox
        : null;
    final vpRect = vpBox == null ? null : _painted(vpBox);
    final clipBox = anc.clip is RenderBox && (anc.clip! as RenderBox).hasSize
        ? anc.clip! as RenderBox
        : null;
    final clipRect = clipBox == null ? null : _painted(clipBox);
    final innerCut =
        clipRect != null && (anc.viewport == null || anc.clipInsideViewport);
    // The bound is a clip the user actually looks through: a clipping
    // ancestor, or the scroll viewport. A paragraph's own box is never a
    // bound. Glyph ink hangs a fraction of a dp outside its own box from font
    // metrics alone, so "it left its own box" is not a finding and cannot be
    // one here - the gate that read it as one reported three non-defects at
    // 320x640 (login 3.1 dp, force update 7.1 dp) and could never pass. Ink
    // that is genuinely off the screen with nothing clipping it is caught
    // below, against the screen.
    Rect? bound;
    var boundName = '';
    if (innerCut) {
      bound = clipRect;
      boundName = 'nearest clip';
    } else if (vpRect != null) {
      bound = vpRect;
      boundName = 'scroll viewport';
    } else if (clipRect != null) {
      bound = clipRect;
      boundName = 'nearest clip';
    }
    // Which axis of this viewport can actually move. Overflow on that axis is
    // reachable; overflow across it is not.
    final scrollAxes = (innerCut || anc.viewport == null)
        ? const <Axis>{}
        : _scrollAxes(anc.viewport!);
    // The ink in global coordinates: the paragraph's origin plus the ink's own
    // rect. Both sides of every comparison below are global, which is the only
    // space the two can be compared in.
    final global = _painted(p, ink);
    // What a finding reports is the ink, not the selection box. The box carries
    // the advance of a space at a line end, so a finding printed from it names
    // dp that no glyph paints - 4.6 dp on the design lane's case O, whose glyph
    // ink overflow is 134.8. The condition and the number both use the ink.
    final glyphs = glyphInk(p, plain);
    final inkGlobal = glyphs == null ? global : _painted(p, glyphs);
    final edge = bound;
    if (edge != null) {
      final visible = edge.intersect(screenRect);
      if (!visible.isEmpty && visible.overlaps(inkGlobal)) {
        if (!edge.inflate(tol).contains(inkGlobal.topLeft) ||
            !edge.inflate(tol).contains(inkGlobal.bottomRight)) {
          final over = <String>[];
          final scrollsX = scrollAxes.contains(Axis.horizontal);
          final scrollsY = scrollAxes.contains(Axis.vertical);
          if (!scrollsX && inkGlobal.left < edge.left - tol) {
            over.add(
                'left by ${(edge.left - inkGlobal.left).toStringAsFixed(1)} dp');
          }
          if (!scrollsY && inkGlobal.top < edge.top - tol) {
            over.add('top by ${(edge.top - inkGlobal.top).toStringAsFixed(1)} dp');
          }
          if (!scrollsX && inkGlobal.right > edge.right + tol) {
            over.add(
                'right by ${(inkGlobal.right - edge.right).toStringAsFixed(1)} dp');
          }
          if (!scrollsY && inkGlobal.bottom > edge.bottom + tol) {
            over.add('bottom by '
                '${(inkGlobal.bottom - edge.bottom).toStringAsFixed(1)} dp');
          }
          // Everything it left its box by is reachable by scrolling this
          // viewport.
          if (over.isNotEmpty &&
              paintsOutside(p, plain, edge, tol,
                  checkX: over.any((o) => o.contains('left') || o.contains('right')),
                  checkY: over.any((o) => o.contains('top') || o.contains('bottom')))) {
            out.add('$screen | "$plain" | ink ${rectText(inkGlobal)} | '
                'bound ${rectText(edge)} ($boundName) | '
                '${over.join(", ")} | clipped: yes');
          }
        }
      }
    }
    // Ink outside the screen is only a defect if it could be seen: a paragraph
    // inside a clipping ancestor is clipped, and an overlay animated off-screen
    // is not painting at anyone.
    if (clipRect != null || anc.viewport != null) continue;
    if ((!screenRect.inflate(tol).contains(inkGlobal.topLeft) ||
            !screenRect.inflate(tol).contains(inkGlobal.bottomRight)) &&
        paintsOutside(p, plain, screenRect, tol,
            checkX: inkGlobal.left < screenRect.left - tol ||
                inkGlobal.right > screenRect.right + tol,
            checkY: inkGlobal.top < screenRect.top - tol ||
                inkGlobal.bottom > screenRect.bottom + tol)) {
      out.add('$screen | "$plain" | ink ${rectText(inkGlobal)} | '
          'bound ${rectText(screenRect)} (screen) | '
          'off the screen on a ${size.width.toInt()}x${size.height.toInt()} | '
          'clipped: no');
    }
  }
  // Controls: a button's own box off the screen is a control the user cannot
  // reach, even when its label happens to be legible.
  var unsizedButtons = 0;
  for (final e
      in find.byWidgetPredicate((w) => w is ButtonStyleButton).evaluate()) {
    final ro = e.renderObject;
    if (ro is! RenderBox || !ro.hasSize) {
      // An unsized button is a control the user cannot reach, not a case to
      // drop: skipping it silently is how a survey reports a broken screen
      // clean. It is counted, and reported below.
      unsizedButtons++;
      continue;
    }
    if (inViewport(ro)) continue;
    final r = ro.localToGlobal(Offset.zero) & ro.size;
    if (!screenRect.inflate(tol).contains(r.topLeft) ||
        !screenRect.inflate(tol).contains(r.bottomRight)) {
      out.add('$screen: a button paints off the screen at ${rectText(r)}');
    }
  }
  if (unsizedButtons > 0) {
    out.add('$screen: $unsizedButtons button(s) had no size at all - '
        'unreachable, and skipped by the off-screen check');
  }
  return out.toList();
}

/// Text painted on top of other text, reported with both rects and the
/// overlap in dp.
///
/// D40 was invisible to both existing checks: the progress thumb covered the
/// last character of "00:00" and the next-episode label sat on "01:15", and
/// nothing overflowed its own box, so no layout error fired and the ink check
/// saw every paragraph inside its clip. Two pieces landing on each other is a
/// third kind of defect, so it gets a third check.
///
/// Scoped to text against text within one route. A scrim over artwork or a
/// badge over a card is layered design, and a modal panel over the page it
/// covers is design too, so pairs are compared only when they belong to the
/// same route - otherwise every dialog in the app would report its own body
/// over the screen underneath it.
List<String> overlapFindings(WidgetTester t, String screen) {
  const tol = 1.5;
  final out = <String>[];
  final seen = <RenderParagraph>{};
  final items = <_Para>[];

  void visit(Element e) {
    final ro = e.renderObject;
    if (ro is RenderParagraph &&
        ro.hasSize &&
        ro.text.toPlainText().trim().isNotEmpty &&
        seen.add(ro)) {
      Object? route;
      try {
        route = ModalRoute.of(e);
      } catch (_) {
        route = null;
      }
      final covering = <Object, Rect>{};
      e.visitAncestorElements((a) {
        final box = a.renderObject;
        Rect? rect;
        if (box is RenderDecoratedBox) {
          final d = box.decoration;
          if (d is BoxDecoration && d.color != null && d.color!.a > 0.5) {
            rect = _globalRect(box);
          }
        } else if (box is RenderPhysicalModel && box.color.a > 0.5) {
          rect = _globalRect(box);
        }
        if (rect != null) covering[box!] = rect;
        return true;
      });
      // A paragraph's box is not what the user sees: a scroll viewport or a
      // clip cuts it. Two boxes that meet outside the visible part of one of
      // them are not two pieces of text on top of each other. The tutorial
      // overlay's last tip and its "Got it" button are 16 dp apart on screen
      // and 27 dp inside each other by box, because the tip scrolls under the
      // viewport edge - that pair is clipped, not colliding.
      var visible = _globalRect(ro);
      e.visitAncestorElements((a) {
        final box = a.renderObject;
        if (box is RenderClipRect ||
            box is RenderClipRRect ||
            box is RenderClipPath ||
            box is RenderClipOval ||
            box is RenderAbstractViewport) {
          if (box is RenderBox && box.hasSize) {
            visible = visible.intersect(_globalRect(box));
          }
        }
        return true;
      });
      if (visible.width <= 1.5 || visible.height <= 1.5) return;
      items.add(_Para(ro, route, covering, visible));
    }
    e.visitChildren(visit);
  }

  final root = t.binding.rootElement;
  if (root != null) visit(root);

  final screenRect = Offset.zero & t.view.physicalSize / t.view.devicePixelRatio;
  for (var i = 0; i < items.length; i++) {
    for (var j = i + 1; j < items.length; j++) {
      if (!identical(items[i].route, items[j].route)) continue;
      final a = items[i].rect;
      final b = items[j].rect;
      if (!a.overlaps(b)) continue;
      if (!a.overlaps(screenRect) || !b.overlaps(screenRect)) continue;
      final hit = a.intersect(b);
      if (hit.width <= tol || hit.height <= tol) continue;
      // One box almost entirely inside the other is layering - a panel, a
      // scrim, a badge sitting on a card - not two pieces colliding on a row.
      // A partial overlap is the D40 shape: a label landing on the last
      // character of a time, a thumb over a glyph.
      // A layer only counts when it belongs to one side of the pair. A card
      // that holds both paragraphs is not a layer between them, and treating
      // it as one would hide every collision inside every card.
      final coversB = items[i].covering.entries.any((kv) =>
          kv.value.contains(b.center) && !items[j].covering.containsKey(kv.key));
      final coversA = items[j].covering.entries.any((kv) =>
          kv.value.contains(a.center) && !items[i].covering.containsKey(kv.key));
      if (coversB || coversA) continue;
      final smaller = a.width * a.height < b.width * b.height
          ? a.width * a.height
          : b.width * b.height;
      if (hit.width * hit.height >= 0.8 * smaller) continue;
      out.add('$screen | "${items[i].p.text.toPlainText().trim()}" '
          '${rectText(a)} overlaps "${items[j].p.text.toPlainText().trim()}" '
          '${rectText(b)} by ${hit.width.toStringAsFixed(1)}x'
          '${hit.height.toStringAsFixed(1)} dp');
    }
  }
  return out;
}

/// A box's rect in the space the user sees: the box's own geometry pushed
/// through every paint transform above it.
///
/// This is the fifth rule. A paragraph inside a FittedBox reports its unscaled
/// width, so an offset-only rect is a rect nobody sees: the my-list tab row
/// was reported off the screen at every size by both instruments because the
/// labels are laid out at 278.9 and 213.1 and then scaled down to fit their
/// share - the frame shows both whole, 164 to 307, with a 21 dp gap. The app
/// uses FittedBox for exactly the text that has to fit, which puts the blind
/// spot on the highest-risk text in the app.
Rect _painted(RenderBox box, [Rect? local]) =>
    MatrixUtils.transformRect(
        box.getTransformTo(null), local ?? (Offset.zero & box.size));

Rect _globalRect(RenderBox box) => _painted(box);

class _Para {
  _Para(this.p, this.route, this.covering, this.visible);
  final RenderParagraph p;
  final Object? route;

  /// Opaque surfaces painted between this paragraph and its route: a panel, a
  /// sheet, a card. Text that sits under one of these is behind a design
  /// layer, not colliding with what is on the other side of it.
  final Map<Object, Rect> covering;

  /// The part of the paragraph the user can actually see, after every clip and
  /// viewport above it.
  final Rect visible;
  Rect get rect => visible;
}

String rectText(Rect r) =>
    '${r.left.toStringAsFixed(1)},${r.top.toStringAsFixed(1)} '
    '${r.width.toStringAsFixed(1)}x${r.height.toStringAsFixed(1)}';

/// Whether this render object sits inside a scroll viewport of any kind.
///
/// RenderAbstractViewport, not RenderViewport: SingleChildScrollView's viewport
/// is a private class, and a check that only knew the two public ones reported
/// every below-the-fold row of a SingleChildScrollView as a cut.
bool inViewport(RenderObject o) => _ancestryOf(o).viewport != null;

/// The nearest clipping box and the nearest scroll viewport above a render
/// object, and whether the clip sits between the object and that viewport.
class _Ancestry {
  const _Ancestry(this.clip, this.viewport, this.clipInsideViewport);
  final RenderObject? clip;
  final RenderAbstractViewport? viewport;
  final bool clipInsideViewport;
}

_Ancestry _ancestryOf(RenderObject o) {
  RenderObject? clip;
  RenderAbstractViewport? viewport;
  var clipDepth = -1;
  var vpDepth = -1;
  var p = o.parent;
  var d = 0;
  while (p != null && d++ < 400) {
    if (clip == null &&
        (p is RenderClipRect ||
            p is RenderClipRRect ||
            p is RenderClipPath ||
            p is RenderClipOval)) {
      clip = p;
      clipDepth = d;
    }
    if (viewport == null && p is RenderAbstractViewport) {
      viewport = p;
      vpDepth = d;
    }
    if (clip != null && viewport != null) break;
    p = p.parent;
  }
  return _Ancestry(clip, viewport, clip != null && viewport != null && clipDepth < vpDepth);
}

/// The axes this viewport can scroll on.
///
/// A RenderViewport knows its axis. A single-child scroll view does not expose
/// one, so the axis is the one where its content is bigger than the viewport.
Set<Axis> _scrollAxes(RenderAbstractViewport vp) {
  final axes = <Axis>{};
  if (vp is RenderViewport) axes.add(vp.axis);
  if (vp is RenderShrinkWrappingViewport) axes.add(vp.axis);
  if (axes.isNotEmpty) return axes;
  // RenderAbstractViewport is a mixin on RenderObject, so the size lives on
  // the RenderBox it is mixed into, not on the interface.
  final RenderBox? vpBox = vp is RenderBox ? vp as RenderBox : null;
  if (vpBox == null || !vpBox.hasSize) return axes;
  Rect? content;
  vpBox.visitChildren((c) {
    if (c is! RenderBox || !c.hasSize) return;
    final r = c.localToGlobal(Offset.zero) & c.size;
    content = content == null ? r : content!.expandToInclude(r);
  });
  final box = content;
  if (box == null) return axes;
  if (box.height > vpBox.size.height + 1) axes.add(Axis.vertical);
  if (box.width > vpBox.size.width + 1) axes.add(Axis.horizontal);
  return axes;
}

/// The instrument's own exam. Seventeen cases: six that must be flagged and
/// eleven that must not. The flagged ones are checked against rects this
/// function measures itself rather than against numbers the survey produced, so
/// a case cannot pass by agreeing with the thing it is testing.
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

  // F: the shape every screen in the app has - an outer ClipRect (the page
  // frame) around a scroll view - with a row below the fold. The frame's clip
  // is outside the viewport, so the fold is the viewport's edge and scrolling
  // reveals the row. Without this case the instrument reported 34 cuts at
  // 320x640, most of them this shape.
  await mount(ClipRect(
    child: SizedBox(
      height: 200,
      child: ListView(children: [
        for (var i = 0; i < 20; i++)
          SizedBox(
            height: 40,
            child: Text('framed row $i',
                style: const TextStyle(color: Colors.white, fontSize: 16)),
          ),
      ]),
    ),
  ));
  expect(inkFindings(t, 'selftest', size), isEmpty,
      reason: 'a row below the fold inside a page frame was reported as a cut');

  // G: a fixed box inside a scroll view. The box moves with the text when the
  // list scrolls, so its cut is permanent and must be reported - this is the
  // case that stops the fold exemption from swallowing real defects.
  await mount(SizedBox(
    height: 200,
    child: ListView(children: const [
      SizedBox(
        height: 8,
        child: ClipRect(
          child: Align(
            alignment: Alignment.topLeft,
            child: Text('cut inside a list row',
                maxLines: 1,
                style: TextStyle(color: Colors.white, fontSize: 16)),
          ),
        ),
      ),
    ]),
  ));
  final inList = inkFindings(t, 'selftest', size);
  expect(inList, hasLength(1),
      reason: 'a label cut by a fixed box inside a scroll view was not '
          'flagged: $inList');
  expect(inList.single, contains('bottom by'), reason: inList.single);
  expect(inList.single, contains('nearest clip'), reason: inList.single);

  // H: a title cut about 100 dp wide inside a vertical-only list. This is the
  // shape the survey found on the search screen, and it is the case that must
  // fail: the list scrolls vertically, so the extra width has nowhere to go and
  // no scroll position reveals it.
  const wide = "I Returned with the Wolf King's Twins";
  await mount(SizedBox(
    height: 200,
    child: ListView(children: const [
      SizedBox(
        height: 60,
        child: Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: 120,
            child: ClipRect(
              child: Text(wide,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(color: Colors.white, fontSize: 16)),
            ),
          ),
        ),
      ),
    ]),
  ));
  final listCut = inkFindings(t, 'selftest', size);
  expect(listCut, hasLength(1),
      reason: 'a title cut horizontally inside a vertical-only list was not '
          'flagged: $listCut');
  final cutPx = double.parse(
      RegExp(r'right by ([0-9.]+) dp').firstMatch(listCut.single)!.group(1)!);
  expect(cutPx, greaterThan(100),
      reason: 'the vertical-only list case is not the 100 dp cut it claims to '
          'be: ${listCut.single}');
  expect(listCut.single, contains('nearest clip'), reason: listCut.single);

  // I: a chip inside a horizontal scroll view, past the right edge of the
  // viewport - must not be flagged. A horizontal list scrolls sideways, so
  // scrolling reveals the chip and the cut is the fold, not a clip.
  await mount(SizedBox(
    height: 40,
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        for (var i = 0; i < 8; i++)
          SizedBox(
            width: 80,
            child: Text('chip $i',
                maxLines: 1,
                softWrap: false,
                style: const TextStyle(color: Colors.white, fontSize: 16)),
          ),
      ]),
    ),
  ));
  expect(inkFindings(t, 'selftest', size), isEmpty,
      reason: 'a chip past the right edge of a horizontal scroll view was '
          'reported as a cut, but scrolling sideways reveals it');

  // L: a tip that scrolls under its viewport edge with a button below the
  // viewport. The two boxes meet, the ink does not, and reporting it would
  // have sent a first-run overlay to the fix list for nothing.
  await mount(SizedBox(
    width: 200,
    height: 120,
    child: Column(children: [
      SizedBox(
        height: 80,
        child: SingleChildScrollView(
          child: Column(children: const [
            SizedBox(height: 60, child: Text('tip above')),
            SizedBox(
              height: 60,
              child: Text('Skip forward or back 10 seconds',
                  style: TextStyle(fontSize: 16)),
            ),
          ]),
        ),
      ),
      const SizedBox(height: 16),
      const Text('Got it', style: TextStyle(fontSize: 16)),
    ]),
  ));
  expect(overlapFindings(t, 'selftest'), isEmpty,
      reason: 'text scrolled under a viewport edge was reported as colliding '
          'with what sits below the viewport');

  // M: a label laid out wider than its box and scaled down to fit - the
  // my-list tab row's shape, and the fifth rule's case. Both checks must see
  // the painted rect, not the unscaled one.
  await mount(Center(
    child: SizedBox(
      width: 100,
      height: 30,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: const Text('RECENTLY WATCHED',
            style: TextStyle(color: Colors.white, fontSize: 40)),
      ),
    ),
  ));
  expect(inkFindings(t, 'selftest', size), isEmpty,
      reason: 'a FittedBox label that is scaled down to fit was reported as a '
          'cut, because the rect was read without the paint transform');
  expect(overlapFindings(t, 'selftest'), isEmpty,
      reason: 'a FittedBox label was reported as overlapping something, '
          'because the rect was read without the paint transform');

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

  // W1: a line that wraps after a space, where the space's advance crosses the
  // clip but the glyphs do not - must not be flagged. This is the 5.9 dp the
  // gate reported on "Skip forward or back 10 seconds": the selection box
  // includes the advance of the space at the wrap point, the painted glyphs do
  // not, and the painted ink ended inside the box.
  await mount(const ClipRect(
    child: SizedBox(
      width: 40,
      height: 60,
      child: Align(
        alignment: Alignment.topLeft,
        child: Text('aaaa aaaa',
            style: TextStyle(color: Colors.white, fontSize: 16)),
      ),
    ),
  ));
  final wrapPara = t.allRenderObjects
      .whereType<RenderParagraph>()
      .firstWhere((p) => p.text.toPlainText() == 'aaaa aaaa');
  final wrapBoxes = wrapPara.getBoxesForSelection(
      const TextSelection(baseOffset: 0, extentOffset: 9));
  final firstLineRight = wrapBoxes.first.right;
  expect(firstLineRight, greaterThan(40.0),
      reason: 'case D does not reproduce: the first line ends at '
          '$firstLineRight, inside the 40 dp clip');
  expect(inkFindings(t, 'selftest', size), isEmpty,
      reason: 'a wrapped line whose trailing space crosses the clip was '
          'reported, which is the advance and not the ink');

  // W2: the control for W1 - the same shape, with the glyphs themselves past
  // the clip - must still be flagged. A rule that silences the advance must not
  // silence a cut.
  await mount(const ClipRect(
    child: SizedBox(
      width: 30,
      height: 40,
      child: Align(
        alignment: Alignment.topLeft,
        child: Text('aaaa',
            style: TextStyle(color: Colors.white, fontSize: 16)),
      ),
    ),
  ));
  expect(inkFindings(t, 'selftest', size), hasLength(1),
      reason: 'the control for the whitespace rule did not fire: a line of '
          'glyphs past its clip must still be a finding');

  // O: the design lane's control, reproduced to the letter: twelve W and a
  // trailing space, 16 px, in a 60x24 box clipped at the top left, maxLines 1,
  // softWrap false. Its instrument reported the selection box's overflow
  // (134.8 dp). The space's advance is part of that box and is not ink, so the
  // number this instrument reports is the same overflow minus that advance -
  // both are measured here, so the case proves the reproduction and the rule.
  const twelve = 'WWWWWWWWWWWW ';
  await mount(const ClipRect(
    child: SizedBox(
      width: 60,
      height: 24,
      child: Align(
        alignment: Alignment.topLeft,
        child: Text(twelve,
            maxLines: 1,
            softWrap: false,
            style: TextStyle(color: Colors.white, fontSize: 16)),
      ),
    ),
  ));
  final oFind = inkFindings(t, 'selftest', size);
  expect(oFind, hasLength(1), reason: 'case O was not flagged: $oFind');
  expect(oFind.single, contains('clipped: yes'), reason: oFind.single);
  final oPara = t.allRenderObjects
      .whereType<RenderParagraph>()
      .firstWhere((p) => p.text.toPlainText() == twelve);
  final oSelection = oPara
      .getBoxesForSelection(const TextSelection(baseOffset: 0, extentOffset: 13))
      .first
      .right;
  final oSpace = oPara
      .getBoxesForSelection(const TextSelection(baseOffset: 12, extentOffset: 13))
      .first
      .toRect()
      .width;
  final oReported = double.parse(
      RegExp(r'right by ([0-9.]+) dp').firstMatch(oFind.single)!.group(1)!);
  // ignore: avoid_print
  print('SELFTEST O: selection overflow '
      '${(oSelection - 60).toStringAsFixed(1)} dp, trailing space '
      '${oSpace.toStringAsFixed(1)} dp, reported $oReported dp');
  expect(oSelection - 60, greaterThan(120),
      reason: 'case O does not reproduce the design lane shape: the selection '
          'box ends at $oSelection in a 60 dp clip');
  expect(oReported, closeTo(oSelection - 60 - oSpace, 0.15),
      reason: 'the reported overflow is not the selection overflow minus the '
          'trailing space advance: reported $oReported, selection '
          '${oSelection - 60}, space $oSpace');

  // P: the design lane's second control, the same label with no ClipRect. Its
  // instrument used the paragraph's own box as the bound and reported the same
  // 134.8 dp with clipped: no. This instrument does not, and the difference is
  // deliberate rather than a miss: a paragraph's own box is not a bound here,
  // because glyph ink hangs a fraction of a dp outside it from font metrics and
  // letterSpacing alone (three such "findings" at 320x640 were the instrument).
  // A spill that large is caught when it leaves the screen, or by the flex
  // overflow detector, or as text on text - not by comparing ink to its own
  // box. The case is kept so the divergence is recorded, not discovered later.
  await mount(const SizedBox(
    width: 60,
    height: 24,
    child: Align(
      alignment: Alignment.topLeft,
      child: Text(twelve,
          maxLines: 1,
          softWrap: false,
          style: TextStyle(color: Colors.white, fontSize: 16)),
    ),
  ));
  final pFind = inkFindings(t, 'selftest', size);
  final pPara = t.allRenderObjects
      .whereType<RenderParagraph>()
      .firstWhere((p) => p.text.toPlainText() == twelve);
  final pSelection = pPara
      .getBoxesForSelection(const TextSelection(baseOffset: 0, extentOffset: 13))
      .first
      .right;
  // ignore: avoid_print
  print('SELFTEST P: selection spills '
      '${(pSelection - 60).toStringAsFixed(1)} dp past its own box, '
      '${pFind.length} findings');
  expect(pSelection - 60, greaterThan(120),
      reason: 'case P does not reproduce: the selection box ends at $pSelection '
          'in a 60 dp box');
  expect(pFind, isEmpty,
      reason: 'an unclipped paragraph inside the screen is not this '
          "instrument's finding - its own box is not a bound - and a case that "
          'reports one here means the rule changed: $pFind');

  // N: the whitespace rule's own control, also the design lane's: 'WWWWW ' in a
  // box exactly the painted width of 'WWWWW'. The selection box carries the
  // space past the edge and the glyphs end on it, so it must be silent - and
  // the case first proves the space really does cross, or it would pass by
  // measuring nothing.
  await mount(const Text('WWWWW',
      maxLines: 1,
      softWrap: false,
      style: TextStyle(color: Colors.white, fontSize: 16)));
  final five = t.allRenderObjects
      .whereType<RenderParagraph>()
      .firstWhere((p) => p.text.toPlainText() == 'WWWWW');
  final fiveWidth = five
      .getBoxesForSelection(const TextSelection(baseOffset: 0, extentOffset: 5))
      .first
      .toRect()
      .width;
  await mount(ClipRect(
    child: SizedBox(
      width: fiveWidth,
      height: 24,
      child: const Align(
        alignment: Alignment.topLeft,
        child: Text('WWWWW ',
            maxLines: 1,
            softWrap: false,
            style: TextStyle(color: Colors.white, fontSize: 16)),
      ),
    ),
  ));
  final nPara = t.allRenderObjects
      .whereType<RenderParagraph>()
      .firstWhere((p) => p.text.toPlainText() == 'WWWWW ');
  final nSelection = nPara
      .getBoxesForSelection(const TextSelection(baseOffset: 0, extentOffset: 6))
      .first
      .right;
  // ignore: avoid_print
  print('SELFTEST N: box ${fiveWidth.toStringAsFixed(1)} dp, selection '
      '${nSelection.toStringAsFixed(1)} dp');
  expect(nSelection, greaterThan(fiveWidth + 1.0),
      reason: 'case N does not reproduce: the selection ends at $nSelection in '
          'a $fiveWidth dp box, so no space crosses the edge');
  expect(inkFindings(t, 'selftest', size), isEmpty,
      reason: 'a trailing space crossing the edge of a box sized to its glyphs '
          'was reported, which is the advance and not the ink');

  // W1: a word that cannot fit its box must be reported as broken - the
  // DISC/OVER case. W2: the same sentence wrapping at its spaces must not be.
  // W3: a Chinese run breaks anywhere by design and must not be. W1 first
  // proves the layout really did use two lines, so it cannot pass by measuring
  // nothing.
  await mount(const SizedBox(
      width: 40,
      child: Text('Wonderful',
          style: TextStyle(color: Colors.white, fontSize: 16))));
  final w1Lines = t.allRenderObjects
      .whereType<RenderParagraph>()
      .firstWhere((p) => p.text.toPlainText() == 'Wonderful')
      .getBoxesForSelection(const TextSelection(baseOffset: 0, extentOffset: 9))
      .length;
  final w1 = wordBreakFindings(t, 'selftest');
  // ignore: avoid_print
  print('SELFTEST W1: "Wonderful" in 40 dp is $w1Lines boxes, ${w1.length} findings');
  expect(w1Lines, greaterThan(1),
      reason: 'case W1 does not reproduce: the word fits on one line');
  expect(w1, hasLength(1), reason: 'a word broken mid-word was not reported: $w1');

  await mount(const SizedBox(
      width: 60,
      child: Text('One two three four',
          style: TextStyle(color: Colors.white, fontSize: 16))));
  final w2 = wordBreakFindings(t, 'selftest');
  expect(w2, isEmpty,
      reason: 'a sentence that wraps at its spaces was reported: $w2');

  await mount(const SizedBox(
      width: 40,
      child: Text('这是一个很长的中文句子需要换行',
          style: TextStyle(color: Colors.white, fontSize: 16))));
  final w3 = wordBreakFindings(t, 'selftest');
  expect(w3, isEmpty, reason: 'CJK breaks anywhere by design: $w3');
}
