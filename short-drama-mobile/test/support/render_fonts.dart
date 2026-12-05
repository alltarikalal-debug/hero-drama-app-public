import 'dart:io';

import 'package:flutter/services.dart';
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
/// Two things this file exists to stop, both learned the expensive way:
///
/// 1. A frame rendered before google_fonts resolves is not evidence about the
///    screen. It paints one notdef box per glyph, and notdef boxes are wider
///    than real glyphs, so the layout it shows is not the layout the user gets.
///    On 2026-12-05 a "74px overflow" on the character chooser at 100% was
///    entirely this: the same tree, warmed up first, has no overflow at all.
///    Burn one throwaway render before measuring anything.
/// 2. Android ships no country-flag glyphs (Noto Color Emoji has none), so a
///    regional-indicator pair paints as two letter boxes on every Android
///    phone. A flag in a test frame is therefore not a harness gap: the
///    harness is showing what the device shows. The Arena interpolated a flag
///    into four strings until 2026-12-05; it now shows the country name alone.
/// 3. A frame taken right after a drag can be an empty screen: the Arena's
///    cards reveal on a stagger that runs about 1.5s, so a shot pumped 400ms
///    after the scroll photographs them at opacity 0. Pump two seconds after
///    a drag before you believe what the frame shows, and check that the
///    scrolled file differs from the top one before sending either.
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
  // NOTE: do NOT register the google_fonts weight-family names
  // ("Inter_regular", "Inter_500", ...) here. They were tried on 2026-12-05:
  // they did not clear the notdef boxes in the poster card's meta line, and
  // they broke body-weight text that had been rendering (match3's labels and
  // numbers turned to boxes). One family with every weight in it is what the
  // app itself uses.
  await _load('Cinzel', const [
    'assets/fonts/Cinzel-Regular.ttf',
    'assets/fonts/Cinzel-Bold.ttf',
  ]);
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
  await _load('Noto Sans SC', const ['test/fixtures/fonts/CjkTestSubset.ttf']);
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
}
