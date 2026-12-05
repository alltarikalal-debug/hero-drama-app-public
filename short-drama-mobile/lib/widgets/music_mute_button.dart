import '../l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../services/media/audio_service.dart';

/// Small always-reachable music on/off button. Hidden during the intro and
/// over the video player. One tap mutes the background music, the choice is
/// remembered (AudioService), sound effects keep their own switch.
///
/// While music is on, a soft ring pulses around it. It follows the playing
/// state only; it is not analysing the audio and does not follow the beat.
class MusicMuteButton extends StatefulWidget {
  const MusicMuteButton({super.key});

  /// A screen with its own top-left field (Search) sets this while it is open,
  /// so the floating button never sits on its back arrow, field or icon.
  static final ValueNotifier<bool> hiddenByScreen = ValueNotifier<bool>(false);

  /// Screens that carry their own sound switch hold the floating button out
  /// with a count, so one closing cannot uncover the button on a screen that
  /// is still open under it. The Arena uses this: it is pushed on the tab's
  /// navigator (so `hiddenByRoute` covers the normal path), and a QA boot that
  /// starts on an Arena screen has nothing above the tabs, where the floating
  /// button used to land in the Arena header row.
  static int _screenHolds = 0;

  static void holdForScreen() {
    _screenHolds++;
    hiddenByScreen.value = true;
  }

  static void releaseForScreen() {
    if (_screenHolds > 0) _screenHolds--;
    if (_screenHolds == 0) hiddenByScreen.value = false;
  }

  /// True while a full page is pushed above the main tabs (see
  /// MusicRouteObserver): such pages carry their own titles.
  static final ValueNotifier<bool> hiddenByRoute = ValueNotifier<bool>(false);

  @override
  State<MusicMuteButton> createState() => _MusicMuteButtonState();
}

class _MusicMuteButtonState extends State<MusicMuteButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2400));

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = AudioService.instance;
    if (a == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: Listenable.merge(
          [a, MusicMuteButton.hiddenByScreen, MusicMuteButton.hiddenByRoute]),
      builder: (context, _) {
        if (a.inPlayer ||
            a.splashHolding ||
            MusicMuteButton.hiddenByScreen.value ||
            MusicMuteButton.hiddenByRoute.value) {
          return const SizedBox.shrink();
        }
        final muted = a.musicMuted;
        final still =
            muted || (MediaQuery.maybeOf(context)?.disableAnimations ?? false);
        if (still) {
          if (_pulse.isAnimating) _pulse.stop();
        } else if (!_pulse.isAnimating) {
          _pulse.repeat();
        }
        // Placement zone: the header row, in the gap right of the logo block.
        // It used to float bottom-right and sat on top of Claim buttons, the
        // sponsor bar's X and the picker CTA; moved to the top row, it then sat
        // on the coin chip at left 44 (owner report, 22:42). At 96 the pulse
        // ring still touched the chip's right edge on Discover, Shorts,
        // Rewards, My List, Profile and Games (owner report, 19:21), so the
        // button moves to 112 and the ring no longer grows past its own box.
        return Positioned(
          left: 120,
          top: MediaQuery.of(context).padding.top + 4,
          child: Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                if (!still)
                  IgnorePointer(
                    child: AnimatedBuilder(
                      animation: _pulse,
                      builder: (_, __) => Container(
                        width: 30 + 8 * _pulse.value,
                        height: 30 + 8 * _pulse.value,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                              color: const Color(0xFFFFD36B)
                                  .withValues(alpha: 0.45 * (1 - _pulse.value)),
                              width: 1.5),
                        ),
                      ),
                    ),
                  ),
                Material(
                  color: Colors.black.withValues(alpha: 0.32),
                  shape: const CircleBorder(),
                  child: InkWell(
                    key: const ValueKey('music-mute-button'),
                    customBorder: const CircleBorder(),
                    onTap: () => a.setMusicMuted(!muted),
                    child: Padding(
                      padding: const EdgeInsets.all(5),
                      child: Icon(
                        muted
                            ? Icons.music_off_rounded
                            : Icons.music_note_rounded,
                        size: 18,
                        color:
                            Colors.white.withValues(alpha: muted ? 0.5 : 0.7),
                        semanticLabel: muted ? (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).musicOff : (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).musicOn,
                      ),
                    ),
                  ),
                ),
              ]),
        );
      },
    );
  }
}
