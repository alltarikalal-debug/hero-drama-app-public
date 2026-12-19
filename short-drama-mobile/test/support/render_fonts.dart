// The render harness's rules, kept here because this is the file a widget test
// imports first.
//
// 1. NEVER pump inside `t.runAsync`. A settle loop of
//    `await Future.delayed(...); await t.pump(...)` inside runAsync never
//    completes: the suite hangs with no exception and no timeout fires, because
//    the test's own clock is blocked while real time is awaited. Measured
//    2026-12-07 in test/avatar_resolver_test.dart, twice, and it is what kept
//    the zh mount of test/text_column_200_test.dart hanging past 100 s.
// 2. Do not await a decode outside runAsync when the image was captured inside
//    one. `toImage` inside runAsync then `toByteData` outside it stalls the same
//    way. Put the whole capture - toImage, toByteData, the file write - inside
//    one runAsync.
// 3. Loading a service on the test's own clock is fine and is the default:
//    `final c = CharacterService(); await c.ready;` works inside testWidgets
//    without runAsync. Reach for runAsync only for real I/O, never for a
//    provider or a service that only touches SharedPreferences.
// 4. Leave `t.view.physicalSize` alone unless the test needs it: setting it and
//    resetting it in a tear-down hung the same suite in teardown even when the
//    body ran to its last line.
// 5. An `Image.asset` is not painted until it decodes, and the decode needs
//    real time. A capture taken before it lands photographs a flat background
//    and reads exactly like the art being missing from the screen. Measured
//    2026-12-07 on match3: the same 100% screen was 166 KB flat and 435 KB with
//    its background, and only the second was the app. Precache inside
//    `runAsync` and pump a frame before capturing.
//
// A hang in this harness looks like a failing screen and is not one. Check these
// four before blaming the widget.

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:drama_now/theme/typography.dart';
import 'package:google_fonts/google_fonts.dart';

