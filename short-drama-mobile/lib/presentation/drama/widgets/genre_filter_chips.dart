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
      // These two styles are the only text on Home that named no family at
      // all, so the label fell to the platform chain while everything around
      // it was Inter (audit 5b). The CJK faces still have to be named here
      // because the style is built from scratch: a bare TextStyle lost them
      // and painted 全部 as two bars.
      fontFamily: AppType.bodyFamily,
      fontFamilyFallback: AppType.fallback,
    );
    final chipLabelSelected = TextStyle(
      color: isDark ? AppTheme.textPrimaryDark : AppTheme.textPrimaryLight,
      fontSize: 11.sp,
      fontWeight: FontWeight.w800,
      fontFamily: AppType.bodyFamily,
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
      // letters and read as a broken glyph, and at 320 "Kids / Family" began
      // 295.3 in and was sliced too. Fading the last stretch instead of
      // cutting keeps the "there is more" cue without a half letter. The ramp
      // is fixed in dp, the same 8dp clear plus 28dp fade the arena hub list
      // uses vertically: the percentage fade this used to be (94% of the
      // width) was 19dp at 320, so a sliced chip still showed through it.
      child: LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth;
        return ShaderMask(
          shaderCallback: (rect) => LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: const [
              Color(0xFF000000),
              Color(0xFF000000),
              Color(0x00000000),
              Color(0x00000000)
            ],
            stops: [
              0.0,
              ((w - 36) / w).clamp(0.0, 0.9),
              ((w - 8) / w).clamp(0.0, 0.97),
              1.0
            ],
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
                  label: Text(g.label(zhLocale(context))),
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
        );
      }),
    );
  }
}
