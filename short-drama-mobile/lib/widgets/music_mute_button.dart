import 'dart:async';
import '../l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../services/media/audio_service.dart';
import 'header_glass_chip.dart';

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

  /// The intro owns the speakers, so the control hides while the splash holds
  /// audio. That hold is released by the splash screen calling releaseSplash();
  /// if that ever does not happen (a boot path without the splash), an
  /// unbounded hide means the control the owner asked for is in the tree and
  /// invisible forever. The grace makes the hide bounded: after it the control
  /// shows regardless, and pressing it is honest about what it does.
  static const Duration splashGrace = Duration(seconds: 8);
  bool _graceOver = false;
  Timer? _graceTimer;

  @override
  void initState() {
    super.initState();
    _graceTimer = Timer(splashGrace, () {
      if (mounted) setState(() => _graceOver = true);
    });
  }

  @override
  void dispose() {
    _graceTimer?.cancel();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = AudioService.instance;
    if (a == null) {
      // The owner asked for a music control in the header, and a header that
      // sometimes has no control is the next thing he would report. AudioService
      // is created lazily:false in main(), so on the real launch path this
      // branch should never run - but if it ever does, the control is present
      // and says sound is unavailable rather than silently vanishing.
      return _Unavailable(isDark: Theme.of(context).brightness == Brightness.dark);
    }
    return ListenableBuilder(
      listenable: Listenable.merge(
          [a, MusicMuteButton.hiddenByScreen, MusicMuteButton.hiddenByRoute]),
      builder: (context, _) {
        if (a.inPlayer ||
            (a.splashHolding && !_graceOver) ||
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
        // The button lives in the header row now, not floating over the
        // content: as a Positioned over the page it sat on Claim buttons, the
        // sponsor bar's X and the picker CTA, and moving it around the header
        // only moved which control it covered. In the row it takes its own
        // place and cannot overlap anything.
        final size = HeaderGlassIconButton.defaultSize(context);
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return SizedBox(
          width: size,
          height: size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (!still)
                IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _pulse,
                    builder: (_, __) => Container(
                      width: size - 2 + 2 * _pulse.value,
                      height: size - 2 + 2 * _pulse.value,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: const Color(0xFFFFD36B).withValues(
                                alpha: 0.45 * (1 - _pulse.value)),
                            width: 1.5),
                      ),
                    ),
                  ),
                ),
              HeaderGlassChip(
                isDark: isDark,
                height: size,
                width: size,
                borderRadius: BorderRadius.circular(size / 2),
                onTap: () => a.setMusicMuted(!muted),
                child: Icon(
                  muted ? Icons.music_off_rounded : Icons.music_note_rounded,
                  key: const ValueKey('music-mute-button'),
                  size: 14.sp,
                  color: Colors.white.withValues(alpha: muted ? 0.5 : 0.85),
                  semanticLabel: muted
                      ? (AppLocalizations.of(context) ??
                              lookupAppLocalizations(const Locale('en')))
                          .musicOff
                      : (AppLocalizations.of(context) ??
                              lookupAppLocalizations(const Locale('en')))
                          .musicOn,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// What the header shows when there is no AudioService: the same control, in
/// the same place, disabled, announcing that sound is not available.
class _Unavailable extends StatelessWidget {
  const _Unavailable({required this.isDark});
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context) ??
        lookupAppLocalizations(const Locale('en'));
    final size = HeaderGlassIconButton.defaultSize(context);
    return Semantics(
      label: l10n.soundNotAvailable,
      button: true,
      enabled: false,
      child: SizedBox(
        width: size,
        height: size,
        child: HeaderGlassChip(
          isDark: isDark,
          height: size,
          width: size,
          borderRadius: BorderRadius.circular(size / 2),
          onTap: () {},
          child: Icon(
            Icons.music_off_rounded,
            key: const ValueKey('music-mute-button'),
            size: 14.sp,
            color: Colors.white.withValues(alpha: 0.35),
          ),
        ),
      ),
    );
  }
}
