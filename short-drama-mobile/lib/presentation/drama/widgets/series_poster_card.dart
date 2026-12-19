import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../../core/app_export.dart';
import '../../../core/genre_names.dart';
import '../../../l10n/app_localizations.dart';
import '../../../models/drama/series_model.dart';
import '../../../widgets/tile_image.dart';
import '../../../widgets/press_tilt.dart';
import 'char_recommend.dart';
import 'drama_section.dart';
import 'lang_flags.dart';
import 'poster_marks.dart';
import 'series_badge.dart';
import 'series_meta_label.dart';

/// Portrait poster tile for a series: cover + badge + view count + title/meta.
class SeriesPosterCard extends StatelessWidget {
  /// Fixed dp insets for the badge column. A .w inset on a fixed-width card
  /// doubles at 800 and squeezes the text out of it.
  static const double _pad = 6;
  static const double _padTight = 4;

  const SeriesPosterCard({
    super.key,
    required this.series,
    this.onTap,
    this.width,
    this.showMeta = true,
    this.showGenre = true,
  });

  final SeriesModel series;
  final VoidCallback? onTap;
  final double? width;
  final bool showMeta;

  /// Whether the meta line carries the genre. Off only on a genre listing,
  /// where every card would repeat the screen's own title: on 狼人 forty cards
  /// each said 狼人, which is the one line on a card that carries no
  /// information there. Everywhere else the genre stays.
  final bool showGenre;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        isDark ? AppTheme.textPrimaryDark : AppTheme.textPrimaryLight;
    final w = width ?? posterCardWidth(context);
    final imgH = w * 4 / 3;
    final badge = primaryBadgeFor(series);

