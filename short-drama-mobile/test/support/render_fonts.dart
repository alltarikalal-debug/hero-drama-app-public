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
  const cjkPath = '/usr/share/fonts/truetype/droid/DroidSansFallbackFull.ttf';
  await _load('Inter', const [
    cjkPath,
    'assets/fonts/Inter-Regular.ttf',
    'assets/fonts/Inter-Light.ttf',
    'assets/fonts/Inter-Medium.ttf',
    'assets/fonts/Inter-SemiBold.ttf',
    'assets/fonts/Inter-Bold.ttf',
    'assets/fonts/Inter-ExtraBold.ttf',
    'assets/fonts/Inter-Black.ttf',
  ]);
  // google_fonts names each face after its weight ("Inter_regular",
  // "Inter_500", ...). Those names are what the app's text styles actually
  // carry, so they have to resolve too - an unresolvable primary family makes
  // the engine ignore the fallback list and paint notdef.
  await _load('Inter_regular', const ['assets/fonts/Inter-Regular.ttf']);
  await _load('Inter_500', const ['assets/fonts/Inter-Medium.ttf']);
  await _load('Inter_600', const ['assets/fonts/Inter-SemiBold.ttf']);
  await _load('Inter_700', const ['assets/fonts/Inter-Bold.ttf']);
  await _load('Cinzel', const [
    'assets/fonts/Cinzel-Regular.ttf',
    'assets/fonts/Cinzel-Bold.ttf',
  ]);
  // The app bundles no CJK face (its fallback list names system faces), so the
  // Chinese frames use a system CJK face as a stand-in, exactly as the audit
  // frames do. Latin and Chinese are both real words, not boxes.
  // The CJK stand-in goes into the Inter family as well, in the same load: a
  // second load of the same family replaces the first, so it has to be one
  // list. The engine picks the first face in the family that has the glyph, so
  // Latin stays Inter and a Chinese character falls through to this one, which
  // is what a phone does with its own CJK face.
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
