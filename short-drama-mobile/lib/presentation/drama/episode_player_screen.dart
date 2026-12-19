import '../../core/hero_config.dart';
import '../../services/api/mock_api.dart';
import '../../services/hero/share_service.dart';
import '../../services/hero/hero_events.dart';
import '../../core/zt.dart';
import '../../qa/qa_autopilot.dart';
import '../../qa/qa_boot.dart';
import '../../services/engagement.dart';
import 'daily_hub.dart';
import 'drama_navigation.dart';
import '../../widgets/danmaku_layer.dart';
import '../../services/character/episode_moments.dart';
import 'package:drama_now/services/media/video_controller_factory.dart';
import 'package:drama_now/core/bounded_wait.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/typography.dart';
import 'package:flutter/material.dart';
import '../../services/level_service.dart';
import '../../services/arena/arena_watch_clock.dart';
import '../character/widgets/character_peek.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:provider/provider.dart';
import '../../services/night_mode_service.dart';
import '../../services/cinema_mode_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';
import 'package:video_player/video_player.dart';

import '../../core/app_export.dart';
import '../../core/tab_router.dart';
import '../../models/drama/episode_model.dart';
import '../../models/drama/playback_model.dart';
import '../../models/drama/series_model.dart';
import '../../providers/drama/drama_providers.dart';
import '../../services/app_config_service.dart';
import '../../services/content_protection_service.dart';
import '../../services/haptics_service.dart';
import '../../services/luxury_settings_service.dart';
import '../../services/player_tutorial.dart';
import '../../services/player/playback_session.dart';
import '../../services/system/wakelock_service.dart';
import '../../services/drama/drama_entitlement_service.dart';
import '../../services/drama/drama_service.dart';
import '../../services/drama/series_suggestion.dart';
import '../../services/drama/playback_service.dart';
import '../../services/media/audio_service.dart';
import '../../providers/app/user_provider.dart';
import '../../widgets/header_glass_chip.dart';
import '../../widgets/chrome_title.dart';
import 'widgets/player/player_scrims.dart';
import '../../widgets/tile_image.dart';
import '../../services/coin_bubble.dart';
import '../../widgets/top_toast.dart';
import 'widgets/coin_balance_header.dart';
import '../../services/thief/thief_runtime.dart';
import 'widgets/lang_flags.dart';
import 'widgets/player/auto_next_overlay.dart';
import 'widgets/player/caption_overlay.dart';
import 'widgets/player/chapter_progress_bar.dart';
import 'widgets/player/edge_hud.dart';
import 'widgets/player/lock_overlay.dart';
import '../../services/media/player_platform_service.dart';
import 'widgets/player/seek_ripple.dart';
import '../../services/character/character_lines.dart';
import 'widgets/blur_overlay.dart';
import 'widgets/sponsor_strip.dart';
import '../../widgets/gold_seal.dart';
import 'widgets/sponsor_watermark.dart';
import 'widgets/player_tutorial_overlay.dart';
import '../../theme/world_theme.dart';
import '../../services/character/character_service.dart';
import '../../services/missions/watch_log.dart';
import '../../widgets/dialog_body.dart';

/// Worlds mode (a character is active): [world]. Classic: the fixed [classic]
/// colour exactly as before. No new colour source: [world] is always an
/// AppTheme accent token.
Color _wc(Color classic, Color world) =>
    WorldTheme.accent == null ? classic : world;


/// F2: one queued watch-progress checkpoint (see _queueCheckpoint).
typedef _Checkpoint = ({
  String episodeId,
  int episodeNumber,
  int positionSeconds,
  int durationSeconds,
  bool completed,
});


/// Whether the Skip Intro button should be offered at all.
///
/// It used to be decided by position alone, which put the button on episodes
/// shorter than the skip target: he-s-already-married episode 1 is 34 seconds
/// against a 75-second target, so the button appeared on the first frame and
/// seeking to 75 on a 34-second clip ran the viewer straight off the end. The
/// duration is part of the question now: there has to be something left to
/// skip to, with a second of margin, or the button does not exist.
bool shouldOfferSkipIntro({
  required bool featureOn,
  required int positionSeconds,
  required int windowSeconds,
  required int targetSeconds,
  required int durationSeconds,
}) {
  if (!featureOn) return false;
  if (positionSeconds > windowSeconds) return false;
  if (positionSeconds >= targetSeconds) return false;
  // The clip has to be longer than the target, or the skip lands at or past
  // the end. One second of margin so the button never leaves a single frame.
  if (durationSeconds <= targetSeconds + 1) return false;
  return true;
}
class EpisodePlayerScreen extends ConsumerStatefulWidget {
  const EpisodePlayerScreen({
    super.key,
    required this.series,
    required this.episodes,
    this.startIndex = 0,
  });

  final SeriesModel series;
  final List<EpisodeModel> episodes;
  final int startIndex;

  /// Item 3: the rates the one-tap control cycles through. The full list
  /// (0.5 .. 2.0) stays in the settings sheet; this is the control the owner
  /// asked to have in the player itself, without opening a sheet.
  static const List<double> kQuickSpeeds = [1.0, 1.5, 2.0];

  /// Next rate in the cycle. A rate that is not one of the three (0.75, 1.25)
  /// goes back to 1.0, so the control never lands on a value it cannot show.
  static double nextQuickSpeed(double current) {
    final i = kQuickSpeeds.indexOf(current);
    return kQuickSpeeds[(i + 1) % kQuickSpeeds.length];
  }

  /// The caption language an episode opens with.
  ///
  /// A saved preference wins over both of the other answers. With nothing
  /// saved, the viewer's own language is used only when this episode offers
  /// that track, and English when it does not: a language the episode does
  /// not have applies nothing and reads as a broken switch.
  static String defaultCaptionLang(List<String> available, String? saved,
      {String? burnedInLanguage}) {
    if (saved != null && saved.isNotEmpty) return saved;
    // The picture already carries an English line. Opening on our English
    // track would draw a second copy of the same dialogue over it, so the
    // viewer's Arabic comes first, then Chinese, and English stays in the list
    // to pick by hand. With nothing but English on offer, captions stay off:
    // two English lines on top of each other is worse than none.
    if (burnedInLanguage == 'en') {
      // 'ar' and 'zh' by name, never ZT.code: the viewer's own language is
      // English here in the case that matters, and asking for ZT.code hands
      // back the English track this branch exists to avoid. The test that
      // caught it: ZT.code 'en', tracks ['zh', 'en'], and the old line
      // returned 'en'.
      if (available.contains('ar')) return 'ar';
      if (available.contains('zh')) return 'zh';
      return 'off';
    }
    if (available.contains(ZT.code)) return ZT.code;
    return 'en';
  }

  /// Bottom inset of the caption band, in logical pixels.
  ///
  /// A clean series keeps the 96 px band it has today, unchanged: that is 48 of
  /// the 63 live series and none of them may move. A series with dialogue
  /// burned into the picture raises the cue clear of the burned strip - its
  /// bottom edge at 26% of the frame height, never less than 140 px. The
  /// measurement behind the number is in docs/BURNED-IN.md: the highest burned
  /// strip top across the flagged series is 0.773 of the frame, so a cue bottom
  /// at 0.74 leaves a 3.3% gap. This holds for a burned English strip too: the
  /// default track becomes Arabic there, and Arabic cues would still land on
  /// the burned line if the band did not move.
  static double captionBottomInset({
    required String? burnedInLanguage,
    required Size surface,
    double aspectRatio = 0,
  }) {
    if (burnedInLanguage == null) return 96;
    // A landscape clip is letterboxed (contain), so its frame is shorter than
    // the screen; a portrait clip fills the height (cover). The percentages are
    // of the frame, not of the screen.
    final frameHeight = aspectRatio > 1.0
        ? math.min(surface.height, surface.width / aspectRatio)
        : surface.height;
    return math.max(frameHeight * 0.26, 140.0);
  }

  /// The bottom scrubber's box. One player is on screen at a time (the mini
  /// player is a different widget), so this is shared rather than per-state:
  /// the toast placement and the test that guards it both need to find it.
  static final GlobalKey seekRowKey = GlobalKey(debugLabel: 'player_seek_row');

  /// The caption pill's box, measured by [_skipIntroBottomOffset].
  static final GlobalKey captionPillKey =
      GlobalKey(debugLabel: 'player_caption_pill');

  @override
  ConsumerState<EpisodePlayerScreen> createState() =>
      _EpisodePlayerScreenState();
}

