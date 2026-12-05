import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../../../core/app_export.dart';
import '../../../../l10n/app_localizations.dart';

/// Caption tracks this build can actually show.
///
/// A series can arrive with a track in a language the app has no UI for, and
/// listing it offers the viewer a language the app does not support. The list is
/// intersected with the app's own supported locales here, where it is built,
/// rather than in the sheet, so no other caller can put an unsupported language
/// in front of the viewer. 'orig' is always kept: it is the episode's own audio
/// language, not a UI locale.
List<String> supportedCaptionLangs(List<String> langs) {
  final supported =
      AppLocalizations.supportedLocales.map((l) => l.languageCode).toSet();
  return [
    for (final l in langs)
      if (l == 'orig' || supported.contains(l)) l
  ];
}

/// The player's caption sheet: the language list, the caption size, and the
/// background behind a cue.
///
/// It was a hundred lines inside the player's state, which meant the panel could
/// only be seen by playing an episode. It is its own widget now, so the same
/// panel can be rendered at any width, and the player only supplies the current
/// choices and what to do when one changes.
class CaptionSheet extends StatefulWidget {
  const CaptionSheet({
    super.key,
    required this.langs,
    required this.selectedLang,
    required this.selectedSize,
    required this.selectedBg,
    required this.onLang,
    required this.onSize,
    required this.onBg,
    required this.langName,
  });

  /// Caption languages offered for this episode, already ordered.
  final List<String> langs;
  final String selectedLang;
  final String selectedSize;
  final String selectedBg;
  final ValueChanged<String> onLang;
  final ValueChanged<String> onSize;
  final ValueChanged<String> onBg;

  /// Display name for a caption language code.
  final String Function(String) langName;

  @override
  State<CaptionSheet> createState() => _CaptionSheetState();
}

class _CaptionSheetState extends State<CaptionSheet> {
  late String _lang = widget.selectedLang;
  late String _size = widget.selectedSize;
  late String _bg = widget.selectedBg;


  /// One chip. Everything in this panel scales with the screen, and the chips
  /// were the one thing that did not: 74 dp wide at 320 and 74 at 800, in a
  /// sheet whose labels went from 9 dp to 22. They follow the labels now, and
  /// the selected state is a real fill rather than a hue shift at the same
  /// lightness, so the check mark is confirmation rather than the only signal.
  Widget _chip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return ChoiceChip(
      // The style goes on the Text, not on labelStyle: the app's chip theme
      // sets labelLarge at a fixed 12 and that is what the label rendered at,
      // whatever the widget asked for.
      label: Text(
        label,
        style: TextStyle(
          fontSize: 11.sp,
          fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
          color: selected ? Colors.white : Colors.white70,
        ),
      ),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: AppTheme.accentBlue.withValues(alpha: 0.92),
      backgroundColor: Colors.white.withValues(alpha: 0.06),
      side: BorderSide(color: Colors.white.withValues(alpha: 0.18)),
      checkmarkColor: Colors.white,
      padding: EdgeInsets.symmetric(horizontal: 2.2.w, vertical: 0.5.h),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n =
        AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'));
    return SafeArea(
      child: SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.fromLTRB(4.w, 3.h, 4.w, 2.h),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.playerCaptions,
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 13.sp,
                      fontWeight: FontWeight.w800)),
              SizedBox(height: 2.h),
              _LangRow(
                label: l10n.offLabel,
                flag: '',
                selected: _lang == 'off',
                onTap: () {
                  setState(() => _lang = 'off');
                  widget.onLang('off');
                },
              ),
              for (final lang in widget.langs)
                _LangRow(
                  label: lang == 'orig' ? l10n.playerOriginal : widget.langName(lang),
                  flag: '',
                  selected: _lang == lang,
                  onTap: () {
                    setState(() => _lang = lang);
                    widget.onLang(lang);
                  },
                ),
              if (widget.langs.isEmpty)
                Padding(
                  padding: EdgeInsets.only(bottom: 1.h),
                  child: Text(l10n.playerNoSubtitles,
                      style: TextStyle(color: Colors.white60, fontSize: 10.sp)),
                ),
              SizedBox(height: 1.h),
              Text(l10n.playerCaptionSize,
                  style: TextStyle(
                      color: Colors.white70,
                      fontSize: 11.sp,
                      fontWeight: FontWeight.w700)),
              SizedBox(height: 1.h),
              // Wrap, not Row: three chips at 320 already overflowed the
              // sheet by 59 dp before the background row existed, and six
              // never fit. A Wrap drops to a second line instead.
              Wrap(
                spacing: 2.w,
                runSpacing: 1.h,
                children: [
                  for (final size in const ['small', 'medium', 'large'])
                    _chip(
                      label: size == 'small'
                          ? l10n.topUpTierSmall
                          : size == 'medium'
                              ? l10n.topUpTierMedium
                              : l10n.topUpTierLarge,
                      selected: _size == size,
                      onTap: () {
                        setState(() => _size = size);
                        widget.onSize(size);
                      },
                    ),
                ],
              ),
              SizedBox(height: 1.h),
              Text(l10n.playerCaptionBackground,
                  style: TextStyle(
                      color: Colors.white70,
                      fontSize: 11.sp,
                      fontWeight: FontWeight.w700)),
              SizedBox(height: 1.h),
              Wrap(
                spacing: 2.w,
                runSpacing: 1.h,
                children: [
                  for (final bg in const ['none', 'light', 'dark'])
                    _chip(
                      label: bg == 'none'
                          ? l10n.captionBgNone
                          : bg == 'light'
                              ? l10n.captionBgLight
                              : l10n.captionBgDark,
                      selected: _bg == bg,
                      onTap: () {
                        setState(() => _bg = bg);
                        widget.onBg(bg);
                      },
                    ),
                ],
              ),
              SizedBox(height: 1.h),
            ],
          ),
        ),
      ),
    );
  }
}

class _LangRow extends StatelessWidget {
  const _LangRow({
    required this.label,
    required this.flag,
    required this.selected,
    this.onTap,
  });

  final String label;
  final String flag;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        margin: EdgeInsets.only(bottom: 1.h),
        padding: EdgeInsets.symmetric(horizontal: 3.w, vertical: 1.5.h),
        decoration: BoxDecoration(
          color: selected
              ? AppTheme.accentBlue.withValues(alpha: 0.18)
              : Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(12),
          border: selected
              ? Border.all(color: AppTheme.accentBlue, width: 1.2)
              : null,
        ),
        child: Row(
          children: [
            if (flag.isNotEmpty) ...[
              Text(flag, style: const TextStyle(fontSize: 20)),
              SizedBox(width: 3.w),
            ],
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 11.5.sp,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                ),
              ),
            ),
            if (selected)
              Icon(Icons.check_circle_rounded,
                  color: AppTheme.accentBlue, size: 20),
          ],
        ),
      ),
    );
  }
}
