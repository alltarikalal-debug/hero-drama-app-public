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
  const cjk = '/usr/share/fonts/truetype/droid/DroidSansFallbackFull.ttf';
  await _load('Noto Sans SC', const [cjk]);
  // Material icons are a font too: without it every Icon paints as a box.
  const icons =
      '/home/sandbox/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
  if (File(icons).existsSync()) await _load('MaterialIcons', const [icons]);
}

Future<void> _load(String family, List<String> paths) async {
  final loader = FontLoader(family);
  for (final p in paths) {
    final bytes = File(p).readAsBytesSync();
    loader.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await loader.load();
}