class _EpisodePlayerScreenState extends ConsumerState<EpisodePlayerScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  late List<EpisodeModel> _episodes;
  late int _index;
  VideoPlayerController? _controller;
  bool _initializing = false;
  bool _controlsVisible = true;

  GlobalKey get _seekRowKey => EpisodePlayerScreen.seekRowKey;

  /// Bottom margin for this screen's toasts: clears the scrubber by
  /// [kPlayerToastGap] from its own top edge, or null (the app's normal
  /// placement) when the controls are hidden and nothing is down there.
  ///
  /// Measured from the scrubber's box, not from a constant: at 2.0 the toast is
  /// taller and the scrubber sits where the layout puts it, so a number would
  /// be right at one scale and wrong at the other.
  double? _toastOffsetAboveScrubber() {
    if (!_controlsVisible) return null;
    final ro = _seekRowKey.currentContext?.findRenderObject();
    if (ro is! RenderBox || !ro.hasSize) return null;
    final top = ro.localToGlobal(Offset.zero).dy;
    // A caption sits 96 px up from the bottom and grows with the text scale, so
    // a toast that only clears the scrubber lands on top of it at 200%: the
    // toast's own height doubles while the gap above the scrubber does not.
    // Clear the caption band as well whenever one is on screen.
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.6);
    final captionUp = _activeCaption != null;
    return playerToastBottomOffset(
        seekRowTop: top,
        screenHeight: MediaQuery.sizeOf(context).height,
        gap: kPlayerToastGap +
            (captionUp ? scale * _captionFontSizePx * 2.4 : 0));
  }
  /// Bottom margin for the Skip Intro button: it sits above the caption band
  /// when a caption is up, and at the old fixed place when none is.
  ///
  /// The old value was a flat `26.h`, which put the button's bottom edge 25.6 px
  /// *below* the top edge of the caption pill at 200% on a 320x640 screen: the
  /// pill grew with the text scale while the button did not move. Measured from
  /// the pill's own box for the same reason the toast is measured from the
  /// scrubber's: a number would be right at one scale and wrong at the other.
  /// Measured bottom margin for the Skip Intro button, or null before the first
  /// measurement (the button then keeps the old fixed 26.h).
  double? _skipBottom;
  bool _skipMeasureScheduled = false;

  /// Measure the caption pill after this frame has laid out.
  ///
  /// It has to be after layout: on the frame the caption first appears its pill
  /// has no box yet, so measuring during build reads null and the button keeps
  /// the old offset forever (nothing else rebuilds it). A post-frame callback
  /// sees the pill from that same frame. The guard stops the callback from
  /// setting state on every frame: it only writes when the value moved.
  void _scheduleSkipMeasure() {
    if (_skipMeasureScheduled) return;
    _skipMeasureScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _skipMeasureScheduled = false;
      if (!mounted) return;
      final fallback = 26.h;
      final ro = EpisodePlayerScreen.captionPillKey.currentContext
          ?.findRenderObject();
      double next = fallback;
      if (_activeCaption != null && ro is RenderBox && ro.hasSize) {
        final pillTop = ro.localToGlobal(Offset.zero).dy;
        final measured = playerToastBottomOffset(
            seekRowTop: pillTop,
            screenHeight: MediaQuery.sizeOf(context).height);
        // Never let the measurement pull the button below the old resting
        // place: a one-line pill at 100% can sit lower than 26.h.
        if (measured > fallback) next = measured;
      }
      final prev = _skipBottom;
      if (prev == null || (prev - next).abs() > 0.5) {
        setState(() => _skipBottom = next);
      }
    });
  }

  bool _locked = false;
  EpisodeAccess _access = EpisodeAccess.playable;

  /// Monotonic load generation: a stale `_load()` (user switched episode
  /// while a fetch/init was in flight) must never touch state afterwards.
  int _loadGen = 0;

  /// True when a playable episode's stream failed to load (network/bad URL).
  /// Deliberately separate from [_locked]: a load failure is NOT a paywall,
  /// and showing the coin-unlock overlay for it could charge the user for an
  /// episode they already own.
  bool _loadFailed = false;

  /// How long the player waits for a first frame before it stops waiting and
  /// shows its load-error overlay (which carries Retry). The wait is bounded,
  /// not the work: a decoder that answers late finishes in the background and
  /// the controller is simply no longer the one on screen.
  ///
  /// Both numbers are upper bounds on patience, not on success: 15 s covers a
  /// cold first frame on a slow connection, 8 s covers a start the decoder has
  /// already warmed up for. Before this, `initialize()` and `play()` had no
  /// bound at all, and the only exits from the loading state were success and a
  /// thrown error — a hang was neither, so the viewer got a spinner over the
  /// poster with no retry and no way forward but Back.
  static const Duration _initBound = Duration(seconds: 15);
  static const Duration _playBound = Duration(seconds: 8);

  /// True when playback failed specifically because there is no usable
  /// session (401/UNAUTHORIZED from the playback endpoint, SIM-A F3).
  /// Separate from [_loadFailed]: the fix is signing in, not retrying, so
  /// the error overlay shows a sign-in prompt routing to /login.
  bool _needsSignIn = false;

  /// In-flight guard for the unlock action (double-tap = double charge).
  bool _unlocking = false;
  /// The same flag, in a listenable: the offer is a route now, so the
  /// player's setState does not rebuild it, and the button still has to show
  /// that a purchase is in flight.
  final ValueNotifier<bool> _unlockingNotifier = ValueNotifier<bool>(false);

  // --- F2: mid-playback recovery + progress checkpointing -------------------
  /// The stream failed AFTER playback had started (decoder/network error
  /// or an unrecoverable stall). Deliberately separate from [_loadFailed]
  /// (initial load): the recovery overlay's Retry re-initializes the
  /// controller at [_lastPosition] instead of restarting the episode.
  bool _streamFailed = false;

  /// In-flight guard for the stream-recovery retry, so a double-tap cannot
  /// stack two controller re-initializations.
  bool _recovering = false;

  /// True while the live controller reports buffering; drives the
  /// buffering overlay so a stall is a visible state, not a frozen frame.
  bool _bufferingNow = false;

  /// T1 repair: playback was deliberately paused — by the viewer via the
  /// centre play/pause control, or by the lifecycle handler when the app
  /// left the foreground. A pause during buffering leaves
  /// [VideoPlayerValue.isBuffering] latched true over a frozen position,
  /// which the stall detector in [_healthTick] otherwise reads as a dead
  /// stream and answers with the recovery overlay. While this is set the
  /// stall clock is held reset. Cleared at every play-intent point: the
  /// centre control's play tap, the resume banner's Restart, the Replay
  /// button, and every fresh [_load] (episode change / retry).
  bool _userPaused = false;

  /// Last position the controller actually reported. Kept independently of
  /// the controller so progress/recovery still know where the viewer was
  /// after the controller errors out or is disposed.
  Duration _lastPosition = Duration.zero;

  /// Watchdog for stream health (error / stall) and periodic checkpoints.
  Timer? _healthTimer;
  static const Duration _stallTimeout = Duration(seconds: 15);
  int _stallSinceMs = 0;
  int _stallLastPosMs = -1;

  /// Checkpoint cadence and retry state. Checkpoints are serialized
  /// through [_checkpointChain]; a failed post stays in
  /// [_pendingCheckpoint] and is retried instead of being dropped.
  static const Duration _checkpointInterval = Duration(seconds: 10);
  int _lastCheckpointPosSec = -1;
  int _lastCheckpointAtMs = 0;
  _Checkpoint? _pendingCheckpoint;
  Future<void> _checkpointChain = Future<void>.value();
  bool _checkpointInFlight = false;

  /// T1 repair: jobs currently sitting in [_checkpointChain]. Records
  /// compare by value, so this set is what guarantees a checkpoint is
  /// enqueued exactly once: [_checkpointInFlight] alone cannot, because
  /// it is only set when the chain callback actually runs — two
  /// _retryPendingCheckpoint calls in the same event-loop turn (health
  /// tick + lifecycle resumed) both used to pass the check and append
  /// the same job twice. A job leaves the set when its run finishes
  /// (success or failure), so a failed job can be enqueued again by the
  /// next retry.
  final Set<_Checkpoint> _enqueuedCheckpoints = <_Checkpoint>{};

  // --- Round 5 (luxury) state ------------------------------------------------
  /// Smart-back gate: PopScope only lets a pop through once the smart
  /// back handler has approved it (see _onBackIntent).
  bool _allowPop = false;

  /// The unlock offer is a route above the player, not a child of its Stack.
  ///
  /// As a Stack child it sat below the brand mark (D31: the mark painted over
  /// the offer's headline at 320x568/200%), below the success SnackBar (D33:
  /// the purchase went through, the coins were debited, the tree held
  /// "Episode unlocked" and the pixels showed nothing) and out of reach of the
  /// back button. All three have the same cause: a Stack child can never be
  /// above the Scaffold's overlay. Pushed above the player, all three follow
  /// from where the offer is.
  bool _offerOpen = false;

  /// iOS screen-capture in progress → privacy overlay covers the video.
  bool _captureBlocked = false;
  StreamSubscription<bool>? _captureSub;
  StreamSubscription<void>? _screenshotSub;

  /// Last play state pushed to the wakelock / PiP native side, so the
  /// per-tick listener only calls out on real transitions.
  bool? _sideEffectPlaying;

  /// Smart preload (item 9): the next episode's controller, initialized
  /// paused at 0 and adopted by _load() when the user advances to it.
  VideoPlayerController? _preloadedController;
  int _preloadedIndex = -1;
  bool _preloading = false;

  /// Item 11: the companion's lines for this episode, one per moment.
  final MomentTracker _moments = MomentTracker();
  String? _momentsEpisodeId;

  /// Mini player: the live controller was handed to [PlaybackSession] on the
  /// way out instead of being disposed. dispose() must then leave it alone -
  /// the session, not this screen, owns it from here.
  bool _handedOff = false;
  /// Keep-alive of the episode just left (swipe-back is instant) and which
  /// episode index the live [_controller] belongs to.
  VideoPlayerController? _prevController;
  int _prevIndex = -1;
  int _controllerIndex = -1;

  /// PiP (item 6): while in Picture-in-Picture the app reports a
  /// paused lifecycle state even though the video is on screen — the
  /// background-pause logic must not stop playback then.
  bool _inPip = false;
  DateTime? _pipIntentAt;

  /// One-time gesture coach-mark overlay (CODE_READINESS item 8).
  bool _showTutorial = false;

  /// Whether this series is in My List (episode-sheet button state).
  bool _inMyList = false;

  /// Selected dub language (null = original track).
  ///
  /// QA only: `--dart-define=QA_PLAYBACK_LANG=en` boots with a dub already
  /// selected, so the emulator harness can prove the dub path without a tap
  /// through the language sheet. Empty in every other build.
  String? _selectedLang =
      (QaBoot.capture && const String.fromEnvironment('QA_PLAYBACK_LANG').isNotEmpty)
          ? const String.fromEnvironment('QA_PLAYBACK_LANG')
          : null;

  /// QA harness timing: milliseconds since this player was built, so the
  /// startup and rung lines in logcat can be read without guessing.
  final DateTime _qaT0 = DateTime.now();
  Size? _qaSize;

  /// One line per interesting player event, only in a QA build. The emulator
  /// ladder proof reads these out of logcat: which kind of stream was opened,
  /// and every change of decoded size, which is the rung the player settled on.
  void _qaLog(String m) {
    if (!QaBoot.capture) return;
    debugPrint('qa_player: $m at_ms=${DateTime.now().difference(_qaT0).inMilliseconds}');
  }

  // --- Phase 2 player state -------------------------------------------------
  EpisodePlayback? _playback;
  double _speed = 1.0;


  /// Whether the app is in front. The Arena's watch clock credits nothing
  /// while it is not: a minute spent in another app is not a view.
  bool _foreground = true;
  String _qualityLabel = 'Original';
  bool _bingeOn = false;
  bool _bgAudioOn = false;
  bool _controlsLocked = false;
  bool _show2xBadge = false;
  double? _speedBeforeLongPress;

  // Seek ripple
  late final AnimationController _rippleAnim;
  bool _showRipple = false;
  bool _rippleForward = true;
  String _rippleLabel = '+10s';
  double _doubleTapFraction = 0.5;

  // Swipe toast
  String? _swipeToast;
  Timer? _swipeToastTimer;

  // Edge brightness / volume
  EdgeHudKind? _hudKind;
  double _hudValue = 0;
  bool _hudVisible = false;
  Timer? _hudTimer;
  double _brightnessLevel = 1.0;
  double _volumeLevel = 1.0;
  double _dimOpacity = 0;

  // Vertical drag tracking
  double _dragStartY = 0;
  double _dragStartXFraction = 0.5;
  double _dragTotalDy = 0;
  double _dragStartEdgeValue = 0;
  String _dragMode = 'swipe'; // swipe | brightness | volume

  // Auto-next
  bool _showAutoNext = false;
  final Set<int> _watcherFired = {};
  bool _watcherPending = false;
  bool _watcherPausedSince = false;
  double _autoNextProgress = 1.0;
  int _autoNextSecondsLeft = 0;
  Timer? _autoNextTimer;
  bool _endHandled = false;
  // Coin Thief: seconds of media actually played (not the position), so a
  // seek to the end cannot count as watching the episode.
  double _thiefPlayedSec = 0;
  int _thiefLastTickMs = 0;

  // Missions watch seam. _watchMs counts only time that really played (see
  // _onTick); it is never the player's position, which a seek can move. Its
  // own counters, no shared state with the thief's above or the Arena clock.
  int _watchMs = 0;
  int _watchFlushedMs = 0;
  int _watchTickAtMs = 0;

  // Tick-rebuild gate (round 2, S1): the last values the per-tick setState
  // actually feeds. The progress bars listen to the controller themselves,
  // so a rebuild is only needed when one of these changes.
  int _tickSecond = -1;
  bool? _tickPlaying;
  bool? _tickBuffering;
  String? _tickCaption;

  // Sleep timer
  DateTime? _sleepDeadline;
  int? _sleepSelectedMinutes;
  bool _sleepAtEpisodeEnd = false;
  Timer? _sleepTimer;
  bool _sleepFading = false;

  // Captions
  String _captionLang = 'off';
  // Whether _captionLang came from a stored preference. When it did, nothing
  // overrides it; when it did not, the episode's own track list decides.
  bool _captionLangSaved = false;
  List<CaptionCue> _captionCues = const [];
  String _captionFontSize = 'medium';

  // Resume / watched (from existing watch-history service)
  final Set<String> _completedEpisodeIds = {};
  final Map<String, int> _resumeByEpisodeId = {};
  int? _resumeBannerSeconds;
  bool _showResumeBanner = false;

  EpisodeModel get _current => _episodes[_index];
  bool get _isVip => context.read<UserProvider>().isPro;
  AppConfigService get _cfg => AppConfigService.instance;

  /// Languages offered for this series (original + any dubs).
  List<String?> get _languages => [null, ...widget.series.dubLanguages];
  bool get _hasDubs => widget.series.dubLanguages.isNotEmpty;

  void _haptic() {
    // Routed through HapticsService (round 5, item 13): honours both
    // the remote-config kill switch and the user's local toggle.
    HapticsService.instance.medium();
  }

  double get _captionFontSizePx => switch (_captionFontSize) {
        'small' => 13.0,
        'large' => 20.0,
        _ => 16.0,
      };

  AudioService? _audio;

  void _audioHook(bool enter) {
    try {
      if (enter) {
        _audio = context.read<AudioService>();
        _audio?.enterPlayer();
      } else {
        _audio?.exitPlayer();
      }
    } catch (_) {}
  }

  @override
  void initState() {
    super.initState();
    unawaited(ArenaWatchClock.instance.ensureLoaded());
    CinemaModeService.instance.load().then((_) {
      if (mounted && CinemaModeService.instance.enabled) {
        setState(() => _controlsVisible = false);
      }
    });
    // NOT _audioHook(true) directly: enterPlayer() calls notifyListeners()
    // on AudioService, and initState can run inside the build phase (this
    // screen is inflated during a parent's rebuild), where marking the
    // provider scope dirty throws "setState() called during build"
    // (V2 audit D13). Post-frame is a legal phase for the notification;
    // _load() below is deferred the same way.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _audioHook(true);
    });
    WidgetsBinding.instance.addObserver(this);
    _episodes = List.of(widget.episodes);
    // Guard the empty list: clamp(0, -1) throws, and _current would
    // RangeError on every build. Callers currently prevent this, but the
    // player must not be a crash landmine for any future entry point.
    _index = _episodes.isEmpty
        ? 0
        : widget.startIndex.clamp(0, _episodes.length - 1);
    _rippleAnim = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 550));
    _rippleAnim.addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) {
        setState(() => _showRipple = false);
      }
    });
    _loadPrefs();
    _loadHistory();
    _loadMyListState();
    _maybeShowTutorial();
    _initLuxury();
    // F2: the watchdog polls stream health (hasError / stall) and runs
    // the periodic progress checkpoint. The controller listener alone is
    // not enough: a stalled stream may stop notifying entirely.
    _healthTimer =
        Timer.periodic(const Duration(seconds: 2), (_) => _healthTick());
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  /// Round 5 entry setup: immersive playback (item 2) and content
  /// protection (item 3). All platform calls fail soft.
  void _initLuxury() {
    // Immersive: hide status + navigation bars while in the player;
    // dispose() restores the app-wide edge-to-edge mode.
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    final level = LuxurySettingsService.instance.protectionLevel;
    if (ContentProtectionService.protectsPlayer(level)) {
      unawaited(ContentProtectionService.instance.setSecure(true));
    }
    // iOS capture reactions: cover the video while a recording /
    // mirroring session is active; a screenshot (which iOS cannot
    // block) earns a brief in-app notice.
    _captureSub =
        ContentProtectionService.instance.captureChanges.listen((captured) {
      if (!mounted) return;
      setState(() => _captureBlocked = captured);
      if (captured) _controller?.pause();
    });
    _screenshotSub =
        ContentProtectionService.instance.screenshotEvents.listen((_) {
      if (mounted) {
        showAppToastInfo(
            context, (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).playerScreenshotsDisabled);
      }
    });
    unawaited(ContentProtectionService.instance.isCaptured().then((captured) {
      if (captured && mounted) setState(() => _captureBlocked = true);
    }));
    PlayerPlatformService.instance.setPipModeListener((inPip) {
      _inPip = inPip;
    });
  }

  /// Push play-state transitions to the wakelock (item 1) and to the
  /// native PiP state (item 6). Called from the tick listener only when
  /// the play state actually flips.
  void _syncPlaybackSideEffects(bool playing) {
    unawaited(WakelockService.instance.sync(isPlaying: playing));
    final c = _controller;
    final aspect =
        (c != null && c.value.aspectRatio > 0) ? c.value.aspectRatio : 9 / 16;
    unawaited(PlayerPlatformService.instance
        .setPlaybackState(playing: playing, aspectRatio: aspect));
  }

  /// Show the gesture coach marks on first open (or when replayed from
  /// Settings). Playback is never blocked on this — failures just skip it.
  Future<void> _maybeShowTutorial() async {
    try {
      if (await PlayerTutorial.shouldShowOnPlayerOpen() && mounted) {
        setState(() => _showTutorial = true);
        // Once per install: mark it seen as soon as it is shown, and let it
        // go by itself so it can never sit over the controls.
        unawaited(PlayerTutorial.markSeen());
        Future<void>.delayed(const Duration(seconds: 7), () {
          if (mounted && _showTutorial) _dismissTutorial();
        });
      }
    } catch (_) {}
  }

  Future<void> _dismissTutorial() async {
    if (mounted) setState(() => _showTutorial = false);
    await PlayerTutorial.markSeen();
  }

  Future<void> _loadMyListState() async {
    try {
      final detail = (await DramaService.instance
              .fetchSeriesDetail(widget.series.id))
          .requireValue;
      if (!mounted || detail == null) return;
      setState(() => _inMyList = detail.isFavorite);
    } catch (_) {}
  }

  Future<void> _loadPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _speed = prefs.getDouble('player_speed') ?? 1.0;
        _bingeOn = prefs.getBool('player_binge') ?? false;
        _bgAudioOn = prefs.getBool('player_bg_audio') ?? false;
        final savedCaptionLang = prefs.getString('caption_lang');
        _captionLangSaved = savedCaptionLang != null;
        // No default here: whether the viewer's own language is offered is a
        // property of the episode, which is not known until playback loads.
        // EpisodePlayerScreen.defaultCaptionLang decides it there.
        _captionLang = savedCaptionLang ?? 'off';
        _captionFontSize = prefs.getString('caption_font_size') ?? 'medium';
      });
    } catch (_) {}
  }

  Future<void> _loadHistory() async {
    try {
      final history = (await DramaService.instance
              .fetchWatchHistory(limit: 100))
          .requireValue;
      if (!mounted) return;
      for (final e in history) {
        if (e.series.id != widget.series.id) continue;
        final epId = e.episodeId;
        if (epId == null) continue;
        if (e.completed) {
          _completedEpisodeIds.add(epId);
        } else if (e.positionSeconds > 0 &&
            !_resumeByEpisodeId.containsKey(epId)) {
          _resumeByEpisodeId[epId] = e.positionSeconds;
        }
      }
      // S5 (round 2): the history above carries only the LATEST episode per
      // series, so checkmarks/resume could only ever cover one episode.
      // Merge the per-episode progress for this series on top of it.
      final progress = (await DramaService.instance
              .fetchSeriesEpisodeProgress(widget.series.id))
          .requireValue;
      if (!mounted) return;
      for (final p in progress) {
        if (p.completed) {
          _completedEpisodeIds.add(p.episodeId);
          _resumeByEpisodeId.remove(p.episodeId);
        } else if (p.positionSeconds > 0) {
          _resumeByEpisodeId[p.episodeId] = p.positionSeconds;
        }
      }
      if (mounted) setState(() {});
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    // F2 (R9 F2): bank the position the moment the app leaves the
    // foreground — after this the process can be killed without dispose()
    // ever running. On return, retry any checkpoint the network dropped.
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      // Non-force: banks the position only if it moved since the last
      // checkpoint, and never invents a history row for an episode that
      // was opened but not played (e.g. backgrounding on a locked one).
      _queueCheckpoint();
    } else if (state == AppLifecycleState.resumed) {
      _retryPendingCheckpoint();
    }
    // Background audio ON = keep playing; OFF = pause when app goes inactive.
    if (_bgAudioOn) return;
    // In PiP the (still visible) activity reports paused — don't stop
    // playback for it, nor for the transition right after a PiP tap.
    if (_inPip) return;
    if (_pipIntentAt != null &&
        DateTime.now().difference(_pipIntentAt!) < const Duration(seconds: 2)) {
      return;
    }
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      final c = _controller;
      if (c != null && c.value.isInitialized && c.value.isPlaying) {
        // T1 repair: this is a deliberate pause (the viewer left the
        // app); the stall watchdog must not read a latched buffering
        // state as a dead stream while nobody is watching.
        _userPaused = true;
        c.pause();
      }
    }
  }

  bool _qaDriven = false;

  /// QA only: scripted swipes so the emulator run can show preload at work.
  void _qaDrive() {
    if (!QaAutopilot.enabled || _qaDriven) return;
    _qaDriven = true;
    final steps = <int>[1, -1, 1, 1];
    var at = 14;
    for (final d in steps) {
      Timer(Duration(seconds: at), () {
        if (!mounted) return;
        debugPrint('AUTOPILOT swipe ${d > 0 ? "next" : "back"} from index=$_index');
        _goToEpisode(_index + d, viaSwipe: true);
      });
      at += 9;
    }
  }

  Future<void> _load({Duration? seekTo}) async {
    final loadWatch = Stopwatch()..start();
    if (_episodes.isEmpty) return;
    final gen = ++_loadGen;
    _cancelAutoNext();
    _endHandled = false;
    _thiefPlayedSec = 0;
    _thiefLastTickMs = 0;
    _watchMs = 0;
    _watchFlushedMs = 0;
    _watchTickAtMs = 0;
    _watcherFired.clear();
    _watcherPending = false;
    _watcherPausedSince = false;
    _tickSecond = -1;
    _tickPlaying = null;
    _tickBuffering = null;
    _tickCaption = null;
    // F2: a fresh load clears the previous episode's stream-health and
    // checkpoint baselines (positions are per-episode).
    _lastPosition = Duration.zero;
    _stallSinceMs = 0;
    _stallLastPosMs = -1;
    _userPaused = false; // T1 repair: a fresh load is a fresh play intent
    _lastCheckpointPosSec = -1;
    _lastCheckpointAtMs = 0;
    _showResumeBanner = false;
    _resumeBannerSeconds = null;
    // A new episode starts its moments over; a retry of the same one does
    // not repeat what the companion already said.
    if (_momentsEpisodeId != _current.id) {
      _moments.reset();
      _momentsEpisodeId = _current.id;
    }
    _stashOrDisposeController();
    // A preload for a different episode than the one now loading is
    // worthless (episode skipped, language switched, retry, …) — drop
    // it. A preload FOR this episode survives to the adoption below.
    if (_preloadedController != null &&
        _preloadedIndex != _index &&
        _preloadedIndex != _index + 1) {
      _disposePreload();
    }
    if (_prevController != null &&
        _prevIndex != _index &&
        _prevIndex != _index - 1) {
      _disposePrev();
    }
    final episode = _current;
    HeroEvents.episodeStart(widget.series.id.toString(), episode.id.toString(), episode.episodeNumber);
    final access = DramaEntitlementService.instance.accessFor(episode, _isVip);
    setState(() {
      _access = access;
      _locked = access != EpisodeAccess.playable;
      _initializing = access == EpisodeAccess.playable;
      _loadFailed = false;
      _needsSignIn = false;
      _streamFailed = false;
      _bufferingNow = false;
      // Drop the previous episode's playback/captions immediately: while the
      // new episode loads, the quality/CC buttons and caption overlay must
      // not act on (or render) the old episode's data.
      _playback = null;
      _captionCues = const [];
    });

    if (access != EpisodeAccess.playable) {
      // After the frame: the Navigator has to be there, and _load runs from
      // initState as well as from an episode change.
      WidgetsBinding.instance.addPostFrameCallback((_) => _presentUnlockOffer());
      return;
    }
    // A playable episode closes any offer still up: this is the path an
    // unlock takes when it succeeds, and the path an episode change takes.
    _dismissUnlockOffer();

    // Playback payload (default URL + qualities + caption languages), with
    // the legacy single-URL fetch as fallback.
    final playback = await PlaybackService.instance
        .getPlayback(episode.id, lang: _selectedLang);
    if (!mounted || gen != _loadGen) return;
    _playback = playback;
    // HLS when the server published a ladder and this is not a dub; the signed
    // MP4 when it did not; the plain MP4 otherwise. See EpisodePlayback.streamUrl.
    var url = playback?.streamUrl(dubbed: _selectedLang != null);
    _qaLog('open kind=${playback?.isHlsActive(dubbed: _selectedLang != null) == true ? 'hls' : 'mp4'} '
        'lang=${_selectedLang ?? '-'} host=${Uri.tryParse(url ?? '')?.host ?? '-'} '
        'path=${Uri.tryParse(url ?? '')?.path ?? '-'}');
    if (url == null) {
      // Fallback single-URL fetch, with failure classification (SIM-A F3):
      // a 401 here means the caller has no usable session — surface the
      // sign-in prompt instead of the generic load failure.
      final res = await DramaService.instance
          .resolveEpisodeVideoUrl(episode.id, lang: _selectedLang);
      if (!mounted || gen != _loadGen) return;
      url = res.url;
      if (url == null && res.needsSignIn) {
        setState(() {
          _initializing = false;
          _needsSignIn = true;
        });
        return;
      }
    }
    if (!mounted || gen != _loadGen) return;
    if (_qualityLabel != 'Original' && playback != null) {
      url = playback.urlForLabel(_qualityLabel) ?? url;
    }
    if (url == null || url.isEmpty) {
      setState(() {
        _initializing = false;
        _loadFailed = true;
      });
      return;
    }

    // Resume position (only when no explicit seek was requested).
    Duration? resumeSeek;
    if (seekTo == null) {
      final saved = _resumeByEpisodeId[episode.id];
      if (saved != null && saved > 10) {
        resumeSeek = Duration(seconds: saved);
        _resumeBannerSeconds = saved;
      }
    }

    // Mini player: coming back to this episode from the mini bar. The
    // session still holds the controller that has been playing, so it is
    // adopted as-is - no fresh init, and no resume seek, because the stream
    // never stopped and its position is the truth.
    var ok = await _adoptSession();
    if (!ok) {
      // Round 5 (item 9): prefer the preloaded controller for this
      // episode when one is ready; fall back to a fresh init otherwise.
      ok = await _adoptPreloaded(seekTo: seekTo ?? resumeSeek);
    }
    if (!ok) {
      ok = await _initController(url,
          seekTo: seekTo ?? resumeSeek, autoPlay: true);
    }
    if (!ok || gen != _loadGen) return;
    _controllerIndex = _index;
    debugPrint('PLAYER index=$_index playing after ${loadWatch.elapsedMilliseconds} ms');
    _qaDrive();
    if (_resumeBannerSeconds != null && mounted) {
      setState(() => _showResumeBanner = true);
    }
    // Captions. A saved preference wins over everything. With nothing saved,
    // the viewer's own language is used only when this episode actually
    // offers that track, and English when it does not: choosing a language
    // the episode does not have applies nothing and reads as a broken switch.
    final offered = playback?.captionLanguages ?? const <String>[];
    if (_cfg.captionsEnabled) {
      if (!_captionLangSaved) {
        _captionLang = EpisodePlayerScreen.defaultCaptionLang(offered, null,
            burnedInLanguage: widget.series.burnedInLanguage);
      }
      if (_captionLang != 'off' && offered.contains(_captionLang)) {
        unawaited(_applyCaptionLang(_captionLang, persist: false));
      } else {
        _captionCues = const [];
      }
    } else {
      _captionCues = const [];
    }
    DramaService.instance.incrementView('episode', episode.id);
    unawaited(_maybePreloadNext());
  }

  /// Mini player: take the controller back from [PlaybackSession] when this
  /// screen is showing the episode the session holds. Returns false when the
  /// session is empty or belongs to another episode (in which case the stale
  /// session is closed, so the app never runs two controllers).
  Future<bool> _adoptSession() async {
    final pre = await PlaybackSession.instance.takeForPlayer(_current.id);
    if (pre == null) return false;
    if (!pre.value.isInitialized) {
      await pre.dispose();
      return false;
    }
    _controller = pre;
    _controllerIndex = _index;
    pre.addListener(_onTick);
    try {
      await pre.setPlaybackSpeed(_speed);
      await pre.play();
    } catch (_) {
      if (identical(_controller, pre)) _disposeController();
      return false;
    }
    if (mounted) {
      setState(() {
        _initializing = false;
        _loadFailed = false;
      });
    }
    return true;
  }

  /// Round 5 (item 9): adopt the preloaded controller for the current
  /// episode. Returns false on any mismatch/failure, in which case the
  /// caller falls back to a normal network init.
  Future<bool> _adoptPreloaded({Duration? seekTo}) async {
    VideoPlayerController? pre;
    var fromPrev = false;
    if (_prevController != null && _prevIndex == _index) {
      pre = _prevController;
      _prevController = null;
      _prevIndex = -1;
      fromPrev = true;
    } else if (_preloadedController != null && _preloadedIndex == _index) {
      pre = _preloadedController;
      _preloadedController = null;
      _preloadedIndex = -1;
    }
    if (pre == null) return false;
    debugPrint('PRELOAD adopt ep index=$_index from=${fromPrev ? "kept-previous" : "preloaded-next"}');
    if (!pre.value.isInitialized) {
      await pre.dispose();
      return false;
    }
    _controller = pre;
    pre.addListener(_onTick);
    try {
      await pre.setPlaybackSpeed(_speed);
      if (seekTo != null && seekTo > Duration.zero) {
        await pre.seekTo(seekTo);
      }
      await pre.play();
    } catch (_) {
      if (identical(_controller, pre)) _disposeController();
      return false;
    }
    if (mounted) {
      setState(() {
        _initializing = false;
        _loadFailed = false;
      });
    }
    return true;
  }

  /// Round 5 (item 9): best-effort preload of the NEXT episode —
  /// Wi-Fi/ethernet only (unknown connectivity counts as allowed),
  /// never for a locked episode, and every failure is silent: a failed
  /// preload must never affect the episode currently playing.
  Future<void> _maybePreloadNext() async {
    if (_preloading) return;
    final nextIndex = _index + 1;
    if (nextIndex >= _episodes.length) return;
    if (_preloadedController != null && _preloadedIndex == nextIndex) {
      return;
    }
    final next = _episodes[nextIndex];
    if (DramaEntitlementService.instance.accessFor(next, _isVip) !=
        EpisodeAccess.playable) {
      return;
    }
    try {
      final results = await Connectivity().checkConnectivity();
      final known =
          results.isNotEmpty && !results.contains(ConnectivityResult.none);
      final onUnmetered = results.contains(ConnectivityResult.wifi) ||
          results.contains(ConnectivityResult.ethernet);
      if (known && !onUnmetered) return; // mobile data → skip preload
    } catch (_) {
      // Connectivity unknown → treated as allowed.
    }
    if (!mounted || _index + 1 != nextIndex) return;
    _preloading = true;
    debugPrint('PRELOAD start next ep index=$nextIndex');
    try {
      // Resolve the URL exactly like _load() does (playback payload
      // first, stored quality applied, legacy single-URL fallback).
      final playback = await PlaybackService.instance
          .getPlayback(next.id, lang: _selectedLang);
      var url = playback?.streamUrl(dubbed: _selectedLang != null);
      if (url == null) {
        final res = await DramaService.instance
            .resolveEpisodeVideoUrl(next.id, lang: _selectedLang);
        url = res.url;
      }
      if (url == null || url.isEmpty) return;
      if (_qualityLabel != 'Original' && playback != null) {
        url = playback.urlForLabel(_qualityLabel) ?? url;
      }
      if (!mounted || _index + 1 != nextIndex) return;
      final controller = videoControllerFor(url);
      try {
        await controller.initialize();
      } catch (_) {
        await controller.dispose();
        return;
      }
      if (!mounted || _index + 1 != nextIndex) {
        await controller.dispose();
        return;
      }
      _disposePreload();
      _preloadedController = controller;
      _preloadedIndex = nextIndex;
      debugPrint('PRELOAD ready next ep index=$nextIndex (initialized, paused)');
      // Deliberately left paused at 0; _adoptPreloaded starts it.
    } catch (_) {
      // Silent by design.
    } finally {
      _preloading = false;
    }
  }

  /// Moves the live controller into the keep-alive slot when the user steps
  /// to a neighbouring episode (so stepping back is instant); otherwise
  /// disposes it as before.
  void _stashOrDisposeController() {
    final c = _controller;
    final idx = _controllerIndex;
    if (c != null &&
        c.value.isInitialized &&
        idx >= 0 &&
        (idx == _index - 1 || idx == _index + 1)) {
      c.removeListener(_onTick);
      c.pause();
      _controller = null;
      if (idx == _index + 1) {
        // stepped back: the episode we left is the next one, already warm
        _preloadedController?.dispose();
        _preloadedController = c;
        _preloadedIndex = idx;
      } else {
        _prevController?.dispose();
        _prevController = c;
        _prevIndex = idx;
        debugPrint('PRELOAD kept previous ep index=$idx alive');
      }
      return;
    }
    _disposeController();
  }

  void _disposePrev() {
    _prevController?.dispose();
    _prevController = null;
    _prevIndex = -1;
  }

  void _disposePreload() {
    _preloadedController?.dispose();
    _preloadedController = null;
    _preloadedIndex = -1;
  }

  Future<bool> _initController(String url,
      {Duration? seekTo, bool autoPlay = true}) async {
    final controller = videoControllerFor(url);
    _controller = controller;
    try {
      final ready = await boundedWait(controller.initialize(), _initBound);
      if (!ready) {
        debugPrint(
            'PLAYER init: no first frame in ${_initBound.inSeconds}s - showing the load error');
        if (mounted && identical(_controller, controller)) {
          setState(() {
            _initializing = false;
            _loadFailed = true;
          });
        }
        return false;
      }
      // A newer load/switch may have disposed this controller while it was
      // initializing. Bail out silently — touching state here (the old code
      // set _locked = true) corrupted the NEW episode's screen, and calling
      // addListener/play on a disposed controller throws.
      if (!identical(_controller, controller)) return false;
      controller.setLooping(false);
      controller.addListener(_onTick);
      await controller.setPlaybackSpeed(_speed);
      if (seekTo != null && seekTo > Duration.zero) {
        await controller.seekTo(seekTo);
      }
      if (autoPlay) {
        final playing = await boundedWait(controller.play(), _playBound);
        if (!playing) {
          debugPrint(
              'PLAYER init: play() did not return in ${_playBound.inSeconds}s - showing the load error');
          if (mounted && identical(_controller, controller)) {
            setState(() {
              _initializing = false;
              _loadFailed = true;
            });
          }
          return false;
        }
      }
      if (mounted) {
        setState(() {
          _initializing = false;
          _loadFailed = false;
        });
      }
      return true;
    } catch (_) {
      // Only the CURRENT controller's failure is a real load failure. A
      // stale controller throws because it was disposed mid-init — that is
      // not a lock and must not touch state at all.
      if (mounted && identical(_controller, controller)) {
        setState(() {
          _initializing = false;
          _loadFailed = true;
        });
      }
      return false;
    }
  }

  Future<void> _switchLanguage(String? lang) async {
    if (lang == _selectedLang) return;
    final pos = _controller?.value.position;
    setState(() => _selectedLang = lang);
    await _load(seekTo: pos);
  }

  Future<void> _switchQuality(String label) async {
    if (label == _qualityLabel) return;
    final playback = _playback;
    if (playback == null) return;
    // Against the HLS manifest the ladder is the player's to choose, and a
    // manual switch would have to seek to change it. Quality is left to
    // adaptive switching on purpose: a hitch mid-episode is a worse quality
    // event than a softer first second.
    if (playback.isHlsActive(dubbed: _selectedLang != null)) return;
    final url =
        label == 'Original' ? playback.videoUrl : playback.urlForLabel(label);
    if (url == null || url.isEmpty) return;
    final c = _controller;
    final pos = c?.value.position ?? Duration.zero;
    final wasPlaying = c?.value.isPlaying ?? true;
    setState(() {
      _qualityLabel = label;
      _initializing = true;
    });
    _disposeController();
    _disposePreload(); // preloaded URL carries the old quality
    _disposePrev();
    await _initController(url, seekTo: pos, autoPlay: wasPlaying);
  }

  /// One tap on the in-player rate control: next rate, applied to the live
  /// controller and remembered, exactly like the sheet's chips do.
  Future<void> _cycleSpeed() async {
    final next = EpisodePlayerScreen.nextQuickSpeed(_speed);
    setState(() => _speed = next);
    await _controller?.setPlaybackSpeed(next);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble('player_speed', next);
    } catch (_) {}
  }

  // --- Captions ---------------------------------------------------------------
  Future<void> _applyCaptionLang(String lang, {bool persist = true}) async {
    setState(() => _captionLang = lang);
    if (persist) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('caption_lang', lang);
      } catch (_) {}
    }
    if (lang == 'off') {
      if (mounted) setState(() => _captionCues = const []);
      return;
    }
    // Capture the episode this fetch belongs to: if the user switches
    // episode while the VTT is in flight, the late response must not land
    // on the new episode.
    final epId = _current.id;
    final vtt = await PlaybackService.instance.fetchCaptionVtt(epId, lang);
    if (!mounted || _current.id != epId) return;
    setState(() => _captionCues = vtt == null ? const [] : parseWebVtt(vtt));
  }

  String? get _activeCaption {
    if (!_cfg.captionsEnabled || _captionLang == 'off') return null;
    final c = _controller;
    if (c == null || !c.value.isInitialized || _captionCues.isEmpty) {
      return null;
    }
    return activeCaptionText(_captionCues, c.value.position);
  }

  // --- Playback tick / episode end --------------------------------------------
  void _onTick() {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    // F2 (R1 C2): a mid-playback error used to freeze the player forever —
    // this listener never read the controller's error state. Surface it
    // as a recoverable stream failure instead.
    if (c.value.hasError) {
      _onStreamError(c.value.errorDescription);
      return;
    }
    _lastPosition = c.value.position;
    if (QaBoot.capture) {
      final s = c.value.size;
      if (s != _qaSize && s.width > 0 && s.height > 0) {
        _qaSize = s;
        _qaLog('size=${s.width.round()}x${s.height.round()}');
      }
    }
    // F2: mirror buffering for the overlay. The S1 rebuild gate below
    // already keys on isBuffering, so the overlay updates with no extra
    // rebuilds.
    _bufferingNow = c.value.isBuffering;
    // Round 5: wakelock + native PiP state follow real play/pause
    // transitions only (this listener fires several times a second).
    final playingNow = c.value.isPlaying;
    if (playingNow != _sideEffectPlaying) {
      _sideEffectPlaying = playingNow;
      _syncPlaybackSideEffects(playingNow);
    }
    final pos = c.value.position.inSeconds;
    final dur = c.value.duration.inSeconds;
    // Item 11: the companion says one line at each moment of the episode.
    // Only while it is actually playing - a paused viewer reading a bubble
    // would be reading a comment about a scene that is not moving.
    if (playingNow && !c.value.isBuffering && dur > 0) {
      final line = _moments.poll(pos / dur);
      if (line != null && line.isNotEmpty && mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            // Above the scrubber while the controls are up, so the app's own
            // line about the episode ending does not cover the control that
            // says where you are in it. Controls hidden, the bottom is fine.
            showCompanionToast(context, line,
                bottomOffset: _toastOffsetAboveScrubber());
          }
        });
      }
    }
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    if (playingNow && !c.value.isBuffering) {
      final dt = nowMs - _thiefLastTickMs;
      // A gap over 2 s is a pause, a backgrounding or a stall: earns nothing.
      if (_thiefLastTickMs > 0 && dt > 0 && dt <= 2000) {
        _thiefPlayedSec += dt / 1000 * c.value.playbackSpeed;
      }
      _thiefLastTickMs = nowMs;
    } else {
      _thiefLastTickMs = 0;
    }
    // Missions: same rule, its own counter. A pause, a stall or a backgrounded
    // app leaves a gap in the ticks, and a gap earns nothing; a seek moves the
    // position without touching this.
    final watchNowMs = DateTime.now().millisecondsSinceEpoch;
    if (playingNow && !c.value.isBuffering) {
      if (_watchTickAtMs > 0) {
        final gap = watchNowMs - _watchTickAtMs;
        if (gap > 0 && gap < 2000) {
          final speed = c.value.playbackSpeed;
          _watchMs += (gap * (speed > 0 ? speed : 1.0)).round();
        }
      }
      _watchTickAtMs = watchNowMs;
    } else {
      _watchTickAtMs = 0;
    }
    // Flush every 15 s so today's minutes survive the app being killed, and so
    // the minutes mission moves while the player is still open.
    if (_watchMs - _watchFlushedMs >= 15000) {
      final delta = (_watchMs - _watchFlushedMs) ~/ 1000;
      _watchFlushedMs += delta * 1000;
      if (delta > 0) unawaited(WatchLog.instance.addPlayingSeconds(delta));
    }

    // Arena: one line per playback tick. The clock keeps its own delta and
    // credits only real playback, so this stays cheap and needs no timer.
    ArenaWatchClock.instance.onTick(
      episodeId: _current.id,
      seriesId: widget.series.id,
      positionMs: c.value.position.inMilliseconds,
      durationMs: c.value.duration.inMilliseconds,
      playing: playingNow,
      foreground: _foreground,
      speed: _speed,
    );
    // No ads in this build: EpisodeAds.onPosition used to run here, pausing
    // the player mid-episode for an AdMob interstitial.
    if (watcherMomentReached(
        pos, AppConfigService.instance.expWatcherSeconds, _watcherFired)) {
      _watcherPending = true;
    }
    if (_watcherPending) {
      if (!playingNow) {
        _watcherPausedSince = true;
      } else if (_watcherPausedSince) {
        _watcherPending = false;
        _watcherPausedSince = false;
      }
    }
    final atEnd = dur > 0 && pos >= dur - 1;
    if (atEnd && !_endHandled) {
      _endHandled = true;
      _completedEpisodeIds.add(_current.id);
      HeroEvents.episodeComplete(widget.series.id.toString(), _current.id.toString(), _current.episodeNumber);
      unawaited(CoinBubbleService.instance.onEpisodeComplete(
          seriesId: widget.series.id,
          episodeNumber: _current.episodeNumber));
      _record(completed: true);
      unawaited(ThiefRuntime.instance.episodeEnded(
        episodeId: _current.id.toString(),
        playedSeconds: _thiefPlayedSec,
        runtimeSeconds: dur.toDouble(),
      ));
      // Missions: one credit per episode per day, and only when 85% of the
      // runtime really played. Seek-to-the-end earns nothing.
      unawaited(WatchLog.instance.episodeFinished(
        episodeId: _current.id,
        seriesId: widget.series.id.toString(),
        worldId: _watchWorldId(),
        playedSeconds: _watchMs ~/ 1000,
        runtimeSeconds: dur > 0 ? dur : (_current.durationSeconds ?? 0),
      ));

      ArenaWatchClock.instance.onEpisodeComplete(
        episodeId: _current.id,
        seriesId: widget.series.id,
        runtimeSeconds:
            dur > 0 ? dur : (_current.durationSeconds ?? 0),
        // The same played figure the missions log gets one call above, so the
        // arena and the missions cannot disagree about what finished means.
        playedSeconds: _watchMs ~/ 1000,
      );
      _handleEpisodeEnd();
    }
    if (!mounted) return;
    // S1 (round 2): this used to setState on EVERY controller notification,
    // rebuilding the whole player subtree several times a second. The
    // scrubber (ChapterProgressBar / VideoProgressIndicator) listens to the
    // controller directly, so the rebuild only feeds second-granularity UI
    // (time label, skip-intro window), the play/buffering affordances, and
    // the caption line. Skip it when none of those changed since last tick.
    final caption = _activeCaption;
    if (pos == _tickSecond &&
        c.value.isPlaying == _tickPlaying &&
        c.value.isBuffering == _tickBuffering &&
        caption == _tickCaption) {
      return;
    }
    _tickSecond = pos;
    _tickPlaying = c.value.isPlaying;
    _tickBuffering = c.value.isBuffering;
    _tickCaption = caption;
    setState(() {}); // update scrubber / captions / chips
  }

  bool _showSeal = false;
  String? _sealTitle;

  /// Last episode finished: one gold seal per series, with sound.
  Future<void> _onSeriesFinished() async {
    unawaited(WatchLog.instance.seriesFinished(widget.series.id.toString()));
    final fresh = await SealBook.award(widget.series.id.toString());
    if (!fresh || !mounted) return;
    await LevelService().recordSeriesFinished();
    // The quest's target is resolved by QuestStore (the week's fillable genre,
    // held for the week), so finishing a series needs no catalogue fetch here.
    await QuestStore.onSeriesFinished(widget.series.genreId, DateTime.now());
    final n = (await SealBook.all()).length;
    AudioService.instance?.sfx('success');
    if (!mounted) return;
    setState(() {
      _showSeal = true;
      _sealTitle = n % 5 == 0
          ? SealBook.titleFor(n,
              localeName: Localizations.localeOf(context).languageCode)
          : null;
    });
    // Let the seal land first; the offer must not cover the celebration.
    Future.delayed(const Duration(milliseconds: 1600), _offerNextSeries);
  }

  /// Batch 2, item 3: finishing a series is a dead end today. One beat after
  /// the seal lands, offer the next series from the same genre. Nothing is
  /// invented: the pick comes from the catalogue's own genre list, ordered by
  /// views, and only when a different series exists.
  bool _nextOfferShown = false;

  Future<void> _offerNextSeries() async {
    if (!mounted || _nextOfferShown) return;
    final genreId = widget.series.genreId;
    if (genreId == null || genreId.isEmpty) return;
    // Next-series offer: a failed genre list simply makes no offer.
    final list = (await DramaService.instance
            .fetchSeriesByGenre(genreId, limit: 20, sort: 'views'))
        .valueOr(const []);
    if (!mounted || list.isEmpty) return;
    final next = pickNextSeries(list, widget.series.id);
    if (next == null) return;
    _nextOfferShown = true;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext);
        return SafeArea(
          child: Container(
            margin: const EdgeInsets.all(12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF15121B),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withOpacity(0.10)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  (AppLocalizations.of(sheetContext) ?? lookupAppLocalizations(const Locale('en'))).playerSeriesFinished,
                  style: theme.textTheme.labelMedium
                      ?.copyWith(color: Colors.white54, letterSpacing: 1.2),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        width: 78,
                        height: 108,
                        child: (next.coverImageUrl ?? '').isEmpty
                            ? const ColoredBox(color: Color(0xFF241F2E))
                            : Image.network(next.coverImageUrl!,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) =>
                                    const ColoredBox(color: Color(0xFF241F2E))),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            (AppLocalizations.of(sheetContext) ?? lookupAppLocalizations(const Locale('en'))).playerUpNext,
                            style: theme.textTheme.titleSmall?.copyWith(
                                color: const Color(0xFFE8C57A),
                                fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            next.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            [
                              if ((next.genreName ?? '').isNotEmpty)
                                next.genreName!,
                              (AppLocalizations.of(sheetContext) ?? lookupAppLocalizations(const Locale('en'))).detailEpisodesCount(next.totalEpisodes),
                            ].join('  ·  '),
                            style: theme.textTheme.bodySmall
                                ?.copyWith(color: Colors.white60),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () => Navigator.of(sheetContext).pop(),
                        child: Text((AppLocalizations.of(sheetContext) ?? lookupAppLocalizations(const Locale('en'))).playerNotNow,
                            style: TextStyle(color: Colors.white70)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          // Brand red, not gold: this is a primary action, and
                          // gold in this app means coins and rewards. The
                          // "Not now" beside it stays a plain text button, so
                          // there is exactly one accent on the sheet.
                          backgroundColor: AppTheme.primaryRed,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () {
                          Navigator.of(sheetContext).pop();
                          DramaNav.openSeries(context, next);
                        },
                        child: Text((AppLocalizations.of(sheetContext) ?? lookupAppLocalizations(const Locale('en'))).playerWatch),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _handleEpisodeEnd() {
    if (_sleepAtEpisodeEnd) {
      _sleepAtEpisodeEnd = false;
      _controller?.pause();
      if (mounted) {
        showAppToastInfo(context, (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).playerSleepTimerEndToast);
      }
      return;
    }
    // Round 5 (item 8): never auto-advance into a LOCKED episode — no
    // countdown, no silent jump; the ended state stays and the user
    // reaches the existing locked UX manually (Next button / swipe).
    final hasNext = _index < _episodes.length - 1;
    if (!hasNext) _onSeriesFinished();
    final nextPlayable = hasNext &&
        DramaEntitlementService.instance
                .accessFor(_episodes[_index + 1], _isVip) ==
            EpisodeAccess.playable;
    final action = decideNextEpisodeAction(
      hasNext: hasNext,
      nextPlayable: nextPlayable,
      bingeOn: _bingeOn,
      bingeFeatureOn: _cfg.feature('bingeMode'),
      autoNextFeatureOn: _cfg.feature('autoNext'),
    );
    switch (action) {
      case NextEpisodeAction.none:
        break;
      case NextEpisodeAction.playNow:
        _playNext();
      case NextEpisodeAction.countdown:
        _startAutoNext();
    }
  }

  void _startAutoNext() {
    final total = _cfg.autoNextCountdownSeconds;
    if (total <= 0) {
      _playNext();
      return;
    }
    LevelService().recordEpisodeWatched();
    final deadline = DateTime.now().add(Duration(seconds: total));
    setState(() {
      _showAutoNext = true;
      _autoNextSecondsLeft = total;
      _autoNextProgress = 1.0;
    });
    _autoNextTimer?.cancel();
    _autoNextTimer = Timer.periodic(const Duration(milliseconds: 100), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      final remaining = deadline.difference(DateTime.now());
      if (remaining <= Duration.zero) {
        t.cancel();
        _cancelAutoNext();
        _playNext();
        return;
      }
      setState(() {
        _autoNextSecondsLeft = (remaining.inMilliseconds / 1000).ceil();
        _autoNextProgress =
            (remaining.inMilliseconds / (total * 1000)).clamp(0.0, 1.0);
      });
    });
  }

  void _cancelAutoNext() {
    _autoNextTimer?.cancel();
    _autoNextTimer = null;
    if (_showAutoNext && mounted) setState(() => _showAutoNext = false);
    _showAutoNext = false;
  }

  // --- Sleep timer --------------------------------------------------------------
  String? get _sleepChipLabel {
    if (_sleepAtEpisodeEnd) return (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).playerSleepEndLabel;
    final d = _sleepDeadline;
    if (d == null) return null;
    final remaining = d.difference(DateTime.now());
    if (remaining.isNegative) return null;
    final m = remaining.inMinutes;
    final s = remaining.inSeconds.remainder(60).toString().padLeft(2, '0');
    return (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).playerSleepRemaining('$m:$s');
  }

  void _setSleepTimer(int? minutes, {bool atEpisodeEnd = false}) {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    setState(() {
      _sleepAtEpisodeEnd = atEpisodeEnd;
      _sleepSelectedMinutes = minutes;
      _sleepDeadline = minutes == null
          ? null
          : DateTime.now().add(Duration(minutes: minutes));
    });
    if (minutes != null) {
      _sleepTimer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) {
          t.cancel();
          return;
        }
        final d = _sleepDeadline;
        if (d == null || DateTime.now().isAfter(d)) {
          t.cancel();
          unawaited(_expireSleepTimer());
        } else {
          setState(() {});
        }
      });
    }
  }

  Future<void> _expireSleepTimer() async {
    if (_sleepFading) return;
    _sleepFading = true;
    setState(() {
      _sleepDeadline = null;
      _sleepSelectedMinutes = null;
    });
    final c = _controller;
    // S6 (round 2): the fade takes ~2.2s. If the user switches episode
    // mid-fade, the captured controller is disposed and the fade must stop
    // — the NEW episode is not ours to pause or re-volume. And the restore
    // target is the user's edge-HUD volume (_volumeLevel), not a hard-coded
    // 1.0 that silently undid their volume setting.
    final gen = _loadGen;
    bool stale() => gen != _loadGen || !identical(_controller, c);
    var paused = false;
    try {
      if (c != null && c.value.isInitialized) {
        for (var i = 10; i >= 0; i--) {
          if (stale()) return;
          await c.setVolume(i / 10);
          await Future<void>.delayed(const Duration(milliseconds: 200));
        }
        if (stale()) return;
        await c.pause();
        paused = true;
        await c.setVolume(_volumeLevel);
      }
    } catch (_) {
      // A disposed controller throws mid-fade; that path is the stale case
      // above and needs no recovery.
    } finally {
      _sleepFading = false;
    }
    if (paused && mounted) {
      showAppToastInfo(context, (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).playerSleepTimerPaused);
    }
  }

  /// The world this playback belongs to. Classic is a world too, so Classic
  /// viewers earn the same missions; a screen with no character service counts
  /// as Classic rather than crashing the player.
  String _watchWorldId() {
    try {
      return context.read<CharacterService>().current?.id ??
          CharacterService.classicId;
    } catch (_) {
      return CharacterService.classicId;
    }
  }

  /// F2 (R1 M2 / R9 F2): queue a watch-progress checkpoint for the current
  /// episode. The position is captured synchronously, so the post never
  /// depends on the controller still being alive when it runs. Posts are
  /// serialized through [_checkpointChain] (never out of order), and a
  /// failed post stays in [_pendingCheckpoint] and is retried at the next
  /// opportunity (health tick, foreground return) instead of vanishing —
  /// recordWatch is best-effort and swallows network errors.
  void _queueCheckpoint({bool completed = false, bool force = false}) {
    if (_episodes.isEmpty) return;
    final ep = _current;
    final c = _controller;
    final live = c != null && c.value.isInitialized;
    final posSec =
        live ? c.value.position.inSeconds : _lastPosition.inSeconds;
    final durSec =
        live ? c.value.duration.inSeconds : (ep.durationSeconds ?? 0);
    if (posSec <= 0 && !completed && !force) return;
    final job = (
      episodeId: ep.id,
      episodeNumber: ep.episodeNumber,
      positionSeconds: posSec,
      durationSeconds: durSec,
      // Once the end-of-episode handler has fired for this episode, every
      // later progress record for it (episode switch, dispose) must keep
      // completed = true: the server's watch-history upsert overwrites the
      // flag verbatim, so a plain progress post used to resurrect finished
      // episodes in Continue Watching and drop their watched checkmarks.
      completed: completed || _endHandled,
    );
    if (!force && !completed) {
      if (job == _pendingCheckpoint) return; // already queued for retry
      if (_pendingCheckpoint == null && posSec == _lastCheckpointPosSec) {
        return; // nothing new to bank
      }
    }
    _pendingCheckpoint = job;
    // T1 repair: enqueue exactly once — if the identical job is already
    // sitting in the chain, its queued run posts the same values.
    if (_enqueuedCheckpoints.add(job)) {
      _checkpointChain = _checkpointChain.then((_) => _runCheckpoint(job));
    }
  }

  Future<void> _runCheckpoint(_Checkpoint job) async {
    _checkpointInFlight = true;
    try {
      final ok = (await DramaService.instance.recordWatch(
        seriesId: widget.series.id,
        episodeId: job.episodeId,
        episodeNumber: job.episodeNumber,
        positionSeconds: job.positionSeconds,
        durationSeconds: job.durationSeconds,
        completed: job.completed,
      )).isSuccess;
      if (ok) {
        _lastCheckpointPosSec = job.positionSeconds;
        _lastCheckpointAtMs = DateTime.now().millisecondsSinceEpoch;
        if (_pendingCheckpoint == job) _pendingCheckpoint = null;
      }
      // On failure the job stays pending; see _retryPendingCheckpoint.
    } finally {
      _checkpointInFlight = false;
      _enqueuedCheckpoints.remove(job);
    }
  }

  void _retryPendingCheckpoint() {
    final pending = _pendingCheckpoint;
    if (pending == null || _checkpointInFlight) return;
    // T1 repair: if the job is already sitting in the chain — e.g. the
    // health tick and the lifecycle-resumed call land in the same turn,
    // before the chain callback runs and sets _checkpointInFlight — do
    // not append it a second time.
    if (!_enqueuedCheckpoints.add(pending)) return;
    _checkpointChain = _checkpointChain.then((_) => _runCheckpoint(pending));
  }

  /// Records the current episode's progress. Callers that awaited this
  /// (episode end) still get an in-order, attempted post; dispose() cannot
  /// await, but the queued chain only needs the API client — not this
  /// widget or the controller — so the dispose-time record is no longer a
  /// fire-and-forget race against teardown (R9 F2).
  Future<void> _record({bool completed = false}) async {
    _queueCheckpoint(completed: completed, force: true);
    await _checkpointChain;
  }

  /// F2: 2-second watchdog. Catches what the controller listener cannot:
  /// a stream that errors or stalls without further notifications, and
  /// runs the periodic (~10 s) progress checkpoint.
  void _healthTick() {
    if (!mounted) return;
    final c = _controller;
    if (c == null ||
        !c.value.isInitialized ||
        _locked ||
        _loadFailed ||
        _needsSignIn ||
        _initializing) {
      _stallSinceMs = 0;
      _stallLastPosMs = -1;
      return;
    }
    if (_streamFailed || _recovering) return;
    if (c.value.hasError) {
      _onStreamError(c.value.errorDescription);
      return;
    }
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final posMs = c.value.position.inMilliseconds;
    // A stall = the position stops advancing while the stream should be
    // moving: buffering, or "playing" with a frozen decoder. A user pause
    // is NOT a stall — including a pause during buffering, which leaves
    // isBuffering latched true over a frozen position and used to trip
    // the recovery overlay over a deliberately paused video (T1 repair).
    // While [_userPaused] the stall clock is held reset, so resuming
    // starts a fresh stall window.
    if (_userPaused) {
      _stallLastPosMs = posMs;
      _stallSinceMs = nowMs;
    } else {
      final stuck = c.value.isBuffering ||
          (c.value.isPlaying && posMs <= _stallLastPosMs);
      if (posMs != _stallLastPosMs || !stuck) {
        _stallLastPosMs = posMs;
        _stallSinceMs = nowMs;
      } else if (nowMs - _stallSinceMs >= _stallTimeout.inMilliseconds) {
        _onStreamError('The stream stalled and did not recover.');
        return;
      }
    }
    // Periodic checkpoint + retry of a dropped one.
    _retryPendingCheckpoint();
    if (nowMs - _lastCheckpointAtMs >= _checkpointInterval.inMilliseconds) {
      _queueCheckpoint();
    }
  }

  /// F2 (R1 C2): the stream died after playback started. Pause, bank the
  /// progress reached, and show the recovery overlay; [_retryStream]
  /// resumes at [_lastPosition].
  void _onStreamError(String? description) {
    // C2 (d): the platform error string is consumed here — logged for
    // debugging, never shown to the viewer (the recovery overlay uses
    // fixed copy). It used to be stashed in a write-only field.
    debugPrint('[Player] stream error: $description');
    if (_streamFailed || _recovering) return;
    final c = _controller;
    if (c != null && c.value.isInitialized) {
      _lastPosition = c.value.position;
      unawaited(c.pause().then((_) {}, onError: (_) {}));
    }
    // T1 repair: bank the progress reached — but only if any was
    // reached. force:true bypasses the posSec <= 0 guard in
    // _queueCheckpoint, so a stream that errored before playback had
    // actually started used to fabricate a 0-progress history row for
    // an episode the viewer never watched. _lastPosition was just
    // synced from the controller above (and is the fallback
    // _queueCheckpoint itself reads when the controller is gone), so
    // it is the right quantity to test.
    _queueCheckpoint(force: _lastPosition > Duration.zero);
    if (!mounted) return;
    setState(() {
      _streamFailed = true;
      _bufferingNow = false;
    });
  }

  /// F2: recovery for a mid-playback stream failure — a full reload that
  /// seeks back to the last known position instead of restarting the
  /// episode. If the reload itself fails, the existing initial-load error
  /// overlay takes over.
  Future<void> _retryStream() async {
    if (_recovering) return;
    _recovering = true;
    final resumeAt = _lastPosition;
    if (mounted) {
      setState(() {
        _streamFailed = false;
      });
    }
    try {
      await _load(seekTo: resumeAt > Duration.zero ? resumeAt : null);
    } finally {
      _recovering = false;
    }
  }

  void _playNext() {
    if (_index < _episodes.length - 1) {
      _goToEpisode(_index + 1);
    }
  }

  void _goToEpisode(int index, {bool viaSwipe = false}) {
    if (index == _index || index < 0 || index >= _episodes.length) return;
    _record();
    setState(() => _index = index);
    _load();
    // No ads on episode change, and no ads mid-episode either: this build has
    // no ad SDK in it.
    if (viaSwipe) {
      _haptic();
      final ep = _episodes[index];
      _swipeToastTimer?.cancel();
      setState(
          () => _swipeToast = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).playerEpisodeTitleLabel(ep.episodeNumber, ep.displayTitle));
      _swipeToastTimer = Timer(const Duration(milliseconds: 1600), () {
        if (mounted) setState(() => _swipeToast = null);
      });
    }
  }

  void _playAt(int index) {
    if (index == _index) return;
    _goToEpisode(index);
    Navigator.of(context).maybePop(); // close episode sheet if open
  }

  /// Drops the cached series detail so every screen showing this series
  /// re-reads its lock state from the API.
  void _invalidateSeriesCaches() {
    ref.invalidate(seriesDetailProvider(widget.series.id));
    // A coin unlock changed the balance — keep the Rewards tab / any coin
    // balance reader from showing the pre-unlock amount.
    ref.invalidate(rewardsProvider);
    ref.invalidate(coinBalanceProvider);
  }

  Future<void> _handleUnlock() async {
    // The lock overlay stays visible during the network call, so without
    // this guard a double-tap fires two unlock POSTs (double coin charge /
    // stacked paywalls).
    if (_unlocking) return;
    _unlocking = true;
    _unlockingNotifier.value = true;
    try {
      if (_access == EpisodeAccess.vipRequired) {
        final nowVip = await DramaEntitlementService.instance
            .presentPaywall(context, trigger: 'drama_episode');
        if (nowVip && mounted) {
          _invalidateSeriesCaches();
          _load();
        }
        return;
      }
      // Strict sequential unlocking: the previous episode must be unlocked
      // first, even when the balance would cover this one.
      if (HeroConfig.sequentialUnlock && !_isVip && _index > 0 && _episodes[_index - 1].isLocked) {
        if (mounted) _showUnlockPreviousFirst(_episodes[_index - 1]);
        return;
      }
      // Both numbers are local, so ask them before the network. Without this
      // the press with a short balance waited out the connect attempt and
      // then said "Could not unlock", and the shortfall dialog - the one that
      // says how many coins are missing - could not be reached at all. The
      // balance is read exactly as the header chip reads it, so the number in
      // the dialog is the number on screen.
      final cost = _current.coinCost;
      // Only when the balance is actually known: a null feed and a null
      // profile are not a balance of zero, and inventing one would block a
      // user who can pay. Both sources are what the header chip reads.
      final known = MockApi.balanceFeed.value ??
          context.read<UserProvider>().user?.coinBalance;
      if (cost > 0 && known != null && known < cost) {
        if (mounted) _showInsufficientCoins(null);
        return;
      }
      // Coin unlock
      HeroEvents.unlockAttempt(_current.id.toString(), _current.coinCost);
      final res = await DramaService.instance.unlockEpisode(_current.id);
      // The map shape this flow has always consumed: the server's own map
      // on success; on failure a map rebuilt from the typed ApiError,
      // carrying the same code/message the service used to embed.
      final Map<String, dynamic> resMap = res.fold(
        onSuccess: (m) => m,
        onFailure: (e) => {
          'success': false,
          if (e.code != null) 'code': e.code,
          'message': e.message,
        },
      );
      if (resMap['success'] == true) {
        HeroEvents.unlockSuccess(_current.id.toString(), _current.coinCost);
        if (mounted) {
          HapticsService.instance.success();
          // The offer comes down first, then the confirmation. A SnackBar is
          // painted by the Scaffold underneath it, so showing it while the
          // offer was up was D33: the purchase went through, the coins were
          // debited, the tree held "Episode unlocked" and the user saw the
          // same offer.
          _dismissUnlockOffer();
          showAppToastSuccess(context, (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).playerEpisodeUnlocked);
          context.read<UserProvider>().refreshUserInBackground();
        }
        final fresh = (await DramaService.instance
                .fetchEpisode(_current.id, seriesId: widget.series.id))
            .valueOrNull;
        if (!mounted) return;
        _episodes[_index] = fresh ?? _current.copyWith(isUnlocked: true);
        _invalidateSeriesCaches();
        _load();
      } else if (resMap['code'] == 'PREVIOUS_LOCKED') {
        if (mounted && _index > 0) _showUnlockPreviousFirst(_episodes[_index - 1]);
      } else if (resMap['code'] == 'INSUFFICIENT_COINS') {
        // Was a dead-end toast before: now a dialog with the exact
        // shortfall and an "Earn coins" action into the Rewards tab.
        if (mounted) {
          _showInsufficientCoins(resMap['message'] as String?);
        }
      } else {
        if (mounted) showAppToastError(context, (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).playerCouldNotUnlock);
      }
    } finally {
      _unlocking = false;
      _unlockingNotifier.value = false;
    }
  }

  /// Sequential rule dialog: says plainly why, and jumps to the earlier episode.
  void _showUnlockPreviousFirst(EpisodeModel prev) {
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    showDialog<void>(
      context: context,
      // D32: the paragraph was cut mid-line at 320x568/200% - "(400 coins)"
      // was sliced and the last sentence was in the tree and never painted -
      // because the dialog had no bounded height and no scroll. Same shape as
      // the delete dialog now: one scrollable region, a footer the content
      // cannot reach, actions that are always there.
      builder: (ctx) => DialogBody(
        title: Text(l10n.playerUnlockInOrderTitle),
        content: Text(
          l10n.playerUnlockInOrderBody(_current.episodeNumber, prev.episodeNumber, prev.episodeNumber, prev.coinCost),
          style: const TextStyle(color: Colors.white70, fontFamily: AppType.bodyFamily, fontFamilyFallback: AppType.fallback),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(l10n.playerLater)),
          FilledButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              setState(() => _index = _index - 1);
              _load();
            },
            child: Text(l10n.playerGoToEpisode(prev.episodeNumber)),
          ),
        ],
      ),
    );
  }

  /// Insufficient-coins dialog: how many coins the user is short (computed
  /// from the episode cost and the displayed balance; the server's own
  /// message — "Need N coins, balance is B" — is the fallback when the
  /// local numbers can't produce a shortfall) plus an Earn-coins action.
  void _showInsufficientCoins(String? serverMessage) {
    final cost = _current.coinCost;
    // The same two numbers the pre-check compared, so the dialog cannot
    // disagree with the press that opened it.
    final balance = MockApi.balanceFeed.value ??
        context.read<UserProvider>().user?.coinBalance ??
        0;
    final shortfall = cost - balance;
    final body = shortfall > 0
        ? (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).playerInsufficientCoinsBody(shortfall, cost, balance)
        : (serverMessage != null && serverMessage.isNotEmpty
            ? serverMessage
            : (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).playerEarnMoreCoinsBody);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.backgroundDark,
        title: Text((AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))).playerNotEnoughCoinsTitle,
            style: const TextStyle(color: Colors.white, fontFamily: AppType.bodyFamily, fontFamilyFallback: AppType.fallback)),
        content: Text(body, style: const TextStyle(color: Colors.white70, fontFamily: AppType.bodyFamily, fontFamilyFallback: AppType.fallback)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text((AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))).playerLater),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _goEarnCoins();
            },
            child: Text((AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))).playerEarnCoins),
          ),
        ],
      ),
    );
  }

  /// Leave the player and land on the Rewards tab of the main shell.
  void _goEarnCoins() {
    Navigator.of(context).popUntil((route) => route.isFirst);
    TabRouter.goTo(TabRouter.rewards);
  }

  // --- Smart back (round 5, item 5a/5d) ---------------------------------------
  /// Single entry point for every back intent in the player (system
  /// back via PopScope, the top-bar back button, the lock overlay's
  /// Back button):
  ///   * screen locked → stay, with a hint;
  ///   * unlock/purchase in flight → ask first;
  ///   * controls hidden (immersive) → first back just reveals them;
  ///   * otherwise → leave.
  void _onBackIntent() {
    if (_controlsLocked) {
      showAppToastInfo(
          context, (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).playerScreenLockedHint);
      return;
    }
    if (_unlocking) {
      _confirmExitDuringUnlock();
      return;
    }
    if (!_controlsVisible) {
      setState(() => _controlsVisible = true);
      return;
    }
    _exitPlayer();
  }

  void _exitPlayer() {
    // The offer is a route above this one: pop it first, or the pop below
    // lands on the offer and the player stays.
    _dismissUnlockOffer();
    _handOffToMini();
    setState(() => _allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).maybePop();
    });
  }

  /// Leaves the episode playing in the mini bar instead of ending it.
  ///
  /// Only a live, healthy stream is handed over: a locked episode, a failed
  /// load, a dead stream or an unfinished unlock has nothing worth keeping,
  /// and those exits behave exactly as they did before. The preload and the
  /// kept-previous controller are dropped here so exactly one controller
  /// survives the screen.
  void _handOffToMini() {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    if (_locked || _loadFailed || _needsSignIn || _streamFailed) return;
    if (_episodes.isEmpty) return;
    final episode = _current;
    c.removeListener(_onTick);
    _controller = null;
    _controllerIndex = -1;
    _handedOff = true;
    _disposePreload();
    _disposePrev();
    PlaybackSession.instance.handoff(
      controller: c,
      episodeId: episode.id,
      seriesId: widget.series.id,
      seriesTitle: widget.series.title,
      episodeLabel: 'EP ${episode.episodeNumber}',
      series: widget.series,
      episodes: _episodes,
      index: _index,
    );
  }

  void _confirmExitDuringUnlock() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.backgroundDark,
        title: Text((AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))).playerPurchaseInProgressTitle,
            style: const TextStyle(color: Colors.white, fontFamily: AppType.bodyFamily, fontFamilyFallback: AppType.fallback)),
        content: Text(
          (AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))).playerPurchaseInProgressBody,
          style: const TextStyle(color: Colors.white70, fontFamily: AppType.bodyFamily, fontFamilyFallback: AppType.fallback),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text((AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))).playerStay),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _exitPlayer();
            },
            child: Text((AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))).playerLeaveAnyway),
          ),
        ],
      ),
    );
  }

  void _disposeController() {
    _controller?.removeListener(_onTick);
    _controller?.dispose();
    _controller = null;
  }

  @override
  void dispose() {
    // Mini player: the session owns the audio focus now, so the screen does
    // not hand it back on the way out. The bar releases it when it closes.
    if (!_handedOff) _audioHook(false);
    WidgetsBinding.instance.removeObserver(this);
    _autoNextTimer?.cancel();
    _sleepTimer?.cancel();
    _hudTimer?.cancel();
    _swipeToastTimer?.cancel();
    _healthTimer?.cancel();
    _rippleAnim.dispose();
    _unlockingNotifier.dispose();
    if (_episodes.isNotEmpty) _record();
    unawaited(ArenaWatchClock.instance.flush());
    _disposeController();
    _disposePreload();
    _disposePrev();
    // Round 5 teardown: release the wakelock, clear the native PiP
    // state, drop player-only content protection, and restore the
    // app-wide edge-to-edge system UI (mirrors main.dart).
    unawaited(WakelockService.instance.release());
    unawaited(PlayerPlatformService.instance
        .setPlaybackState(playing: false, aspectRatio: 9 / 16));
    final level = LuxurySettingsService.instance.protectionLevel;
    if (ContentProtectionService.releasesOnPlayerExit(level)) {
      unawaited(ContentProtectionService.instance.setSecure(false));
    }
    _captureSub?.cancel();
    _screenshotSub?.cancel();
    PlayerPlatformService.instance.setPipModeListener(null);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarContrastEnforced: false,
    ));
    super.dispose();
  }

  // --- Gestures -----------------------------------------------------------------
  // v1 shows no social surface in the player. A like count of 0 or 1 on the
  // viewer's own device reads as other people's activity, and a comment box
  // that only ever talks to itself reads as a comment thread. Both are gone
  // until there are real users behind them.


  void _onDoubleTapDown(TapDownDetails d, Size size) {
    _doubleTapFraction =
        size.width == 0 ? 0.5 : (d.globalPosition.dx / size.width);
  }

  void _onDoubleTap() {
    if (_controlsLocked) return;
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    if (!_cfg.feature('doubleTapSeek')) return;
    final forward = _doubleTapFraction >= 0.5;
    final delta = Duration(seconds: forward ? 10 : -10);
    var target = c.value.position + delta;
    if (target < Duration.zero) target = Duration.zero;
    if (target > c.value.duration) target = c.value.duration;
    c.seekTo(target);
    _haptic();
    setState(() {
      _rippleForward = forward;
      _rippleLabel = forward ? '+10s' : '−10s';
      _showRipple = true;
    });
    _rippleAnim.forward(from: 0);
  }

  void _onLongPressStart() {
    if (!_cfg.feature('longPress2x') || _controlsLocked) return;
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    _speedBeforeLongPress = _speed;
    c.setPlaybackSpeed(2.0);
    setState(() => _show2xBadge = true);
  }

  void _onLongPressEnd() {
    if (!_show2xBadge) return;
    final c = _controller;
    c?.setPlaybackSpeed(_speedBeforeLongPress ?? _speed);
    _speedBeforeLongPress = null;
    setState(() => _show2xBadge = false);
  }

  void _onVerticalDragStart(DragStartDetails d, Size size) {
    _dragStartY = d.globalPosition.dy;
    _dragTotalDy = 0;
    _dragStartXFraction =
        size.width == 0 ? 0.5 : (d.globalPosition.dx / size.width);
    if (_cfg.feature('edgeBrightnessVolume') && _dragStartXFraction <= 0.15) {
      _dragMode = 'volume';
      _dragStartEdgeValue = _volumeLevel;
    } else if (_cfg.feature('edgeBrightnessVolume') &&
        _dragStartXFraction >= 0.85) {
      _dragMode = 'brightness';
      _dragStartEdgeValue = _brightnessLevel;
    } else {
      _dragMode = 'swipe';
    }
  }

  void _onVerticalDragUpdate(DragUpdateDetails d) {
    _dragTotalDy = d.globalPosition.dy - _dragStartY;
    if (_dragMode == 'swipe' || _controlsLocked) return;
    final value = (_dragStartEdgeValue - _dragTotalDy / 300).clamp(0.0, 1.0);
    if (_dragMode == 'brightness') {
      _brightnessLevel = value;
      unawaited(_applyBrightness(value));
      _showHud(EdgeHudKind.brightness, value);
    } else {
      _volumeLevel = value;
      unawaited(_applyVolume(value));
      _showHud(EdgeHudKind.volume, value);
    }
  }

  Future<void> _applyBrightness(double value) async {
    final ok = await PlayerPlatformService.instance.setBrightness(value);
    if (!ok && mounted) {
      // Fallback: dim overlay over the video.
      setState(() => _dimOpacity = (1 - value) * 0.7);
    } else if (mounted && _dimOpacity != 0) {
      setState(() => _dimOpacity = 0);
    }
  }

  Future<void> _applyVolume(double value) async {
    final ok = await PlayerPlatformService.instance.setVolume(value);
    if (!ok) {
      // Fallback: drive the player's own volume.
      try {
        await _controller?.setVolume(value);
      } catch (_) {}
    }
  }

  void _showHud(EdgeHudKind kind, double value) {
    _hudTimer?.cancel();
    setState(() {
      _hudKind = kind;
      _hudValue = value;
      _hudVisible = true;
    });
    _hudTimer = Timer(const Duration(milliseconds: 800), () {
      if (mounted) setState(() => _hudVisible = false);
    });
  }

  void _onVerticalDragEnd(DragEndDetails d) {
    if (_dragMode != 'swipe') return;
    if (!_cfg.feature('swipeNextEpisode') || _controlsLocked) return;
    if (_dragTotalDy <= -60) {
      if (_index < _episodes.length - 1) {
        _goToEpisode(_index + 1, viaSwipe: true);
      }
    } else if (_dragTotalDy >= 60) {
      if (_index > 0) _goToEpisode(_index - 1, viaSwipe: true);
    }
  }

  Future<void> _enterPip() async {
    _pipIntentAt = DateTime.now();
    final ok = await PlayerPlatformService.instance.enterPip();
    if (!ok && mounted) {
      showAppToastInfo(context, (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).playerPipNotSupported);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    _scheduleSkipMeasure();
    if (_episodes.isEmpty) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.movie_outlined,
                    color: Colors.white54, size: 56),
                SizedBox(height: 2.h),
                Text(l10n.playerNoEpisodes,
                    style: TextStyle(color: Colors.white, fontSize: 15)),
                SizedBox(height: 2.h),
                TextButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  child: Text(l10n.backLabel,
                      style: const TextStyle(color: Colors.white70)),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final c = _controller;
    final size = MediaQuery.of(context).size;
    final caption = _activeCaption;
    return PopScope(
      canPop: _allowPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBackIntent();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: GestureDetector(
          onTap: () {
            if (_controlsLocked) return;
            setState(() => _controlsVisible = !_controlsVisible);
          },
          onDoubleTapDown: (d) => _onDoubleTapDown(d, size),
          onDoubleTap: _onDoubleTap,
          onLongPressStart: (_) => _onLongPressStart(),
          onLongPressEnd: (_) => _onLongPressEnd(),
          onLongPressCancel: _onLongPressEnd,
          onVerticalDragStart: (d) => _onVerticalDragStart(d, size),
          onVerticalDragUpdate: _onVerticalDragUpdate,
          onVerticalDragEnd: _onVerticalDragEnd,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Video / poster
              if (c != null && c.value.isInitialized)
                // Portrait video fills the whole screen edge to edge (cover);
                // a landscape clip is letterboxed so nothing is cropped away.
                (c.value.aspectRatio > 0 && c.value.aspectRatio <= 1.0)
                    ? SizedBox.expand(
                        child: FittedBox(
                          fit: BoxFit.cover,
                          clipBehavior: Clip.hardEdge,
                          child: SizedBox(
                            width: c.value.size.width,
                            height: c.value.size.height,
                            child: VideoPlayer(c),
                          ),
                        ),
                      )
                    : Center(
                        child: AspectRatio(
                          aspectRatio: c.value.aspectRatio == 0
                              ? 9 / 16
                              : c.value.aspectRatio,
                          child: VideoPlayer(c),
                        ),
                      )
              else
                // Hero pair with the series detail hero (round 5, item
                // 11): same tag, so detail → player animates the poster.
                Hero(
                  tag: 'series-poster-${widget.series.id}',
                  child: _PosterBackdrop(
                      url: _current.thumbnailUrl ?? widget.series.posterUrl),
                ),

              // Dashboard blur segments (per episode, from second X to Y).
              if (c != null &&
                  c.value.isInitialized &&
                  (_playback?.blurSegments.isNotEmpty ?? false))
                Positioned.fill(
                  child: BlurSegmentsOverlay(
                    listenable: c,
                    positionOf: () => c.value.position,
                    segments: _playback!.blurSegments,
                  ),
                ),

              // Brightness fallback dim overlay
              if (_dimOpacity > 0)
                IgnorePointer(
                  child: ColoredBox(
                      color: Colors.black.withValues(alpha: _dimOpacity)),
                ),

              if (_initializing)
                const Center(
                    child: CircularProgressIndicator(color: Colors.white)),

              // F2: buffering is a visible state, not a silently frozen
              // frame. Shown only while playback is otherwise healthy —
              // the error overlays below take precedence.
              if (!_initializing &&
                  !_locked &&
                  !_loadFailed &&
                  !_needsSignIn &&
                  !_streamFailed &&
                  _bufferingNow)
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(color: Colors.white),
                      const SizedBox(height: 12),
                      Text(
                          (AppLocalizations.of(context) ??
                                  lookupAppLocalizations(const Locale('en')))
                              .playerBuffering,
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 13)),
                    ],
                  ),
                ),

              // Double-tap seek ripple
              if (_showRipple && _cfg.feature('doubleTapSeek'))
                Positioned.fill(
                  child: IgnorePointer(
                    child: Align(
                      alignment: _rippleForward
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: 10.w),
                        child: SeekRipple(
                          label: _rippleLabel,
                          isForward: _rippleForward,
                          animation: _rippleAnim,
                        ),
                      ),
                    ),
                  ),
                ),

              // 2x badge
              if (_show2xBadge)
                Positioned(
                  top: 9.h,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Container(
                      padding: EdgeInsets.symmetric(
                          horizontal: 3.w, vertical: 0.6.h),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Text('2×',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w800)),
                    ),
                  ),
                ),

              // Swipe toast chip
              if (_swipeToast != null)
                Center(
                  child: Container(
                    padding:
                        EdgeInsets.symmetric(horizontal: 4.w, vertical: 1.h),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(_swipeToast!,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w700)),
                  ),
                ),

              // Edge HUD
              if (_hudVisible && _hudKind != null)
                EdgeHud(kind: _hudKind!, value: _hudValue),

              // Scrims, so white chrome and the caption do not sit on
              // whatever the video happens to be showing there.
              const Positioned.fill(child: PlayerScrims()),

              // Captions. Hidden while the coach marks are up: a caption reads
              // straight through a translucent overlay and collided with the
              // hints. Raising the scrim is not the fix for that - the caption
              // should not be on this screen at all.
              if (caption != null && !_showTutorial)
                ListenableBuilder(
                    listenable: NightModeService.instance..load(),
                    builder: (_, __) => CaptionOverlay(
                        pillKey: EpisodePlayerScreen.captionPillKey,
                        text: caption,
                        background: NightModeService.instance.captionBackground,
                        // Burned-in dialogue moves the band; a clean frame
                        // gets the same 96 px it has always had.
                        bottomInset: EpisodePlayerScreen.captionBottomInset(
                            burnedInLanguage:
                                widget.series.burnedInLanguage,
                            surface: MediaQuery.sizeOf(context),
                            aspectRatio: c?.value.aspectRatio ?? 0),
                        fontSize: NightModeService.instance
                            .scaled(_captionFontSizePx))),

              if (_controlsVisible &&
                  !_locked &&
                  !_loadFailed &&
                  !_needsSignIn &&
                  !_streamFailed &&
                  !_controlsLocked)
                _controls(c),

              // Skip intro. It belongs to the controls overlay, not to the
              // picture: sitting on the frame it stayed there while every other
              // control hid on a tap, and it covered the shot it was offering
              // to skip (owner report).
              if (_controlsVisible &&
                  !_locked &&
                  !_loadFailed &&
                  !_controlsLocked &&
                  c != null &&
                  c.value.isInitialized &&
                  shouldOfferSkipIntro(
                    featureOn: _cfg.feature('skipIntro'),
                    positionSeconds: c.value.position.inSeconds,
                    windowSeconds: _cfg.skipIntroWindowSeconds,
                    targetSeconds: _cfg.skipIntroToSeconds,
                    durationSeconds: c.value.duration.inSeconds,
                  ))
                // Centred, clear of the right-hand rail (Share, Settings and
                // the sponsor badge live there) and of the comment stack.
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: _skipBottom ?? 26.h,
                  child: Center(
                    child: FilledButton(
                    key: const ValueKey('skip-intro'),
                    onPressed: () =>
                        c.seekTo(Duration(
                            seconds: _cfg.skipIntroToSeconds
                                .clamp(0, c.value.duration.inSeconds - 1))),
                    // Chic: a hairline pill with bone text, not a solid white
                    // block - over video the pill should read as chrome, not
                    // as the primary action of the screen.
                    style: FilledButton.styleFrom(
                      backgroundColor:
                          Colors.black.withValues(alpha: 0.42),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.34),
                          width: 1),
                      shape: const StadiumBorder(),
                      padding: EdgeInsets.symmetric(
                          horizontal: 5.w, vertical: 1.1.h),
                    ),
                    child: Text(l10n.playerSkipIntro,
                        style: AppType.eyebrow(
                            fontSize: 10,
                            color: Colors.white,
                            letterSpacing: 1.6,
                            fontWeight: FontWeight.w600)),
                  ),
                  ),
                ),

              // Resume banner
              if (_showResumeBanner && _resumeBannerSeconds != null)
                Positioned(
                  top: 11.h,
                  left: 4.w,
                  right: 4.w,
                  child: Center(
                    child: Container(
                      padding: EdgeInsets.symmetric(
                          horizontal: 3.w, vertical: 0.8.h),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.75),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            l10n.playerResumeFrom(_fmt(Duration(seconds: _resumeBannerSeconds!))),
                            style: const TextStyle(
                                color: Colors.white, fontSize: 12),
                          ),
                          SizedBox(width: 2.w),
                          GestureDetector(
                            onTap: () {
                              _userPaused = false; // T1 repair: play intent
                              _controller?.seekTo(Duration.zero);
                              _controller?.play();
                              setState(() => _showResumeBanner = false);
                            },
                            child: Text(l10n.playerRestart,
                                style: TextStyle(
                                    color: _wc(AppTheme.rose, AppTheme.accentBlue),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800)),
                          ),
                          SizedBox(width: 2.w),
                          GestureDetector(
                            onTap: () =>
                                setState(() => _showResumeBanner = false),
                            child: const Icon(Icons.close_rounded,
                                color: Colors.white70, size: 16),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

              // Auto-next overlay
              if (_showAutoNext && _index < _episodes.length - 1)
                AutoNextOverlay(
                  nextLabel:
                      l10n.playerEpisodeTitleLabel(_episodes[_index + 1].episodeNumber, _episodes[_index + 1].displayTitle),
                  progress: _autoNextProgress,
                  secondsLeft: _autoNextSecondsLeft,
                  posterUrl: _episodes[_index + 1].thumbnailUrl ??
                      widget.series.posterUrl,
                  onNext: () {
                    HapticsService.instance.light();
                    _cancelAutoNext();
                    _playNext();
                  },
                  onCancel: () {
                    HapticsService.instance.selection();
                    _cancelAutoNext();
                  },
                ),

              // End of episode: the video has finished, so the companion
              // walks in at the bottom with a line, then walks out.
              if (_showAutoNext && _index < _episodes.length - 1)
                Positioned(
                  left: 0,
                  bottom: 120,
                  child: CharacterPeek(
                    key: const ValueKey('end-peek'),
                    line: CharacterLines.of(
                        _watcherPending ? 'watcher' : 'endEpisode',
                        salt: _index),
                    pose: 'celebrate',
                    height: 130,
                  ),
                ),

              // Watcher character: only while paused (never over playing video),
              // at a moment set in the dashboard.
              if (_watcherPending &&
                  !_showAutoNext &&
                  c != null &&
                  c.value.isInitialized &&
                  !c.value.isPlaying)
                Positioned(
                  left: 0,
                  bottom: 120,
                  child: CharacterPeek(
                    key: const ValueKey('watcher-peek'),
                    line: CharacterLines.of('watcher', salt: _index),
                    pose: 'celebrate',
                    height: 130,
                  ),
                ),

              if (_showSeal)
                Positioned.fill(
                  child: GoldSealStamp(
                    title: _sealTitle,
                    onDone: () async {
                      if (mounted) setState(() => _showSeal = false);
                      final prize = surpriseBox(widget.series.id.toString(),
                          localeName: Localizations.localeOf(context)
                              .languageCode);
                      final got = await LevelService()
                          .recordBonusXp(prize.amount, dailyCap: 200);
                      if (context.mounted && got > 0) {
                        showAppToastInfo(
                            context,
                            (AppLocalizations.of(context) ??
                                    lookupAppLocalizations(const Locale('en')))
                                .playerChestToast(prize.label, got));
                      }
                    },
                  ),
                ),

              // Controls lock overlay
              if (_controlsLocked && _cfg.feature('lockControls'))
                LockOverlay(
                  onUnlock: () {
                    _haptic();
                    setState(() => _controlsLocked = false);
                  },
                ),

              // iOS capture privacy cover (round 5, item 3): while the
              // screen is being recorded/mirrored the video is hidden.
              if (_captureBlocked)
                Positioned.fill(
                  child: Container(
                    color: Colors.black,
                    alignment: Alignment.center,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.screen_lock_portrait_rounded,
                            color: Colors.white54, size: 44),
                        SizedBox(height: 12),
                        Text(
                          l10n.playerContentHiddenRecording,
                          style: TextStyle(color: Colors.white70, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                ),

              // Permanent HERO DRAMA brand mark, top-left, semi-transparent
              // (dashboard: on/off, opacity, size). Overlay only; never burned
              // in.
              //
              // A child of THIS stack, not of _controls(). Inside the controls
              // overlay the mark vanished the moment the controls did - one tap
              // on the picture, cinema mode, or any of the locked / failed /
              // needs-sign-in states - which is the owner's report that every
              // mark disappears. One mark, painted above the controls and the
              // panel, never duplicated inside the overlay.
              if (AppConfigService.instance.brandWatermarkEnabled)
                Positioned(
                  // Below the top row, which owns the top-left corner: the back
                  // button sits there at the same 4.w inset, so at 0 the mark
                  // and the chevron were drawn on top of each other at every
                  // size and every text scale.
                  top: _markTop,
                  left: 0,
                  child: SafeArea(
                    child: IgnorePointer(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(4.w, 1.5.h, 0, 0),
                        child: Opacity(
                          opacity:
                              AppConfigService.instance.brandWatermarkOpacity,
                          child: Image.asset('assets/images/hero_logo.png',
                              key: const ValueKey('brand-watermark'),
                              width: MediaQuery.of(context).size.width *
                                  AppConfigService.instance.brandWatermarkSize,
                              fit: BoxFit.contain),
                        ),
                      ),
                    ),
                  ),
                ),

              // The state overlays are LAST among the picture's layers, above
              // the brand mark. They were painted before it, and the mark is a
              // later sibling, so it landed on top of them. The brand mark
              // belongs above the controls (that was the owner's report - the
              // mark vanished whenever the controls hid) and below every
              // full-screen surface: a failure notice is not a place for a
              // logo. The coach marks stay topmost.
              //
              // The unlock offer is not here at all any more: it is a route
              // pushed above the player (see _presentUnlockOffer), because a
              // Stack child can never be above the Scaffold's overlay - which
              // is what put the mark over the offer and the "Episode unlocked"
              // SnackBar under it.
              //
              // F2: mid-playback stream failure — resume-in-place retry.
              if (!_locked && _streamFailed) _streamErrorOverlay(),

              if (!_locked && (_loadFailed || _needsSignIn))
                _loadErrorOverlay(),

              // One-time gesture coach marks (item 8) — topmost layer.
              if (_showTutorial)
                PlayerTutorialOverlay(
                  onDismiss: _dismissTutorial,
                  flagOn: _cfg.feature,
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Shown when a playable episode's stream failed to load. Retry reloads;
  /// this is intentionally NOT the unlock overlay (see [_loadFailed]).
  /// When the failure was a 401 (see [_needsSignIn]) the overlay prompts
  /// for sign-in and routes to /login instead (SIM-A F3).
  Widget _loadErrorOverlay() {
    return PlaybackErrorOverlay(
      needsSignIn: _needsSignIn,
      onRetry: () => _load(),
      onSignIn: () => Navigator.of(context).pushNamed('/login'),
      onBack: () => Navigator.of(context).maybePop(),
    );
  }

  /// F2: shown when the stream fails AFTER playback started (R1 C2).
  /// Unlike the initial-load overlay, Retry resumes at the last known
  /// position, and the copy says the viewer's place is saved — the
  /// checkpoint was banked when the failure was detected.
  Widget _streamErrorOverlay() {
    return PlaybackErrorOverlay(
      needsSignIn: false,
      title: 'Connection interrupted',
      // The raw errorDescription is a platform exception string — it is
      // never shown to the viewer (C2 (d): the write-only field that used
      // to stash it for debugging was removed).
      message:
          'The stream stopped unexpectedly. Your place is saved — retry to continue where you left off.',
      onRetry: () => unawaited(_retryStream()),
      onSignIn: () {},
      onBack: () => Navigator.of(context).maybePop(),
    );
  }

  /// Pushes the offer above the player. Idempotent: one offer at a time,
  /// however many times _load runs.
  Future<void> _presentUnlockOffer() async {
    if (!mounted || !_locked || _offerOpen) return;
    _offerOpen = true;
    try {
      await Navigator.of(context).push<void>(PageRouteBuilder<void>(
        opaque: false,
        barrierDismissible: false,
        barrierColor: Colors.transparent,
        transitionDuration: const Duration(milliseconds: 160),
        reverseTransitionDuration: const Duration(milliseconds: 120),
        pageBuilder: (_, __, ___) =>
            Material(type: MaterialType.transparency, child: _lockOverlay()),
        transitionsBuilder: (_, __, ___, child) => child,
      ));
    } finally {
      _offerOpen = false;
    }
  }

  /// Takes the offer down if it is up. Safe to call from anywhere, including
  /// while the offer's own button is running.
  void _dismissUnlockOffer() {
    if (!_offerOpen) return;
    _offerOpen = false;
    final nav = Navigator.of(context);
    if (nav.canPop()) nav.pop();
  }

  /// The offer's own Back: it leaves the player, the way it did when the offer
  /// was part of the player. Popping the offer alone would leave a locked
  /// screen with nothing on it.
  void _leaveFromOffer() {
    _dismissUnlockOffer();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _onBackIntent();
    });
  }

  Widget _lockOverlay() {
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    final vip = _access == EpisodeAccess.vipRequired;
    return Container(
      color: Colors.black.withValues(alpha: 0.7),
      alignment: Alignment.center,
      padding: EdgeInsets.symmetric(horizontal: 8.w),
      child: SingleChildScrollView(child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(vip ? Icons.workspace_premium_rounded : Icons.lock_rounded,
              color: vip ? AppTheme.amber : Colors.white, size: 56),
          SizedBox(height: 2.h),
          Text(
            vip ? l10n.shortsVipEpisode : l10n.playerUnlockThisEpisode,
            style: TextStyle(
                color: Colors.white,
                fontSize: 15.sp,
                fontWeight: FontWeight.w800),
          ),
          SizedBox(height: 1.h),
          Text(
            vip
                ? l10n.playerVipSubscribeBody
                : l10n.playerSpendCoinsBody(_current.coinCost),
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white70, fontSize: 10.5.sp),
          ),
          SizedBox(height: 3.h),
          // A tap always produces something visible. Before this the button
          // was unchanged for the whole round trip, so a slow server and a
          // dead button looked the same, and a purchase that succeeded could
          // read as one that never registered.
          ValueListenableBuilder<bool>(
            valueListenable: _unlockingNotifier,
            builder: (context, busy, _) => FilledButton(
              onPressed: busy ? null : _handleUnlock,
              style: FilledButton.styleFrom(
                backgroundColor: vip ? AppTheme.amberStrong : Colors.white,
                disabledBackgroundColor: Colors.white70,
                padding:
                    EdgeInsets.symmetric(horizontal: 10.w, vertical: 1.5.h),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (busy)
                    const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                  else if (!vip) ...[
                    const CoinGlyph(size: 18),
                    SizedBox(width: 2.w)
                  ],
                  Flexible(
                    child: Text(
                      vip ? l10n.goVip : l10n.playerUnlockForCoins(_current.coinCost),
                      style: TextStyle(
                          color: Colors.black87,
                          fontSize: 11.sp,
                          fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(height: 1.5.h),
          _vipPerksCard(),
          SizedBox(height: 1.h),
          TextButton(
            onPressed: _leaveFromOffer,
            child: Text(l10n.backLabel, style: const TextStyle(color: Colors.white70)),
          ),
        ],
      )),
    );
  }

  /// Free (coins + ads) vs VIP split, driven by the dashboard
  /// (`hero.subscription.*`). Shown with the unlock price so the choice is
  /// visible before any coins are spent.
  Widget _vipPerksCard() {
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    final perks = <String>[
      if (HeroConfig.subUnlockAll) l10n.playerPerkUnlockAll,
      if (HeroConfig.subNoAds) l10n.playerPerkNoAds,
      if (HeroConfig.subBonusCoins) l10n.playerPerkBonusCoins,
    ];
    if (perks.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 1.2.h),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.amber.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.workspace_premium_rounded,
                color: AppTheme.amber, size: 18),
            const SizedBox(width: 6),
            Text('VIP', style: TextStyle(color: AppTheme.amber, fontWeight: FontWeight.w800, fontSize: 11.sp)),
            const SizedBox(width: 8),
            // Flexible: at 200% in English "Free: coins + ads" ran 20px past the
            // card at 360 and 18px at 480, and the line that got cut was the
            // promise. The row gives way now instead of clipping.
            Flexible(
              child: Text(l10n.playerFreeCoinsAds, style: TextStyle(color: Colors.white54, fontSize: 9.sp)),
            ),
          ]),
          for (final p in perks)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.check_rounded, color: Color(0xFF66BB6A), size: 14),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(p, style: TextStyle(color: Colors.white, fontSize: 10.sp)),
                ),
              ]),
            ),
          TextButton(
            onPressed: () async {
              final nowVip = await DramaEntitlementService.instance
                  .presentPaywall(context, trigger: 'unlock_overlay');
              if (nowVip && mounted) {
                _invalidateSeriesCaches();
                _load();
              }
            },
            child: Text(l10n.playerSeeVip, style: const TextStyle(color: AppTheme.amber)),
          ),
        ],
      ),
    );
  }

  /// The top bar and the action rail, measured after layout, and how far down
  /// the rail has to move for its first button to clear the top row.
  ///
  /// The rule is stated against the top bar's own measured height, not a
  /// constant: the row is 16.5 to 52.5 at 360 and 16.5 to 64.5 at 480 because
  /// its buttons are sized from the width, and the rail has to clear whichever
  /// one is on screen.
  final GlobalKey _topBarKey = GlobalKey(debugLabel: 'player_top_bar');
  final GlobalKey _railKey = GlobalKey(debugLabel: 'player_action_rail');
  double _railShift = 0;

  /// How far down the brand mark sits: the top row's own measured height plus
  /// a gap. Zero until the first frame with the top bar laid out, and kept
  /// afterwards, so the mark does not jump when the controls hide and come
  /// back. A constant would be wrong at 200% and in Chinese, where the row is
  /// taller because its buttons are sized from the width and its labels from
  /// the text scale.
  double _markTop = 0;

  /// Move the action rail down until its first button clears the top row.
  ///
  /// The wanted shift is computed from where the rail would be with no shift at
  /// all (`railTop - _railShift`), so moving the rail cannot change the answer
  /// and this settles in one frame instead of chasing its own tail. It has to be
  /// a subtraction: the rail is anchored by `bottom`, so a shift of s moves its
  /// top down by exactly s, and adding s here doubled it and made the shift
  /// oscillate every frame - which is what made pumpAndSettle time out in the
  /// player settings sheet case at 320. It is
  /// capped at the base bottom inset: the rail is never pushed past the bottom
  /// of the player, and once it is there the loop stops asking.
  void _clearTopBar() {
    if (!mounted) return;
    final top = _topBarKey.currentContext?.findRenderObject();
    if (top is! RenderBox || !top.hasSize) return;
    // The brand mark is a child of the outer stack, so it cannot see the top
    // row; it is told where the row ends. Same rule as the rail: the row's
    // measured height, never a constant.
    final markTop = top.size.height + 6;
    if ((markTop - _markTop).abs() > 0.5) {
      setState(() => _markTop = markTop);
    }
    final rail = _railKey.currentContext?.findRenderObject();
    if (rail is! RenderBox || !rail.hasSize) return;
    const clearance = 8.0;
    final topBottom = top.localToGlobal(Offset.zero).dy + top.size.height;
    final unshiftedTop = rail.localToGlobal(Offset.zero).dy - _railShift;
    final baseBottom = 14.h;
    var want = topBottom + clearance - unshiftedTop;
    if (want < 0) want = 0;
    if (want > baseBottom) want = baseBottom;
    if ((want - _railShift).abs() > 0.5) {
      setState(() => _railShift = want);
    }
  }

  Widget _controls(VideoPlayerController? c) {
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    final sleepLabel = _sleepChipLabel;
    WidgetsBinding.instance.addPostFrameCallback((_) => _clearTopBar());
    final railBottom = 14.h - _railShift;
    return SafeArea(
      child: Stack(
        children: [
          // The chrome's own shadow, under the rail.
          //
          // Over a dark frame the hairline circles and the letterspaced labels
          // read on their own. Over a bright one - a white sky, a sunlit room,
          // the pale posters these series use - white labels on cream do not,
          // and the rail is the viewer's only way to the sheets. A heavier ring
          // would not fix a label. This does: a soft dark gradient down the
          // right edge, drawn with the chrome and gone with it, so the quiet
          // look is untouched on every frame that does not need it.
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    // Three stops, not two: a single ramp leaves a visible
                    // edge where it starts, which on a flat bright frame reads
                    // as a panel rather than a shadow.
                    stops: const [0.42, 0.78, 1.0],
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.16),
                      Colors.black.withValues(alpha: 0.46),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Top bar
          Positioned(
            key: const Key('player_top_bar'),
            top: 0,
            left: 4.w,
            right: 4.w,
            child: Row(
              key: _topBarKey,
              children: [
                HeaderGlassIconButton(
                  isDark: true,
                  icon: Icons.arrow_back_ios_new_rounded,
                  onTap: _onBackIntent,
                ),
                SizedBox(width: 4.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Chrome caps its scale, content ellipsises: at 200%
                      // this title grew to fill the bar and ran into the
                      // record and lock controls beside it. ChromeTitle caps
                      // it at 1.3 and ends the line in an ellipsis.
                      // Chic: the series title is the display serif (it is
                      // the name of the thing you are watching), and the
                      // episode line is a letterspaced eyebrow under it.
                      ChromeTitle(
                          widget.series.title,
                          // height 1.2, not the display face's usual 1.05:
                          // the bar starts at the screen's top edge, and at
                          // 200% on a 320 screen the serif's ascender painted
                          // 2.6 dp above its own line box - a clipped S in the
                          // one place on this screen with nothing above it.
                          style: AppType.display(
                              color: Colors.white,
                              fontSize: 19,
                              height: 1.2,
                              letterSpacing: -0.2)),
                      SizedBox(height: 0.2.h),
                      Text(l10n.playerEpisodeNumber(_current.episodeNumber),
                          style: AppType.eyebrow(
                              fontSize: 8.5,
                              color: Colors.white.withValues(alpha: 0.7),
                              letterSpacing: 1.4)),
                    ],
                  ),
                ),
                SizedBox(width: 3.w),
                if (_cfg.feature('qualitySelector') &&
                    _playback != null &&
                    qualityMenuVisible(_playback!.qualities)) ...[
                  GestureDetector(
                    onTap: _showQualitySheet,
                    child: Container(
                      padding: EdgeInsets.symmetric(
                          horizontal: 2.5.w, vertical: 0.6.h),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(_qualityLabel == 'Original' ? l10n.playerOriginalQuality : _qualityLabel,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700)),
                    ),
                  ),
                  SizedBox(width: 3.w),
                ],
                // PiP is Android-only (round 5, item 6): iOS's
                // video_player rendering path has no PiP bridge, so
                // the button simply doesn't appear there.
                if (_cfg.feature('pip') &&
                    defaultTargetPlatform == TargetPlatform.android)
                  HeaderGlassIconButton(
                    isDark: true,
                    icon: Icons.picture_in_picture_alt_rounded,
                    onTap: _enterPip,
                  ),
                if (_cfg.feature('pip') &&
                    defaultTargetPlatform == TargetPlatform.android)
                  SizedBox(width: 3.w),
                if (_cfg.feature('lockControls'))
                  HeaderGlassIconButton(
                    isDark: true,
                    icon: Icons.lock_open_rounded,
                    onTap: () {
                      _haptic();
                      setState(() => _controlsLocked = true);
                    },
                  ),
              ],
            ),
          ),

          // Sleep timer chip
          if (sleepLabel != null)
            Positioned(
              top: 6.5.h,
              right: 4.w,
              child: Container(
                padding:
                    EdgeInsets.symmetric(horizontal: 2.5.w, vertical: 0.5.h),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.bedtime_rounded,
                        color: Colors.white, size: 13),
                    SizedBox(width: 1.w),
                    Text(sleepLabel,
                        style:
                            const TextStyle(color: Colors.white, fontSize: 11)),
                  ],
                ),
              ),
            ),

          // Center play/pause
          if (c != null && c.value.isInitialized)
            Center(
              child: IconButton(
                iconSize: 64,
                icon: Icon(
                  c.value.isPlaying
                      ? Icons.pause_circle_filled_rounded
                      : Icons.play_circle_fill_rounded,
                  color: Colors.white.withValues(alpha: 0.9),
                ),
                onPressed: () => setState(() {
                  // T1 repair: track deliberate pause/resume so the
                  // stall watchdog never mistakes a user pause during
                  // buffering for a dead stream.
                  if (c.value.isPlaying) {
                    _userPaused = true;
                    c.pause();
                  } else {
                    _userPaused = false;
                    c.play();
                  }
                }),
              ),
            ),

          // Right action rail
          Positioned(
            key: const Key('player_action_rail'),
            right: 3.w,
            // The rail is anchored from the bottom, so its top edge is
            // `screen - 14.h - railHeight`, and its height grows with the
            // screen width (nine button circles sized 10.w: 108.8px more at 480
            // than at 360) and with the text scale. At 200% that puts the top
            // edge inside the top row, deeper on the wider screen. The shift is
            // measured against the top bar's own height after layout, so it is
            // zero at 100% and exactly what the boxes need at 200%, instead of
            // a constant that would move the rail toward the scrubber always.
            bottom: railBottom,
            child: Column(
              key: _railKey,
              children: [
                if (_hasDubs) ...[
                  _RailButton(
                    icon: Icons.translate_rounded,
                    label: _selectedLang == null
                        ? l10n.playerDub
                        : _selectedLang!.toUpperCase(),
                    onTap: _showLanguageSheet,
                  ),
                  SizedBox(height: 1.1.h),
                ],
                _RailButton(
                  icon: Icons.list_rounded,
                  label: l10n.detailEpisodes,
                  onTap: _showEpisodeSheet,
                ),
                SizedBox(height: 1.1.h),
                // Only when this episode actually offers a language: a CC
                // control that opens a sheet with nothing behind it is a
                // control that toggles nothing.
                // Item 3: the rate control in the player itself, next to the
                // other rail buttons, so changing speed never needs a sheet.
                if (_cfg.feature('speedMenu')) ...[
                  _RailButton(
                    key: const ValueKey('speed-cycle'),
                    icon: Icons.speed_rounded,
                    label: _speed == 1.0 ? '1\u00d7' : '$_speed\u00d7',
                    onTap: _cycleSpeed,
                  ),
                  SizedBox(height: 1.1.h),
                ],
                if (_cfg.captionsEnabled &&
                    (_playback?.captionLanguages.isNotEmpty ?? false)) ...[
                  _RailButton(
                    icon: Icons.closed_caption_rounded,
                    label: _captionLang == 'off'
                        ? l10n.playerSubtitlesRail
                        : _captionLang.toUpperCase(),
                    onTap: _showCaptionSheet,
                  ),
                  SizedBox(height: 1.1.h),
                ],
                _RailButton(
                  icon: Icons.share_rounded,
                  label: l10n.rewardShare,
                  onTap: _shareEpisode,
                ),
                SizedBox(height: 1.1.h),
                _RailButton(
                  icon: Icons.settings_rounded,
                  label: l10n.settings,
                  onTap: _showSettingsSheet,
                ),
                SizedBox(height: 1.1.h),
                _RailButton(
                  key: const Key('rail_last'),
                  icon: _index < _episodes.length - 1
                      ? Icons.skip_next_rounded
                      : Icons.replay_rounded,
                  label: _index < _episodes.length - 1 ? l10n.playerNext : l10n.playerReplay,
                  onTap: () {
                    if (_index < _episodes.length - 1) {
                      _playNext();
                    } else {
                      _userPaused = false; // T1 repair: play intent
                      c?.seekTo(Duration.zero);
                      c?.play();
                    }
                  },
                ),
              ],
            ),
          ),

          // Sparse preset-only danmaku. Off by default in both places that can
          // turn it on (the Sound & effects switch and the remote flag), and
          // not mounted at all until one of them is on: a layer that paints
          // canned reactions over the video is the one thing a viewer cannot
          // tell from a real audience.
          if (c != null &&
              c.value.isInitialized &&
              !CinemaModeService.instance.enabled)
            Positioned.fill(
              child: ListenableBuilder(
                listenable: DanmakuService.instance,
                builder: (_, __) =>
                    DanmakuService.instance.enabled &&
                            AppConfigService.instance.expDanmaku
                        ? DanmakuLayer(
                            key: ValueKey('dm-${_current.id}'),
                            seed: _current.id.hashCode,
                            episodeId: _current.id,
                            playing: () => c.value.isPlaying,
                          )
                        : const SizedBox.shrink(),
              ),
            ),

          // Sponsor watermark: appears for exactly 3 seconds (dashboard-set
          // episode / second / corner); never intercepts touches.
          if (c != null && c.value.isInitialized)
            Positioned.fill(
              child: SponsorWatermark(
                key: ValueKey('wm-${_current.id}'),
                providerKey: 'o:${widget.series.id}:${_current.episodeNumber}',
                listenable: c,
                positionOf: () => c.value.position,
              ),
            ),

          // Sponsors: slim side-scrolling strip under the scrubber. Follows the
          // controls (hidden when they hide) so it never covers the video.
          if (_controlsVisible &&
              (ref
                          .watch(sponsorsProvider('p:${widget.series.id}'))
                          .asData
                          ?.value ??
                      const [])
                  .isNotEmpty)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0.6.h,
              child: SponsorStrip(playerSeriesId: widget.series.id),
            ),

          // Bottom scrubber
          if (c != null && c.value.isInitialized)
            Positioned(
              // Named so a toast can be placed above the scrubber's own top
              // edge instead of on top of the progress line (run 47954196085:
              // "Almost over, do not rush off." covered the whole bar).
              key: _seekRowKey,
              left: 4.w,
              right: 4.w,
              bottom: (ref
                              .watch(sponsorsProvider('p:${widget.series.id}'))
                              .asData
                              ?.value ??
                          const [])
                      .isEmpty
                  ? 3.h
                  : 5.6.h,
              // D40: at 320/200% the progress thumb painted over the last
              // character of "00:00" and the next-episode label sat on top of
              // "01:15" - in Chinese it reached the frame's bottom edge. No
              // layout error fired, because nothing overflowed its own box:
              // the pieces simply landed on each other. A scrubber whose thumb
              // shares a line with the times cannot hold both at large text, so
              // above 1.5 the row becomes two: the bar gets the full width with
              // the times on their own line beneath it. The type is not shrunk
              // and neither time is hidden.
              child: MediaQuery.textScalerOf(context).scale(1.0) >= 1.5
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _cfg.feature('scrubChapters')
                            ? ChapterProgressBar(controller: c)
                            : VideoProgressIndicator(
                                c,
                                allowScrubbing: true,
                                colors: VideoProgressColors(
                                  playedColor:
                                      _wc(AppTheme.redBright, AppTheme.accentBlue),
                                  bufferedColor: Colors.white30,
                                  backgroundColor: Colors.white24,
                                ),
                              ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(_fmt(c.value.position),
                                style: const TextStyle(
                                    color: Colors.white70, fontSize: 10)),
                            Text(_fmt(c.value.duration),
                                style: const TextStyle(
                                    color: Colors.white70, fontSize: 10)),
                          ],
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        Text(_fmt(c.value.position),
                            style: const TextStyle(
                                color: Colors.white70, fontSize: 10)),
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.symmetric(horizontal: 2.w),
                            child: _cfg.feature('scrubChapters')
                                ? ChapterProgressBar(controller: c)
                                : VideoProgressIndicator(
                                    c,
                                    allowScrubbing: true,
                                    colors: VideoProgressColors(
                                      playedColor: _wc(
                                          AppTheme.redBright, AppTheme.accentBlue),
                                      bufferedColor: Colors.white30,
                                      backgroundColor: Colors.white24,
                                    ),
                                  ),
                          ),
                        ),
                        Text(_fmt(c.value.duration),
                            style: const TextStyle(
                                color: Colors.white70, fontSize: 10)),
                      ],
                    ),
            ),
        ],
      ),
    );
  }

  /// The sheet edge: the same hairline the panels use, over the sheet's own
  /// ground. A rounded slab with no line reads as a piece of another product
  /// dropped on the player; the line puts it in the system.
  ///
  /// Always the dark hairline, never [AppTheme.hairlineOn]: these sheets paint
  /// [AppTheme.backgroundDark] in both themes, so a light-page hairline would
  /// vanish on them.
  static ShapeBorder _sheetShape() => const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        side: BorderSide(color: AppTheme.hairlineStrong, width: 1),
      );

  /// A chip in the player's sheets: a hairline pill, brass edge when chosen.
  ///
  /// The theme's chip fills a tinted pill (selected) or a grey one (rest),
  /// which is the pre-chic look and the heaviest thing on a quiet sheet.
  static ChoiceChip _chip({
    required Widget label,
    required bool selected,
    required ValueChanged<bool> onSelected,
  }) =>
      ChoiceChip(
        label: label,
        selected: selected,
        onSelected: onSelected,
        showCheckmark: false,
        backgroundColor: Colors.transparent,
        selectedColor: Colors.transparent,
        labelStyle: AppType.body(
          fontSize: 11.5,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          color: selected ? AppTheme.bone : AppTheme.ash,
        ),
        side: BorderSide(
            color: selected ? AppTheme.brass : AppTheme.hairlineStrong),
        shape: const StadiumBorder(),
        visualDensity: VisualDensity.compact,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      );

  void _showLanguageSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.backgroundDark,
      shape: _sheetShape(),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(4.w, 3.h, 4.w, 2.h),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text((AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))).playerAudioDubbing,
                    style: AppType.display(fontSize: 19, color: AppTheme.bone)),
                SizedBox(height: 2.h),
                for (final lang in _languages)
                  _LangRow(
                    label: lang == null ? (AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))).playerOriginal : langName(lang),
                    flag: lang == null ? '' : flagFor(lang),
                    selected: lang == _selectedLang,
                    onTap: () {
                      Navigator.of(ctx).pop();
                      _switchLanguage(lang);
                    },
                  ),
                const Divider(height: 20, color: Colors.white12),
                // His option, in the sheet the subtitles already live in: the
                // dark pill behind a cue, on or off. It stays in the sheet
                // rather than closing it, because a viewer trying the setting
                // wants to see the caption behind the sheet change.
                StatefulBuilder(
                  builder: (sctx, setSheet) => SwitchListTile(
                    key: const Key('caption_background_switch'),
                    value: NightModeService.instance.captionBackground,
                    onChanged: (v) async {
                      await NightModeService.instance.setCaptionBackground(v);
                      setSheet(() {});
                    },
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: Text(
                        (AppLocalizations.of(sctx) ??
                                lookupAppLocalizations(const Locale('en')))
                            .playerSubtitleBackground,
                        style: const TextStyle(color: Colors.white, fontSize: 14)),
                    subtitle: Text(
                        (AppLocalizations.of(sctx) ??
                                lookupAppLocalizations(const Locale('en')))
                            .playerSubtitleBackgroundOff,
                        style: const TextStyle(color: Colors.white54, fontSize: 11.5)),
                  ),
                ),
                SizedBox(height: 1.h),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showQualitySheet() {
    final playback = _playback;
    if (playback == null) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.backgroundDark,
      shape: _sheetShape(),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(4.w, 3.h, 4.w, 2.h),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text((AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))).playerQuality,
                    style: AppType.display(fontSize: 19, color: AppTheme.bone)),
                SizedBox(height: 2.h),
                _LangRow(
                  label: (AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))).playerOriginalQuality,
                  flag: '',
                  selected: _qualityLabel == 'Original',
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _switchQuality('Original');
                  },
                ),
                for (final q in playback.qualities)
                  _LangRow(
                    label: q.label,
                    flag: '',
                    selected: _qualityLabel == q.label,
                    onTap: () {
                      Navigator.of(ctx).pop();
                      _switchQuality(q.label);
                    },
                  ),
                SizedBox(height: 1.h),
              ],
            ),
          ),
        );
      },
    );
  }

  static String _captionLangName(String code) {
    switch (code) {
      case 'orig':
        return 'Original';
      case 'ar':
        return 'العربية';
      case 'zh':
        return '中文';
      case 'en':
        return 'English';
      case 'es':
        return 'Español';
      case 'pt':
        return 'Português';
      default:
        return code.toUpperCase();
    }
  }

  void _showCaptionSheet() {
    final langs = _playback?.captionLanguages ?? const <String>[];
    // Order: orig, zh, en first (when present), then the rest as offered.
    final ordered = <String>[];
    // Only languages that were uploaded for this episode are listed.
    for (final preferred in const ['orig', 'zh', 'en']) {
      if (langs.contains(preferred)) ordered.add(preferred);
    }
    for (final l in langs) {
      if (!ordered.contains(l)) ordered.add(l);
    }
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.backgroundDark,
      shape: _sheetShape(),
      builder: (ctx) {
        return StatefulBuilder(builder: (ctx, setSheet) {
          return SafeArea(
            child: SingleChildScrollView(
              child: Padding(
              padding: EdgeInsets.fromLTRB(4.w, 3.h, 4.w, 2.h),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text((AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))).playerCaptions,
                      style: AppType.display(fontSize: 19, color: AppTheme.bone)),
                  SizedBox(height: 2.h),
                  _LangRow(
                    label: (AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))).offLabel,
                    flag: '',
                    selected: _captionLang == 'off',
                    onTap: () {
                      Navigator.of(ctx).pop();
                      _applyCaptionLang('off');
                    },
                  ),
                  for (final lang in ordered)
                    _LangRow(
                      label: lang == 'orig' ? (AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))).playerOriginal : _captionLangName(lang),
                      flag: '',
                      selected: _captionLang == lang,
                      onTap: () {
                        Navigator.of(ctx).pop();
                        _applyCaptionLang(lang);
                      },
                    ),
                  if (ordered.isEmpty)
                    Padding(
                      padding: EdgeInsets.only(bottom: 1.h),
                      child: Text((AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))).playerNoSubtitles,
                          style: TextStyle(
                              color: Colors.white60, fontSize: 10.sp)),
                    ),
                  SizedBox(height: 1.h),
                  Text((AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))).playerCaptionSize,
                      style: AppType.eyebrow(fontSize: 10, color: AppTheme.ash)),
                  SizedBox(height: 1.h),
                  Row(
                    children: [
                      for (final size in const ['small', 'medium', 'large'])
                        Padding(
                          padding: EdgeInsets.only(right: 2.w),
                          child: _chip(
                            label: Text(size == 'small'
                                ? (AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))).topUpTierSmall
                                : size == 'medium'
                                    ? (AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))).topUpTierMedium
                                    : (AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))).topUpTierLarge),
                            selected: _captionFontSize == size,
                            onSelected: (_) async {
                              setSheet(() => _captionFontSize = size);
                              setState(() => _captionFontSize = size);
                              try {
                                final prefs =
                                    await SharedPreferences.getInstance();
                                await prefs.setString(
                                    'caption_font_size', size);
                              } catch (_) {}
                            },
                          ),
                        ),
                    ],
                  ),
                  SizedBox(height: 1.h),
                ],
              ),
            ),
            ),
          );
        });
      },
    );
  }

  void _showSettingsSheet() {
    showModalBottomSheet(
      context: context,
      // isScrollControlled + SingleChildScrollView, the pattern the caption
      // sheet above already uses (defect 124). As a plain Column in a sheet
      // capped at 9/16 of the screen this overflowed by 144px at 320 in Chinese
      // and the sleep-timer block was off screen with no way to reach it.
      isScrollControlled: true,
      backgroundColor: AppTheme.backgroundDark,
      shape: _sheetShape(),
      builder: (ctx) {
        return StatefulBuilder(builder: (ctx, setSheet) {
          return SafeArea(
            child: SingleChildScrollView(
              child: Padding(
              padding: EdgeInsets.fromLTRB(4.w, 3.h, 4.w, 2.h),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text((AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))).playerPlaybackSettings,
                      style: AppType.display(fontSize: 19, color: AppTheme.bone)),
                  SizedBox(height: 2.h),
                  if (_cfg.feature('speedMenu')) ...[
                    Text((AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))).playerSpeed,
                        style: AppType.eyebrow(fontSize: 10, color: AppTheme.ash)),
                    SizedBox(height: 1.h),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final s in const [0.5, 0.75, 1.0, 1.25, 1.5, 2.0])
                          _chip(
                            label: Text(s == 1.0 ? '1×' : '$s×'),
                            selected: _speed == s,
                            onSelected: (_) async {
                              setSheet(() => _speed = s);
                              setState(() => _speed = s);
                              await _controller?.setPlaybackSpeed(s);
                              try {
                                final prefs =
                                    await SharedPreferences.getInstance();
                                await prefs.setDouble('player_speed', s);
                              } catch (_) {}
                            },
                          ),
                      ],
                    ),
                    SizedBox(height: 2.h),
                  ],
                  if (_cfg.feature('bingeMode'))
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text((AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))).playerBingeMode,
                          style: TextStyle(
                              color: Colors.white,
                              fontFamilyFallback: AppType.fallback)),
                      subtitle: Text((AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))).playerBingeModeSubtitle,
                          style: TextStyle(
                              color: Colors.white54,
                              fontFamilyFallback: AppType.fallback)),
                      value: _bingeOn,
                      onChanged: (v) async {
                        setSheet(() => _bingeOn = v);
                        setState(() => _bingeOn = v);
                        try {
                          final prefs = await SharedPreferences.getInstance();
                          await prefs.setBool('player_binge', v);
                        } catch (_) {}
                      },
                    ),
                  if (_cfg.feature('pip'))
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text((AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))).playerBackgroundAudio,
                          style: TextStyle(
                              color: Colors.white,
                              fontFamilyFallback: AppType.fallback)),
                      subtitle: Text(
                          (AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))).playerBackgroundAudioSubtitle,
                          style: TextStyle(
                              color: Colors.white54,
                              fontFamilyFallback: AppType.fallback)),
                      value: _bgAudioOn,
                      onChanged: (v) async {
                        setSheet(() => _bgAudioOn = v);
                        setState(() => _bgAudioOn = v);
                        try {
                          final prefs = await SharedPreferences.getInstance();
                          await prefs.setBool('player_bg_audio', v);
                        } catch (_) {}
                      },
                    ),
                  if (_cfg.feature('sleepTimer')) ...[
                    SizedBox(height: 1.h),
                    Text((AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))).playerSleepTimer,
                        style: AppType.eyebrow(fontSize: 10, color: AppTheme.ash)),
                    SizedBox(height: 1.h),
                    Wrap(
                      spacing: 8,
                      children: [
                        _chip(
                          label: Text((AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))).offLabel),
                          selected:
                              _sleepDeadline == null && !_sleepAtEpisodeEnd,
                          onSelected: (_) {
                            _setSleepTimer(null);
                            setSheet(() {});
                          },
                        ),
                        for (final m in const [15, 30, 60])
                          _chip(
                            label: Text((AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))).playerMinutes(m)),
                            selected: !_sleepAtEpisodeEnd &&
                                _sleepSelectedMinutes == m,
                            onSelected: (_) {
                              _setSleepTimer(m);
                              setSheet(() {});
                            },
                          ),
                        _chip(
                          label: Text((AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))).playerEndOfEpisode),
                          selected: _sleepAtEpisodeEnd,
                          onSelected: (_) {
                            _setSleepTimer(null, atEpisodeEnd: true);
                            setSheet(() {});
                          },
                        ),
                      ],
                    ),
                  ],
                  SizedBox(height: 1.h),
                ],
              ),
            )
            ),
          );
        });
      },
    );
  }

  Future<void> _shareEpisode() async {
    final ep = _current;
    unawaited(DramaService.instance.shareSeries(widget.series.id));
    try {
      await HeroShare.showSheet(context,
          title: widget.series.title,
          seriesId: widget.series.id.toString(),
          episode: ep.episodeNumber);
    } catch (_) {
      if (mounted) showAppToastError(context, (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).detailShareFailed);
    }
  }

  void _showEpisodeSheet() {
    const rangeSize = 30;
    final total = _episodes.length;
    int rangeStart = (_index ~/ rangeSize) * rangeSize;
    final isVip = _isVip;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.backgroundDark,
      shape: _sheetShape(),
      builder: (ctx) {
        return StatefulBuilder(builder: (ctx, setSheet) {
          final ranges = <int>[for (var i = 0; i < total; i += rangeSize) i];
          final end = (rangeStart + rangeSize).clamp(0, total);

          return SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: 82.h),
              child: Padding(
                padding: EdgeInsets.fromLTRB(4.w, 1.5.h, 4.w, 1.h),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 12.w,
                        height: 0.5.h,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    SizedBox(height: 2.h),
                    if (!isVip) ...[
                      _vipBanner(ctx),
                      SizedBox(height: 2.h),
                    ],
                    // At large text the header gives the title its own
                    // full-width row: the title box beside the poster is
                    // 115 dp wide at 200% and the name needs about 330 on one
                    // line, so two lines in that box could never hold it. The
                    // top bar keeps its single ellipsised line by design; this
                    // is the place the whole name is reachable.
                    if (MediaQuery.textScalerOf(context).scale(1.0) > 1.5) ...[
                      Text(widget.series.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 10.5.sp,
                              fontWeight: FontWeight.w600)),
                      SizedBox(height: 1.h),
                    ],
                    Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: SizedBox(
                            width: 12.w,
                            height: 16.w,
                            child: TileImage(
                              imageUrl: widget.series.posterUrl,
                              fallbackIcon: Icons.movie_rounded,
                              isDark: true,
                            ),
                          ),
                        ),
                        SizedBox(width: 3.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (MediaQuery.textScalerOf(context)
                                      .scale(1.0) <=
                                  1.5)
                                Text(widget.series.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 10.5.sp,
                                        fontWeight: FontWeight.w600)),
                              SizedBox(height: 0.4.h),
                              Text((AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))).playerTotalEpisodes(total),
                                  style: TextStyle(
                                      color:
                                          Colors.white.withValues(alpha: 0.6),
                                      fontSize: 9.5.sp)),
                            ],
                          ),
                        ),
                        SizedBox(width: 4.w),
                        _myListButton(_inMyList, () async {
                          // Was a sheet-local `false` before: the button
                          // always claimed "not in list", so the first tap
                          // re-added (and could never remove). State now
                          // comes from the server via _loadMyListState.
                          final add = !_inMyList;
                          setState(() => _inMyList = add);
                          setSheet(() {});
                          final result = (await DramaService.instance
                                  .toggleFavorite(widget.series.id, add))
                              .valueOrNull;
                          if (!mounted) return;
                          // toggleFavorite returns the resulting state on
                          // success and null on failure, so a failed REMOVE
                          // is caught too (it used to show the "Removed"
                          // success toast and then resurrect). Roll back to
                          // the pre-tap state on either path.
                          if (result == null) {
                            setState(() => _inMyList = !add);
                            setSheet(() {});
                            showAppToastError(
                                context, (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).detailMyListUpdateFailed);
                            return;
                          }
                          ref.invalidate(myListProvider);
                          showAppToastSuccess(
                              context,
                              add
                                  ? (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).detailAddedToMyList
                                  : (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).detailRemovedFromMyList);
                        }),
                      ],
                    ),
                    SizedBox(height: 2.h),
                    if (ranges.length > 1) ...[
                      SizedBox(
                        height: 3.5.h,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: ranges.length,
                          separatorBuilder: (_, __) => SizedBox(width: 3.w),
                          itemBuilder: (_, i) {
                            final start = ranges[i];
                            final rEnd = (start + rangeSize).clamp(0, total);
                            final active = start == rangeStart;
                            return GestureDetector(
                              onTap: () => setSheet(() => rangeStart = start),
                              child: Container(
                                alignment: Alignment.center,
                                padding:
                                    EdgeInsets.symmetric(horizontal: 3.5.w),
                                child: Container(
                                  padding: EdgeInsets.only(bottom: 0.4.h),
                                  decoration: BoxDecoration(
                                    border: Border(
                                      bottom: BorderSide(
                                        color: active
                                            ? AppTheme.brass
                                            : Colors.transparent,
                                        width: 1,
                                      ),
                                    ),
                                  ),
                                  child: Text(
                                    '${start + 1}-$rEnd',
                                    style: AppType.body(
                                      color:
                                          active ? AppTheme.bone : AppTheme.ash,
                                      fontSize: 11,
                                      fontWeight: active
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                      letterSpacing: 0.4,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      SizedBox(height: 1.5.h),
                    ],
                    Flexible(
                      child: GridView.builder(
                        shrinkWrap: true,
                        // At large text a square tile cannot hold the episode
                        // number and its coin price stacked: measured at
                        // 320x568 and 200%, the tile column overflows by 20 px
                        // and both prices sit at y=558 on a 568 screen, below
                        // the fold. Fewer, taller tiles keep both whole and on
                        // screen; at 100% the grid is unchanged.
                        gridDelegate:
                            SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount:
                              MediaQuery.textScalerOf(context).scale(1.0) > 1.5
                                  ? 4
                                  : 6,
                          childAspectRatio:
                              MediaQuery.textScalerOf(context).scale(1.0) > 1.5
                                  ? 0.9
                                  : 1,
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                        ),
                        itemCount: end - rangeStart,
                        itemBuilder: (_, i) {
                          final gi = rangeStart + i;
                          final ep = _episodes[gi];
                          return _PlayerEpisodeTile(
                            episode: ep,
                            isCurrent: gi == _index,
                            watched: _completedEpisodeIds.contains(ep.id),
                            onTap: () => _playAt(gi),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        });
      },
    );
  }

  Widget _vipBanner(BuildContext ctx) {
    return GestureDetector(
      onTap: () async {
        Navigator.of(ctx).maybePop();
        final nowVip = await DramaEntitlementService.instance
            .presentPaywall(context, trigger: 'episodes_sheet');
        if (nowVip) _load(seekTo: _controller?.value.position);
      },
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 3.w, vertical: 1.6.h),
        // Hairline panel, not the gold gradient slab: brass is the metal
        // accent in this system, and a gradient banner was the one surface
        // that carried the old palette's two golds at once.
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppTheme.radiusCard),
          border: Border.all(color: AppTheme.hairlineStrong, width: 1),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                (AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))).playerActivateVipBanner,
                style: AppType.body(
                  color: AppTheme.bone,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w500,
                  height: 1.35,
                ),
              ),
            ),
            SizedBox(width: 2.w),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 3.5.w, vertical: 0.7.h),
              decoration: BoxDecoration(
                color: AppTheme.brass,
                borderRadius: BorderRadius.circular(AppTheme.radiusPill),
              ),
              child: Text((AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))).playerActivate,
                  style: AppType.body(
                      color: const Color(0xFF1A1208),
                      fontSize: 10,
                      fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _myListButton(bool inList, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 0.9.h),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppTheme.radiusPill),
          border: Border.all(
            color: inList ? AppTheme.brass : AppTheme.hairlineStrong,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(inList ? Icons.check_rounded : Icons.add_rounded,
                color: inList ? AppTheme.brass : AppTheme.ash, size: 15),
            SizedBox(width: 1.w),
            Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).tabMyList,
                style: AppType.body(
                    color: AppTheme.bone,
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.6)),
          ],
        ),
      ),
    );
  }

  static String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}

