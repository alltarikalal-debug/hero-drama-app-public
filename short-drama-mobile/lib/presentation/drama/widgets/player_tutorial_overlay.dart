import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';

/// One-time coach-mark overlay teaching the player's luxury gestures
/// (CODE_READINESS item 8 / Critic-1 suspect S7). Shown on the first player
/// open and again when replayed from Settings. Simple stacked hints — no
/// external packages, dismissed by the button pinned to the bottom.
///
/// Layout rule, learned at 320dp with the text at 2.0: the hints are the only
/// part that can be longer than the screen, so they scroll, and the dismiss
/// button sits outside the scroll pinned to the bottom. A viewer who cannot see how to
/// close the tutorial is the one failure this screen must never have. The
/// title clamps at 1.3 like the other display type; the hints and the button
/// label stay at 2.0 and reflow.
class PlayerTutorialOverlay extends StatelessWidget {
  final VoidCallback onDismiss;

  /// Feature-flag lookup, so a tip is only taught while the gesture it
  /// describes is actually switched on. Every gesture here is behind a
  /// remote-config flag; teaching a gesture the build does not perform is the
  /// kind of coach mark that makes a first run feel broken. Defaults to ON so
  /// a caller that does not pass it behaves exactly as before.
  final bool Function(String flag)? flagOn;

  const PlayerTutorialOverlay({
    super.key,
    required this.onDismiss,
    this.flagOn,
  });

  /// Every hint carries the flag its gesture sits behind, in the same order the
  /// player checks them: swipe (episode_player_screen swipe handler),
  /// doubleTapSeek, longPress2x, edgeBrightnessVolume.
  ///
  /// The words come from [l10n], which is the screen's own locale, not from the
  /// process-wide ZT.code: a static list built once held the first locale's
  /// strings and every later locale got them back (D37), and a global can
  /// disagree with the tree the widget is drawn in. A caller without a locale
  /// passes the English delegate, so the words are always there.
  static List<(String, IconData, String, String)> allHints(
          AppLocalizations l10n) =>
      [
        (
          'swipeNextEpisode',
          Icons.swipe_vertical_rounded,
          l10n.playerTutorialSwipeTitle,
          l10n.playerTutorialSwipeBody,
        ),
        (
          'doubleTapSeek',
          Icons.fast_forward_rounded,
          l10n.playerTutorialDoubleTapTitle,
          l10n.playerTutorialDoubleTapBody,
        ),
        (
          'longPress2x',
          Icons.speed_rounded,
          l10n.playerTutorialLongPressTitle,
          l10n.playerTutorialLongPressBody,
        ),
        (
          'edgeBrightnessVolume',
          Icons.brightness_6_rounded,
          l10n.playerTutorialEdgeTitle,
          l10n.playerTutorialEdgeBody,
        ),
      ];

  /// The hints whose gesture is switched on.
  List<(IconData, String, String)> hints(AppLocalizations l10n) => [
        for (final (flag, icon, title, subtitle) in allHints(l10n))
          if (flagOn == null || flagOn!(flag)) (icon, title, subtitle),
      ];

  @override
  Widget build(BuildContext context) {
    final l10n =
        AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'));
    return Positioned.fill(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onDismiss,
        child: Material(
          // 0.92, not 0.78: at 0.78 the player's own captions read through the
          // overlay and collided with the hints. What is behind this screen is
          // background, not text.
          color: Colors.black.withValues(alpha: 0.92),
          child: SafeArea(
            child: Padding(
              // 28 at normal text. Above 1.5 the gutter comes down to 14 so
              // the scroll viewport widens with it: at 360 that is 332 dp
              // against the 326.4 dp the hint's ink needs, and at 320 it is
              // 292 against 265.8. A viewport narrower than the line cannot be
              // fixed by anything the text does inside it.
              padding: EdgeInsets.symmetric(
                  horizontal: MediaQuery.textScalerOf(context).scale(1.0) > 1.5
                      ? 14
                      : 28,
                  vertical: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.3,
                    child: Text(
                      l10n.playerTutorialTitle,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.playerTutorialIntro,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                  const SizedBox(height: 20),
                  Expanded(
                    child: Center(
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final (icon, title, subtitle) in hints(l10n)) ...[
                              // Above 1.5 the mark gives up the row and the
                              // text gets all of it. Sharing the row, the text
                              // box was 200 dp of the 264 the scroll view has,
                              // and the hint's ink ran 6.2 dp past the edge the
                              // viewer looks through.
                              if (MediaQuery.textScalerOf(context).scale(1.0) >
                                  1.5) ...[
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: Container(
                                    width: 48,
                                    height: 48,
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.12),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(icon, color: Colors.white, size: 24),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      title,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      subtitle,
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                ),
                              ] else
                              Row(
                                children: [
                                  Container(
                                    width: 48,
                                    height: 48,
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.12),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(icon, color: Colors.white, size: 24),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          title,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 16,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        Text(
                                          subtitle,
                                          style: const TextStyle(
                                            color: Colors.white70,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 20),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: onDismiss,
                    child: Text(l10n.playerTutorialGotIt),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
