import 'dart:io';
import 'dart:ui' as ui;

import 'package:drama_now/core/app_knobs.dart';
import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/widgets/bubble_keepout.dart';
import 'package:drama_now/widgets/bubble_layer.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// Audit item 8: a poster bubble resting over Home's Missions card and over
/// Profile's achievement rows.
///
/// These scenes are shaped like those two screens, not rendered from them: the
/// screens' own renderer is the audit's. What is measured is the placement
/// rule - where a bubble can come to rest when a screen reserves a home for it
/// and what happens when a screen reserves none.
SeriesModel _s(String id) => SeriesModel(
    id: id, slug: id, title: 'Title $id', coverImageUrl: 'https://x.test/a.jpg');

// Home at 320x568: a banner the screen reserves as the bubble's home, then the
// Missions card and the genre chip row below it, at the band the audit's
// frames put them in.
const _banner = Rect.fromLTWH(0, 100, 320, 140);
const _missions = Rect.fromLTWH(12, 250, 296, 80);
const _chips = Rect.fromLTWH(12, 340, 296, 40);

Widget _homeShape(GlobalKey<State<BubbleLayer>> key) => MaterialApp(
      home: RepaintBoundary(
        key: _shotKey,
        child: Stack(children: [
        Positioned.fromRect(
            rect: _banner, child: BubbleLandingSlot(child: Container(color: const Color(0xFF223344)))),
        Positioned.fromRect(
            rect: _missions,
            child: BubbleKeepOutZone(
                child: ColoredBox(color: const Color(0xFF2A2A32)))),
        Positioned.fromRect(
            rect: _chips,
            child: BubbleKeepOutZone(
                child: ColoredBox(color: const Color(0xFF3A3A46)))),
        BubbleLayer(
            key: key, checkEvery: const Duration(hours: 1), spawnPercent: 100),
      ]),
      ),
    );

Widget _profileShape(GlobalKey<State<BubbleLayer>> key) => MaterialApp(
      home: Stack(children: [
        // Profile reserves no home for a bubble: dense rows of text and taps.
        Positioned.fromRect(
            rect: _missions,
            child: BubbleKeepOutZone(
                child: ColoredBox(color: const Color(0xFF2A2A32)))),
        Positioned.fromRect(
            rect: _chips,
            child: BubbleKeepOutZone(
                child: ColoredBox(color: const Color(0xFF3A3A46)))),
        BubbleLayer(
            key: key, checkEvery: const Duration(hours: 1), spawnPercent: 100),
      ]),
    );

final _shotKey = GlobalKey();

Future<void> _png(WidgetTester t, String name) async {
  await t.runAsync(() async {
    final b = _shotKey.currentContext?.findRenderObject();
    if (b is! RenderRepaintBoundary) return;
    final img = await b.toImage(pixelRatio: 1);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    Directory('/tmp/shots').createSync(recursive: true);
    File('/tmp/shots/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  });
}

void main() {
  setUp(() {
    BubbleKeepOut.clear();
    BubbleLayer.refusedNoSpot = 0;
    BubbleLayer.lastRefusalReason = '';
    BubbleLayer.catalogueOverride = () async => [_s('s1')];
    BubbleLayer.claimOverride = () async => (coins: 0, balance: 0);
  });

  tearDown(() {
    BubbleKeepOut.clear();
    BubbleLayer.catalogueOverride = null;
    BubbleLayer.claimOverride = null;
    BubbleLayer.openOverride = null;
    AppKnobs.bubbleQaPinned = false;
  });

  Future<Rect?> land(WidgetTester t, GlobalKey<State<BubbleLayer>> key) async {
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pump(); // lay out at the new size before asking for a spot
    final started = await (key.currentState as dynamic).spawn(force: true);
    await t.pump();
    if (!started) return null;
    // Past the 1.8s fall, so the bubble is at rest.
    await t.pump(const Duration(seconds: 2));
    return t.getRect(find.byKey(const ValueKey('bubble-s1')));
  }

  testWidgets('a bubble on a Home-shaped screen rests clear of the Missions card',
      (t) async {
    final key = GlobalKey<State<BubbleLayer>>();
    await t.pumpWidget(_homeShape(key));
    await t.pump();
    final r = await land(t, key);
    // ignore: avoid_print
    print('AUDIT8 diag reason=${BubbleLayer.lastRefusalReason} '
        'refused=${BubbleLayer.refusedNoSpot} slots=${BubbleKeepOut.slots} '
        'size=${t.view.physicalSize}');
    expect(r, isNotNull, reason: 'the banner is a home, so a bubble must land');
    expect(BubbleLayer.refusedNoSpot, 0, reason: 'a reserved home is never refused');
    expect(r!.overlaps(_missions), isFalse,
        reason: 'resting rect $r covers the Missions card $_missions');
    expect(r.overlaps(_chips), isFalse,
        reason: 'resting rect $r covers the chip row $_chips');
    // ignore: avoid_print
    print('AUDIT8 home rest=$r missions=$_missions');
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a bubble on a Profile-shaped screen never lands at all', (t) async {
    final key = GlobalKey<State<BubbleLayer>>();
    await t.pumpWidget(_profileShape(key));
    await t.pump();
    final r = await land(t, key);
    expect(r, isNull, reason: 'Profile reserves no home, so nothing may be drawn');
    expect(find.byKey(const ValueKey('bubble-s1')), findsNothing);
    expect(BubbleLayer.refusedNoSpot, 1);
    expect(BubbleLayer.lastRefusalReason, 'skip_no_free_spot');
    // ignore: avoid_print
    print('AUDIT8 profile refused=${BubbleLayer.refusedNoSpot} '
        'reason=${BubbleLayer.lastRefusalReason}');
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('the QA pin shows the spot the app would use, not 45% of the height',
      (t) async {
    AppKnobs.bubbleQaPinned = true;
    final key = GlobalKey<State<BubbleLayer>>();
    await t.pumpWidget(_homeShape(key));
    await t.pump();
    final r = await land(t, key);
    expect(r, isNotNull);
    expect(r!.overlaps(_missions), isFalse,
        reason: 'pinned rect $r covers the Missions card $_missions');
    expect(r.overlaps(_chips), isFalse,
        reason: 'pinned rect $r covers the chip row $_chips');
    // ignore: avoid_print
    print('AUDIT8 pinned rest=$r');
    await _png(t, 'audit8_pinned_320');
    await t.pumpWidget(const SizedBox());
  });
}