/// Episode grid tile for the player's episode sheet: current episode gets an
/// accent background + equalizer icon, watched episodes a checkmark, locked
/// episodes a lock badge with their coin cost.
class _PlayerEpisodeTile extends StatelessWidget {
  const _PlayerEpisodeTile({
    required this.episode,
    required this.isCurrent,
    required this.watched,
    this.onTap,
  });

  final EpisodeModel episode;
  final bool isCurrent;
  final bool watched;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final locked = episode.isLocked;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        // Hairline cell, brass edge for the episode playing now: the same
        // cell the series page uses, so a number looks the same in both
        // places. The old tile filled the current episode with a solid blue
        // block, which was the loudest thing in a sheet full of numbers.
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppTheme.radiusPoster),
          border: Border.all(
            color: isCurrent ? AppTheme.brass : AppTheme.hairline,
            width: 1,
          ),
        ),
        child: Stack(
          children: [
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${episode.episodeNumber}',
                    style: AppType.body(
                      color: locked ? AppTheme.ash : AppTheme.bone,
                      fontSize: 12,
                      fontWeight: isCurrent ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                  if (locked && episode.coinCost > 0)
                    Text(
                      '${episode.coinCost}',
                      style: const TextStyle(
                          color: AppTheme.brass, fontSize: 8),
                    ),
                ],
              ),
            ),
            if (isCurrent)
              const Positioned(
                top: 3,
                right: 3,
                child: Icon(Icons.equalizer_rounded,
                    size: 12, color: AppTheme.brass),
              )
            else if (watched)
              const Positioned(
                top: 3,
                right: 3,
                child: Icon(Icons.check_rounded,
                    size: 12, color: AppTheme.ash),
              ),
            if (locked)
              Positioned(
                top: 3,
                left: 3,
                child: Icon(
                  episode.isVipOnly
                      ? Icons.workspace_premium_rounded
                      : Icons.lock_rounded,
                  size: 12,
                  color: episode.isVipOnly ? AppTheme.brass : AppTheme.dimText,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PosterBackdrop extends StatelessWidget {
  const _PosterBackdrop({required this.url});
  final String? url;

  @override
  Widget build(BuildContext context) {
    if (url == null || url!.isEmpty) {
      return const ColoredBox(color: Colors.black);
    }
    // Decode at screen width, not at the poster's own resolution: this is the
    // player's first frame, painted while the route is still animating in.
    final decodeWidth =
        (MediaQuery.sizeOf(context).width * 1.5).round().clamp(360, 1080);
    if (url!.startsWith('asset:')) {
      return Image.asset(url!.substring(6),
          fit: BoxFit.cover,
          cacheWidth: decodeWidth,
          errorBuilder: (_, __, ___) => const ColoredBox(color: Colors.black));
    }
    return Image.network(url!,
        fit: BoxFit.cover,
        cacheWidth: decodeWidth,
        errorBuilder: (_, __, ___) => const ColoredBox(color: Colors.black));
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
      borderRadius: BorderRadius.circular(AppTheme.radiusPill),
      child: Container(
        margin: EdgeInsets.only(bottom: 1.h),
        padding: EdgeInsets.symmetric(horizontal: 3.5.w, vertical: 1.5.h),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppTheme.radiusPill),
          border: Border.all(
            color: selected ? AppTheme.brass : AppTheme.hairline,
            width: 1,
          ),
        ),
        child: Row(
          children: [
            if (flag.isNotEmpty) ...[
              Text(flag, style: const TextStyle(fontSize: 18)),
              SizedBox(width: 3.w),
            ],
            Expanded(
              child: Text(
                label,
                style: AppType.body(
                  color: selected ? AppTheme.bone : AppTheme.ash,
                  fontSize: 11.5,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
            if (selected)
              const Icon(Icons.check_rounded,
                  color: AppTheme.brass, size: 16),
          ],
        ),
      ),
    );
  }
}

class _RailButton extends StatelessWidget {
  const _RailButton(
      {super.key, required this.icon, required this.label, this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    // Opaque and padded: a tap that lands on the label or the gap around the
    // circle must open this button's menu, not fall through to the player's
    // tap-to-hide-controls handler.
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: Column(
        children: [
          // Chic: the rail is chrome over video, so it is a hairline circle
          // and a letterspaced label rather than a solid dark disc. Over art
          // the hairline reads without a fill competing with the picture.
          Container(
            width: 10.w,
            height: 10.w,
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.28),
              shape: BoxShape.circle,
              border: Border.all(
                  color: Colors.white.withValues(alpha: 0.22), width: 1),
            ),
            child: Icon(icon, color: Colors.white, size: 20),
          ),
          SizedBox(height: 0.5.h),
          Text(label,
              style: AppType.eyebrow(
                  fontSize: 8.5,
                  color: Colors.white.withValues(alpha: 0.72),
                  letterSpacing: 1.5,
                  fontWeight: FontWeight.w500)),
        ],
      ),
      ),
    );
  }
}

