import 'package:flutter/material.dart';

import '../../../../theme/typography.dart';

/// One parsed WebVTT cue.
class CaptionCue {
  final Duration start;
  final Duration end;
  final String text;

  const CaptionCue(
      {required this.start, required this.end, required this.text});

  bool contains(Duration position) => position >= start && position < end;
}

/// Minimal pure-Dart WebVTT parser.
///
/// Tolerates `HH:MM:SS.mmm` and `MM:SS.mmm` timestamps, cue identifiers,
/// NOTE/STYLE blocks and multi-line cue text (tags stripped).
List<CaptionCue> parseWebVtt(String source) {
  final cues = <CaptionCue>[];
  final lines =
      source.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n');
  var i = 0;
  while (i < lines.length) {
    final line = lines[i].trim();
    if (!line.contains('-->')) {
      i++;
      continue;
    }
    final parts = line.split('-->');
    if (parts.length < 2) {
      i++;
      continue;
    }
    final start = _parseTimestamp(parts[0].trim());
    final endToken = parts[1].trim().split(RegExp(r'\s+')).first;
    final end = _parseTimestamp(endToken);
    i++;
    final textLines = <String>[];
    while (i < lines.length && lines[i].trim().isNotEmpty) {
      textLines.add(lines[i].trim());
      i++;
    }
    if (start != null && end != null && textLines.isNotEmpty) {
      final text =
          textLines.join('\n').replaceAll(RegExp(r'<[^>]*>'), '').trim();
      if (text.isNotEmpty) {
        cues.add(CaptionCue(start: start, end: end, text: text));
      }
    }
  }
  return cues;
}

Duration? _parseTimestamp(String raw) {
  final match = RegExp(r'^(?:(\d+):)?(\d{1,2}):(\d{2})(?:[.,](\d{1,3}))?$')
      .firstMatch(raw.trim());
  if (match == null) return null;
  final hours = int.tryParse(match.group(1) ?? '0') ?? 0;
  final minutes = int.tryParse(match.group(2) ?? '0') ?? 0;
  final seconds = int.tryParse(match.group(3) ?? '0') ?? 0;
  var ms = int.tryParse(match.group(4) ?? '0') ?? 0;
  final frac = match.group(4);
  if (frac != null && frac.length == 1) ms *= 100;
  if (frac != null && frac.length == 2) ms *= 10;
  return Duration(
      hours: hours, minutes: minutes, seconds: seconds, milliseconds: ms);
}

/// Returns the cue text active at [position], or null.
String? activeCaptionText(List<CaptionCue> cues, Duration position) {
  for (final cue in cues) {
    if (cue.contains(position)) return cue.text;
  }
  return null;
}

/// True when [text] contains Arabic-script letters (Arabic, Persian, Urdu).
bool isArabicScript(String text) => RegExp(r'[\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF\uFB50-\uFDFF\uFE70-\uFEFF]').hasMatch(text);

/// Bottom overlay pill rendering the active caption cue. Arabic cues are set
/// explicitly right-to-left in the bundled Noto Naskh Arabic font, and long
/// cues wrap inside the pill instead of clipping.
class CaptionOverlay extends StatelessWidget {
  const CaptionOverlay({
    super.key,
    required this.text,
    required this.fontSize,
    this.background = false,
    this.pillKey,
    this.bottomInset,
  });

  final String text;
  final double fontSize;

  /// The dark pill behind the cue. He asked for this as an option, so it is one:
  /// with the background off the text is drawn bare, and a shadow keeps it
  /// readable over a bright frame instead of letting white-on-white disappear.
  final bool background;

  /// Key on the pill itself (not on the overlay, which fills the stack). The
  /// player measures it to keep the Skip Intro button clear of the caption
  /// band: the pill's height depends on the font size, the text scale, the
  /// night-mode caption scale and how many lines the cue wraps to, so no
  /// constant can be right at every combination.
  final Key? pillKey;

  /// Where the cue's bottom edge sits, in logical pixels from the bottom of the
  /// player. Null keeps the band exactly where it has always been (96 px), so a
  /// series with a clean frame lays out byte for byte as it does today. A
  /// series with dialogue burned into the picture passes a raised value, and
  /// the cue clears the burned strip instead of covering it.
  final double? bottomInset;

  @override
  Widget build(BuildContext context) {
    final rtl = isArabicScript(text);
    // The right inset clears the action rail (Like, Comment, Share, Next...),
    // and the rail's labels grow with the text scale: at 200% "Settings" and
    // "Next" are twice as wide as at 100%, so a fixed 84 px inset let the
    // caption pill run under them. The inset follows the scale, capped at 1.6
    // so the caption is never squeezed into a column.
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.6);
    final railInset = 84.0 * scale;
    return IgnorePointer(
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: EdgeInsets.only(
              bottom: bottomInset ?? 96, left: 16, right: railInset),
          child: Container(
            key: pillKey,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: background ? Colors.black.withValues(alpha: 0.65) : null,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              text,
              textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
              textAlign: TextAlign.center,
              softWrap: true,
              style: TextStyle(
                color: Colors.white,
                fontSize: fontSize,
                // No box: an outline plus a soft glow, which is what keeps
                // white text readable over a bright frame without a panel.
                // The outline is four small offsets rather than a painted
                // stroke so the glyphs stay one Text (the tests and the
                // caption parser both read one), and the offsets are kept
                // small with a soft blur on purpose: Arabic is joined, and a
                // tight, hard shadow fills the counters and smears the joins.
                shadows: background
                    ? null
                    : [
                        Shadow(
                            offset: Offset(-1.1, -1.1),
                            blurRadius: 3,
                            color: Colors.black.withValues(alpha: 0.92)),
                        Shadow(
                            offset: Offset(1.1, -1.1),
                            blurRadius: 3,
                            color: Colors.black.withValues(alpha: 0.92)),
                        Shadow(
                            offset: Offset(-1.1, 1.1),
                            blurRadius: 3,
                            color: Colors.black.withValues(alpha: 0.92)),
                        Shadow(
                            offset: Offset(1.1, 1.1),
                            blurRadius: 3,
                            color: Colors.black.withValues(alpha: 0.92)),
                        Shadow(
                            offset: Offset(0, 1.4),
                            blurRadius: 10,
                            color: Colors.black.withValues(alpha: 0.85)),
                      ],
                height: rtl ? 1.6 : 1.3,
                fontWeight: FontWeight.w600,
                fontFamily: rtl ? 'NotoNaskhArabic' : null,
                // The app's own fallback chain, CJK first: a Chinese caption
                // must not depend on whatever the device happens to ship.
                fontFamilyFallback: AppType.fallback,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
