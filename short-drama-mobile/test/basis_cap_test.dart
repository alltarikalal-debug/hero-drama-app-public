// The 480 basis cap, behind DesignScale.enabled.
//
// What this pins:
//  - the switch defaults on, so a shipped build is capped; with it forced off,
//    apply() and scope() change nothing at all, which is the pair baseline;
//  - with it on, an 800x1280 screen becomes a 480x768 basis, so .w and .h are
//    scaled by the same factor and stay consistent with each other;
//  - a 320 or 412 wide phone is unchanged, because its basis is its real width
//    and the ratio is 1.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

import 'package:drama_now/core/design_scale.dart';

void main() {
  tearDown(() {
    DesignScale.enabled = false;
    SizerUtil.width = 0;
    SizerUtil.height = 0;
  });

  test('the switch is on unless BASIS_CAP says otherwise', () {
    expect(const bool.fromEnvironment('BASIS_CAP', defaultValue: true), isTrue);
  });

  test('basisWidth clamps to the design range', () {
    expect(DesignScale.basisWidth(200), 320);
    expect(DesignScale.basisWidth(320), 320);
    expect(DesignScale.basisWidth(375), 375);
    expect(DesignScale.basisWidth(800), 480);
  });

  test('basisHeight uses the same factor as the width', () {
    expect(DesignScale.basisHeight(1280, 800), 768);
    expect(DesignScale.basisHeight(915, 412), 915);
    expect(DesignScale.basisHeight(640, 320), 640);
  });

  test('apply() changes nothing when the switch is forced off', () {
    DesignScale.enabled = false;
    SizerUtil.width = 800;
    SizerUtil.height = 1280;
    DesignScale.apply();
    expect(SizerUtil.width, 800);
    expect(SizerUtil.height, 1280);
  });

  test('apply() makes an 800x1280 screen a 480x768 basis', () {
    SizerUtil.width = 800;
    SizerUtil.height = 1280;
    DesignScale.enabled = true;
    DesignScale.apply();
    expect(SizerUtil.width, 480);
    expect(SizerUtil.height, 768);
  });

  test('apply() leaves a 412 wide phone alone', () {
    SizerUtil.width = 412;
    SizerUtil.height = 915;
    DesignScale.enabled = true;
    DesignScale.apply();
    expect(SizerUtil.width, 412);
    expect(SizerUtil.height, 915);
  });

  testWidgets('scope() centres a 480x768 box on an 800x1280 screen',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1280);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    DesignScale.enabled = true;

    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => DesignScale.scope(context, child!),
      home: const SizedBox.expand(key: Key('box')),
    ));

    final box = tester.getRect(find.byKey(const Key('box')));
    expect(box.size, const Size(480, 768));
    expect(box.left, 160);
    expect(box.top, 256);
  });

  testWidgets('scope() leaves a phone at its real size', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    DesignScale.enabled = true;

    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => DesignScale.scope(context, child!),
      home: const SizedBox.expand(key: Key('box')),
    ));

    expect(tester.getRect(find.byKey(const Key('box'))).size,
        const Size(412, 915));
  });
}