/// Load the faces a render needs, once, for every render test.
///
/// A render with a box glyph in it proves nothing, and the two ways to get one
/// are both silent:
///  - the app's theme asks google_fonts for Inter, which resolves asynchronously
///    on first use, so the first frame of a run can paint before the face is
///    there (that is why a 320 frame could be boxes while the 800 frame in the
///    same run was fine);
///  - the test environment has no faces of its own, so any family nothing
///    registered draws one box per glyph.
/// Turning runtime fetching off makes google_fonts use the family name it was
/// configured with, which is the family loaded below, and makes a missing face
/// fail loudly instead of racing.
Future<void> loadRenderFonts() async {
  GoogleFonts.config.allowRuntimeFetching = false;
  await _load('Inter', const [
    'assets/fonts/Inter-Regular.ttf',
    'assets/fonts/Inter-Light.ttf',
    'assets/fonts/Inter-Medium.ttf',
    'assets/fonts/Inter-SemiBold.ttf',
    'assets/fonts/Inter-Bold.ttf',
    'assets/fonts/Inter-ExtraBold.ttf',
    'assets/fonts/Inter-Black.ttf',
  ]);
  // GoogleFonts names a family per weight ("Inter_regular", "Inter_600", ...)
  // and the app's theme carries those names, so a harness that registers only
  // "Inter" paints every themed string in a substitute face. Measured: with
  // the theme in place "My List" came out 48.76 wide, against 32.18 in Inter
  // and 65.19 in the test box font. Registering the weight names against the
  // same files is what makes the harness paint what the app paints.
  await _load('Inter_regular', const ['assets/fonts/Inter-Regular.ttf']);
  await _load('Inter_light', const ['assets/fonts/Inter-Light.ttf']);
  await _load('Inter_medium', const ['assets/fonts/Inter-Medium.ttf']);
  await _load('Inter_500', const ['assets/fonts/Inter-Medium.ttf']);
  await _load('Inter_600', const ['assets/fonts/Inter-SemiBold.ttf']);
  await _load('Inter_700', const ['assets/fonts/Inter-Bold.ttf']);
  await _load('Inter_800', const ['assets/fonts/Inter-ExtraBold.ttf']);
  await _load('Inter_900', const ['assets/fonts/Inter-Black.ttf']);

  // NOTE: do NOT register the google_fonts weight-family names
  // ("Inter_regular", "Inter_500", ...) here. They were tried on 2026-12-05:
  // they did not clear the notdef boxes in the poster card's meta line, and
  // they broke body-weight text that had been rendering (match3's labels and
  // numbers turned to boxes). One family with every weight in it is what the
  // app itself uses.
  // The display face the app actually ships: Instrument Serif, bundled, and
  // registered under the names google_fonts and the theme ask for. Without it
  // every render measured a substitute face, which is why a bar title that
  // overflows in CI fitted here.
  await _load('InstrumentSerif', const [
    'assets/fonts/InstrumentSerif-Regular.ttf',
    'assets/fonts/InstrumentSerif-Italic.ttf',
  ]);
  await _load('InstrumentSerif_regular', const [
    'assets/fonts/InstrumentSerif-Regular.ttf',
  ]);
  await _load('InstrumentSerif_400', const [
    'assets/fonts/InstrumentSerif-Regular.ttf',
  ]);
  // The bundled Chinese serif the display chain falls to before it reaches a
  // system face, so a zh render shows the glyphs a device shows.
  await _load('NotoSerifSC', const [
    'assets/fonts/NotoSerifSC-Regular.otf',
    'assets/fonts/NotoSerifSC-SemiBold.otf',
  ]);
  await _load('Cinzel', const [
    'assets/fonts/Cinzel-Regular.ttf',
    'assets/fonts/Cinzel-Bold.ttf',
  ]);
  // google_fonts names the family Cinzel_400 / Cinzel_700, not Cinzel, and the
  // harness registered only Cinzel. Every 200% frame therefore painted the app
  // title as solid Ahem boxes: the onboarding title band at 320 zh 200% was
  // 62.58% white with the harness as it was and 12.26% white with the variant
  // registered. A frame with a fake title is not a measurement.
  await _load('Cinzel_400', const ['assets/fonts/Cinzel-Regular.ttf']);
  await _load('Cinzel_700', const ['assets/fonts/Cinzel-Bold.ttf']);
  // The app bundles no CJK face (its fallback list names system faces), so the
  // Chinese frames use a system CJK face as a stand-in, exactly as the audit
  // frames do. Latin and Chinese are both real words, not boxes.
  // The CJK stand-in stays in its own family, never inside Inter. It was put
  // first inside Inter in 24d5476 on the assumption that "the engine picks the
  // first face in the family that has the glyph, so Latin stays Inter". A CJK
  // face has Latin glyphs too, so it claimed regular-weight Latin as well and
  // every body-weight string in every frame painted as a notdef box while
  // w600/w700 (which Inter's own faces served) stayed legible. Loading it
  // under its own name and letting the app's fallback list reach it is what a
  // phone does with its own CJK face.
  // The stand-in is bundled, not read from a system path. It used to come from
  // /usr/share/fonts/truetype/droid/, which a CI runner does not have, so two
  // whole files died in setUpAll with a PathNotFoundException before a single
  // test ran. Skipping the test when the font is missing would have been worse:
  // a check that skips itself in CI is a check that cannot fail. The subset in
  // test/fixtures carries every CJK character the app's own strings use (1217
  // of them, 176 KB), so the frames render real words on any runner.
  // Registered under the first name in AppType.fallback: a style that carries
  // the chain resolves to this face, and a style that does not shows its
  // boxes. A name the list no longer contains would make every zh case pass
  // for the wrong reason.
  await _load(AppType.fallback.first,
      const ['test/fixtures/fonts/CjkTestSubset.ttf']);
  // Material icons are a font too: without it every Icon paints as a box, and
  // an icon box is a golden mismatch rather than an obvious error. The path is
  // derived from the running SDK instead of naming one machine's home
  // directory, because the CI runner has Flutter somewhere else.
  final icons = _sdkFile('bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (icons != null) await _load('MaterialIcons', [icons]);
}

/// A file inside the Flutter SDK that is running these tests, or null.
///
/// Walks up from the test process's own executable until it finds a directory
/// that holds [relative], so the lookup works wherever the SDK is installed.
String? _sdkFile(String relative) {
  var dir = File(Platform.resolvedExecutable).parent;
  for (var i = 0; i < 8; i++) {
    final candidate = File('${dir.path}/$relative');
    if (candidate.existsSync()) return candidate.path;
    if (dir.parent.path == dir.path) break;
    dir = dir.parent;
  }
  return null;
}

Future<void> _load(String family, List<String> paths) async {
  final loader = FontLoader(family);
  for (final p in paths) {
    final bytes = File(p).readAsBytesSync();
    loader.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await loader.load();
  // Registering a face lands as a system-fonts-changed message on the platform
  // channel, and the frame callback it schedules can arrive after the test's
  // tree is disposed - which the binding reports as "an animation is still
  // running" and fails an otherwise green test. Draining the queue here, in
  // setUpAll where there is no tree, keeps that out of the tests.
  await Future<void>.delayed(const Duration(milliseconds: 20));
}