    return GestureDetector(
      onTap: onTap,
      onLongPress: () => showCharacterRecommendation(context),
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: w,
        child: LayoutBuilder(
          builder: (context, cell) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // A bounded cell (a grid or a list row) lets the poster give up
              // height so the title block can grow with the system font: with a
              // fixed poster the card overflowed its cell by 46 px at 200%. An
              // unbounded cell (a Wrap) keeps the 4:3 poster.
              _maybeFlex(
                cell.hasBoundedHeight,
                PressTilt(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                      width: w,
                      height: cell.hasBoundedHeight ? null : imgH,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          TileImage(
                            imageUrl: series.posterUrl,
                            style: TileImageStyle.cover,
                            borderRadius: 12,
                            fallbackIcon: Icons.movie_rounded,
                            isDark: isDark,
                          ),
                          // bottom gradient for the view-count chip
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: Container(
                              height: imgH * 0.4,
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.bottomCenter,
                                  end: Alignment.topCenter,
                                  colors: [Colors.black54, Colors.transparent],
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                              top: _pad,
                              left: _pad,
                              child: PosterLogo(
                                  size: (w * 0.2).clamp(20.0, 34.0))),
                          if (badge != null)
                            Positioned(
                                top: _pad + (w * 0.2).clamp(20.0, 34.0) + 4,
                                left: _pad,
                                child: SeriesBadge(kind: badge)),
                          Positioned(
                              right: _pad,
                              bottom: _padTight,
                              child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    CountryFlagChip(code: series.country),
                                    if (series.country != null &&
                                        series.totalEpisodes > 0)
                                      const SizedBox(height: 3),
                                    EpisodeCountChip(
                                        count: series.totalEpisodes),
                                  ])),
                          if (series.dubLanguages.isNotEmpty)
                            Positioned(
                              top: _pad,
                              right: _pad,
                              child: LangFlags(
                                  codes: series.dubLanguages, fontSize: 11),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              // Gaps are dp, not screen fractions: .h made the space under the
              // poster grow with the device while the card stayed 150 dp wide,
              // which is what pushed the text out of the card at 800.
              const SizedBox(height: 8),
              // The title's size comes from the box the title is actually
              // given - not from the screen and not from the poster's width.
              // With .sp the font grew with the device while the box stayed
              // put, so a wider card showed LESS of the same title: "Revenge
              // Is..." at 320, "Revenge..." at 412. Tying the size to the box
              // keeps the characters per line constant at every width, and the
              // clamp still bounds it.
              LayoutBuilder(
                builder: (context, box) {
                  // When the reader has turned text up, the card grows a line
                  // rather than dropping a word. At 200% on a narrow card two
                  // lines gave "The / CEO's ..." where 100% gave "The CEO's /
                  // Revenge Is..." - the setting asks for bigger text, not for
                  // less of the title.
                  final scale = MediaQuery.textScalerOf(context).scale(1.0);
                  final wantLines = scale >= 1.75 ? 3 : 2;
                  // Merged onto the ambient style, not built from scratch:
                  // fitTitle measures with this exact TextStyle, and a style
                  // without the family would be measured in the test font
                  // (one square per glyph) while the card paints Inter.
                  final style = DefaultTextStyle.of(context).style.merge(
                    TextStyle(
                      color: textColor,
                      fontSize: (box.maxWidth * 0.078).clamp(11.5, 16.0),
                      fontWeight: FontWeight.w600,
                      height: 1.2,
                    ),
                  );
                  // The ellipsis is placed here rather than left to the text
                  // engine, which keeps the space that ended the last word and
                  // paints it before the dots: "Very Long ..." reads as broken
                  // on a card this size. The full title stays in Semantics, so
                  // a screen reader still gets all of it.
                  // No Latin word breaks in the middle (Main, Dec 9): the title
                  // fills its lines with whole words, and the one word that
                  // cannot fit a line of its own is cut with a visible ellipsis
                  // instead of being split. fitTitle owns that rule.
                  final lines = wantLines;
                  final shown = fitTitle(
                    series.title,
                    style: style,
                    maxWidth: box.maxWidth,
                    maxLines: lines,
                    scaler: MediaQuery.textScalerOf(context),
                  );
                  return Semantics(
                    label: series.title,
                    excludeSemantics: true,
                    child: Text(
                      shown,
                      key: posterTitleKey,
                      maxLines: lines,
                      overflow: TextOverflow.ellipsis,
                      style: style,
                    ),
                  );
                },
              ),
              if (showMeta) ...[
                const SizedBox(height: 4),
                LayoutBuilder(
                  builder: (context, box) {
                    // A status word is never cut. The size starts at the
                    // screen-based value and shrinks only as far as the longest
                    // single word needs to fit the box (a word cannot wrap, it
                    // can only be broken or ellipsised). Several-word labels
                    // wrap to a second line instead of truncating.
                    // The label as atoms joined by separators: genre parts
                    // ("CEO / Billionaire" is two) then the episode count.
                    final zhUi =
                        Localizations.maybeLocaleOf(context)?.languageCode == 'zh';
                    final atoms = <String>[];
                    final seps = <String>[];
                    // The genre is the catalogue's, said in the language the
                    // screen is drawing: the payload carries the Chinese twin of
                    // the genre it names, so a card under a Chinese chip row
                    // reads 复仇 rather than "Revenge". The English screen and a
                    // genre the catalogue has not translated both get the name
                    // it sent, unchanged.
                    final genre = genreLabelFrom(
                        name: series.genreName,
                        nameZh: series.genreNameZh,
                        zh: zhUi);
                    if (series.metaLineIn(zhUi).isNotEmpty) {
                      if (showGenre && genre.isNotEmpty) {
                        for (final g in genre.split(' / ')) {
                          if (atoms.isNotEmpty) seps.add(' / ');
                          atoms.add(g);
                        }
                      }
                      if (series.totalEpisodes > 0) {
                        if (atoms.isNotEmpty) seps.add(' \u00B7 ');
                        atoms.add(seriesEpisodesLabel(
                            AppLocalizations.of(context) ??
                                lookupAppLocalizations(const Locale('en')),
                            series));
                      }
                    } else {
                      atoms.add(seriesEpisodesLabel(
                          AppLocalizations.of(context) ??
                              lookupAppLocalizations(const Locale('en')),
                          series));
                    }
                    final base = (9.sp).clamp(7.5, 10.0);
                    final ambient = DefaultTextStyle.of(context).style;
                    final scaler = MediaQuery.textScalerOf(context);
                    final size = fitMetaSize(atoms.join(' '),
                        base: base,
                        floor: 7.5,
                        maxWidth: box.maxWidth,
                        ambient: ambient,
                        scaler: scaler);
                    final text = wrapMeta(atoms, seps,
                        style: ambient.copyWith(fontSize: size),
                        scaler: scaler,
                        maxWidth: box.maxWidth - 1);
                    return Text(
                      text,
                      key: posterMetaKey,
                      // Like the title, the card grows a line or two at large
                      // text rather than cutting the label.
                      maxLines: scaler.scale(1.0) >= 1.75 ? 4 : 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: textColor.withValues(alpha: 0.55),
                        fontSize: size,
                      ),
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// Flexible only where the height is bounded: a Flexible in an unbounded
  /// Column throws, and the card is used inside Wraps as well as grids.
  static Widget _maybeFlex(bool bounded, Widget child) =>
      bounded ? Flexible(fit: FlexFit.loose, child: child) : child;
}

/// Identifies the title paragraph, so a test can read exactly what is painted
/// instead of re-deriving it.
const posterTitleKey = ValueKey<String>('poster-title');

/// [full] laid out at word boundaries for at most [maxLines] lines of
/// [maxWidth], ending in an ellipsis when it does not all fit.
///
/// The rule (Main, Dec 9 2026): never break a word. Lines fill with whole
/// words, and the only word ever shortened is one that cannot fit a line of
/// its own - "Forsaken" in a 96 dp card at 200% has no boundary to wrap at.
/// That word is cut with a visible ellipsis on the line it lands on, never
/// split across two lines. Everything the title can say, it still says: a
/// title whose words fit keeps them, which is why "The CEO's Reven..." is
/// worth more to a reader than "The C...".
///
/// The string returned is what the card shows. The Text wraps it at the same
/// spaces, so the lines a reader sees are the lines measured here.
///
/// The ellipsis is added here rather than left to the text engine, which keeps
/// the space that ended the last word and paints it before the dots: "Very
/// Long ..." reads as broken on a card this size.
String fitTitle(
  String full, {
  required TextStyle style,
  required double maxWidth,
  required int maxLines,
  required TextScaler scaler,
}) {
  double widthOf(String t) {
    final p = TextPainter(
      text: TextSpan(text: t, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      textScaler: scaler,
    )..layout();
    final w = p.width;
    p.dispose();
    return w;
  }

  /// The longest prefix of [text] that fits [maxWidth] with the dots after it.
  String cut(String text) {
    var lo = 0;
    var hi = text.length;
    while (lo < hi) {
      final mid = (lo + hi + 1) ~/ 2;
      if (widthOf('${text.substring(0, mid).trimRight()}\u2026') <= maxWidth) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    return '${text.substring(0, lo).trimRight()}\u2026';
  }

  final words = full.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return full;

  final lines = <String>[];
  var line = '';
  for (var i = 0; i < words.length; i++) {
    final word = words[i];
    if (line.isEmpty) {
      if (widthOf(word) > maxWidth) {
        // A word that cannot fit a line of its own: cut it, and the title ends.
        line = cut(word);
        break;
      }
      line = word;
      continue;
    }
    if (widthOf('$line $word') <= maxWidth) {
      line = '$line $word';
      continue;
    }
    // This word opens the next line.
    lines.add(line);
    line = '';
    if (lines.length == maxLines) {
      // Every line is spent. The last one takes as much of the rest as fits,
      // which is where the old character-level cut landed.
      final last = lines.removeLast();
      lines.add(cut('$last ${words.sublist(i).join(' ')}'));
      break;
    }
    i--;
  }
  if (line.isNotEmpty) lines.add(line);
  return lines.join(' ');
}

/// Identifies the meta line, so a test can measure it.
const posterMetaKey = ValueKey<String>('poster-meta');

/// The largest size, from [base] down to [floor], at which the longest single
/// word of [label] fits [maxWidth] on one line.
double fitMetaSize(
  String label, {
  required double base,
  required double floor,
  required double maxWidth,
  required TextStyle ambient,
  required TextScaler scaler,
}) {
  final words = label.split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
  var widest = 0.0;
  for (final w in words) {
    final p = TextPainter(
      text: TextSpan(text: w, style: ambient.copyWith(fontSize: base)),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    if (p.width > widest) widest = p.width;
  }
  if (widest <= maxWidth - 1 || widest == 0) return base;
  return (base * (maxWidth - 1) / widest).clamp(floor, base);
}

/// Lays [atoms] out on lines of at most [maxWidth], joined by the matching
/// entry of [seps] inside a line. A separator is dropped at a line break, so
/// it never opens or closes a line: "CEO / Billionaire . 120 EP" wraps to
/// "CEO", "Billionaire", "120 EP", never to "CEO /", "Billionaire", ". 120 EP".
String wrapMeta(
  List<String> atoms,
  List<String> seps, {
  required TextStyle style,
  required TextScaler scaler,
  required double maxWidth,
}) {
  double width(String t) => (TextPainter(
        text: TextSpan(text: t, style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout())
          .width;
  final lines = <String>[];
  var line = '';
  for (var i = 0; i < atoms.length; i++) {
    if (line.isEmpty) {
      line = atoms[i];
    } else if (width('$line${seps[i - 1]}${atoms[i]}') <= maxWidth) {
      line = '$line${seps[i - 1]}${atoms[i]}';
    } else {
      lines.add(line);
      line = atoms[i];
    }
  }
  if (line.isNotEmpty) lines.add(line);
  return lines.join('\n');
}