/// The player's load-error overlay (SIM-A F3). Two states:
///  - generic failure: "Couldn't load this episode" + Retry;
///  - [needsSignIn]: the playback endpoint answered 401/UNAUTHORIZED, so
///    retrying cannot help — the overlay prompts "Sign in to watch" and
///    the primary action routes to /login (wired by the screen).
/// Stateless and callback-driven so both states are widget-testable.
class PlaybackErrorOverlay extends StatelessWidget {
  const PlaybackErrorOverlay({
    super.key,
    required this.needsSignIn,
    required this.onRetry,
    required this.onSignIn,
    required this.onBack,
    this.title,
    this.message,
  });

  final bool needsSignIn;
  final VoidCallback onRetry;
  final VoidCallback onSignIn;
  final VoidCallback onBack;

  /// F2: optional copy overrides (mid-playback stream failure). Null
  /// keeps the original load-failure / sign-in copy verbatim.
  final String? title;
  final String? message;

  @override
  Widget build(BuildContext context) {
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    return Container(
      color: Colors.black.withValues(alpha: 0.7),
      alignment: Alignment.center,
      padding: EdgeInsets.symmetric(horizontal: 8.w),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            needsSignIn ? Icons.lock_rounded : Icons.cloud_off_rounded,
            color: Colors.white,
            size: 56,
          ),
          SizedBox(height: 2.h),
          Text(
            title ??
                (needsSignIn ? l10n.playerSignInToWatch : l10n.playerLoadFailed),
            style: TextStyle(
                color: Colors.white,
                fontSize: 15.sp,
                fontWeight: FontWeight.w800),
          ),
          SizedBox(height: 1.h),
          Text(
            message ??
                (needsSignIn
                    ? l10n.playerSignInBody
                    : l10n.playerConnectionBody),
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white70, fontSize: 10.5.sp),
          ),
          SizedBox(height: 3.h),
          FilledButton(
            key: ValueKey(needsSignIn ? 'player-signin-cta' : 'player-retry'),
            onPressed: needsSignIn ? onSignIn : onRetry,
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: Colors.black87,
              padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 1.5.h),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(30)),
            ),
            child: Text(needsSignIn ? l10n.settingsProfileSignIn : l10n.retry,
                style: TextStyle(fontSize: 11.sp, fontWeight: FontWeight.w800)),
          ),
          SizedBox(height: 2.h),
          TextButton(
            onPressed: onBack,
            child: Text(l10n.backLabel, style: const TextStyle(color: Colors.white70)),
          ),
        ],
      ),
    );
  }
}

/// Clearance a player toast keeps above the scrubber's top edge.
const double kPlayerToastGap = 10;

/// Bottom margin that puts a toast [kPlayerToastGap] above a scrubber whose top
/// edge is at [seekRowTop], on a screen [screenHeight] tall.
double playerToastBottomOffset(
    {required double seekRowTop,
    required double screenHeight,
    double gap = kPlayerToastGap}) {
  final above = screenHeight - seekRowTop + gap;
  return above.clamp(0.0, screenHeight);
}
