import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sizer/sizer.dart';

import '../../../core/app_export.dart';
import '../../../core/genre_names.dart';
import '../../../theme/typography.dart';
import '../../../l10n/app_localizations.dart';
import '../../../providers/drama/drama_providers.dart';

/// Horizontal genre filter chips (All + every genre from the server/library).
///
/// This is the Discover filter row, not the pill grid: these are Material
/// [ChoiceChip]s in one scrolling line, while [GenreChip] is a gradient pill
/// that hugs its label inside a Wrap. They are deliberately separate widgets.
class GenreFilterChips extends ConsumerWidget {
  const GenreFilterChips({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final genres = ref.watch(dramaGenresProvider).asData?.value ?? const [];
    final sel = ref.watch(discoverGenreChipProvider);
    if (genres.isEmpty) return const SizedBox.shrink();
    // Contrast floor: an explicit label style. Without it the label colour came
    // from the theme default and measured 2.4:1 on the chip fill.
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final chipLabel = TextStyle(
      color: isDark ? AppTheme.textSecondaryDark : AppTheme.textSecondaryLight,
      fontSize: 11.sp,
      fontWeight: FontWeight.w600,
      // The label is Chinese under the zh locale and this style is built from
      // scratch, so it has to name the CJK faces itself: a bare TextStyle here
      // lost them and painted 全部 as two bars.
      fontFamilyFallback: AppType.fallback,
    );
    final chipLabelSelected = TextStyle(
      color: isDark ? AppTheme.textPrimaryDark : AppTheme.textPrimaryLight,
      fontSize: 11.sp,
      fontWeight: FontWeight.w800,
      fontFamilyFallback: AppType.fallback,
    );
    // The row used to be a fixed SizedBox(height: 5.h) around a ListView, which
    // is 32dp on a 640-tall screen and 45.8dp at 915: shorter than the 48dp
    // touch target, so Material's own tap target was clipped and a tap near the
    // edge missed. The floor now sits on the row, the chip keeps its natural
    // 48dp target, and a horizontal scroll view lets the row grow with the
    // label instead of clipping it at large text scales.
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      // The row is wider than the screen at every width, so the next chip is
      // always cut at the right edge - at 800 a chip was sliced through its
      // letters and read as a broken glyph. Fading the last stretch instead of
      // cutting keeps the "there is more" cue without a half letter.
      child: ShaderMask(
        shaderCallback: (rect) => const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Colors.white, Colors.white, Colors.transparent],
          stops: [0, 0.94, 1],
        ).createShader(rect),
        blendMode: BlendMode.dstIn,
        child: SingleChildScrollView(
        key: const Key('genre_chips'),
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: 4.w),
        child: Row(
          children: [
            Padding(
              padding: EdgeInsets.only(right: 2.w),
              child: ChoiceChip(
                label: Text((AppLocalizations.of(context) ??
                        lookupAppLocalizations(const Locale('en')))
                    .discoverGenreAll),
                labelStyle: sel == null ? chipLabelSelected : chipLabel,
                selected: sel == null,
                // The tick Material draws on a selected chip took width inside
                // the chip and squeezed the Chinese label: "全部" rendered as
                // two clipped bars beside it. The selected state is already
                // carried by the label weight and colour.
                showCheckmark: false,
                onSelected: (_) =>
                    ref.read(discoverGenreChipProvider.notifier).state = null,
              ),
            ),
            for (final g in genres)
              Padding(
                padding: EdgeInsets.only(right: 2.w),
                child: ChoiceChip(
                  label: Text(genreLabel(g.name)),
                  labelStyle: sel == g.id ? chipLabelSelected : chipLabel,
                  selected: sel == g.id,
                  showCheckmark: false,
                  onSelected: (_) =>
                      ref.read(discoverGenreChipProvider.notifier).state = g.id,
                ),
              ),
          ],
        ),
      ),
      ),
    );
  }
}
