import '../../core/zt.dart';
import '../../services/festivals.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import '../../services/media/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:sizer/sizer.dart';
import 'package:video_player/video_player.dart';
import 'package:provider/provider.dart';

import '../../core/app_export.dart';
import '../../theme/typography.dart';
import '../../bootstrap.dart';
import '../../services/marketing/marketing_analytics_service.dart';
import '../../services/marketing/marketing_event_names.dart'
    show PaywallTrigger;
import '../../services/marketing/marketing_funnel_events.dart';
import '../../services/firebase/remote_config_service.dart';
import '../../services/app_config_service.dart';
import '../../services/notification_deep_link.dart';
import '../../services/auth/auth_service.dart';
import '../../services/api/token_store.dart';
import '../../services/consent_gate.dart';
import '../../services/onboarding_service.dart';
import '../onboarding/getting_started_screen.dart';
import '../../services/paywall_frequency.dart';
import '../../services/paywall_preload_service.dart';
import '../../providers/app/user_provider.dart';
import '../../services/drama/drama_service.dart';
import '../../services/revenuecat_service.dart';
import '../../services/admob_service.dart';
import '../../services/system/force_update_service.dart';
import '../../widgets/force_update_dialog.dart';
import '../../widgets/top_toast.dart';
import '../../l10n/app_localizations.dart';
import '../../core/bounded_wait.dart';
import '../legal/legal_config.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../qa/qa_boot.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late DateTime _splashStartTime;
  late AnimationController _logoAnimationController;
  late Animation<double> _logoScaleAnimation;
  late Animation<double> _logoFadeAnimation;

  double _initializationProgress = 0.0;

  /// TEST: Minimum splash display time (seconds) - set to 0 for production
  static const int _minSplashDisplaySeconds = 0;

  // Debug: Tap counter for resetting onboarding
  int _logoTapCount = 0;
  DateTime? _lastTapTime;

  VideoPlayerController? _intro;
  final Completer<void> _introDone = Completer<void>();

  /// R6-H1 (F11): set when the user taps to skip the intro video; the
  /// build then falls back to the static logo splash while init finishes.
  bool _introSkipped = false;

  /// Tap-to-skip for the intro video: it must never hold the user for its
  /// full ~9 s with no way out. Skipping ends the intro exactly like
  /// natural completion (splash music release + [_introDone]).
  void _skipIntro() {
    if (!mounted || _introSkipped || _introDone.isCompleted) return;
    _intro?.pause();
    setState(() => _introSkipped = true);
    _finishIntro();
  }

  void _finishIntro() {
    _introFallback?.cancel();
    _introFallback = null;
    // Music starts only once the intro video has finished.
    if (!_introDone.isCompleted) AudioService.instance?.releaseSplash();
    if (!_introDone.isCompleted) _introDone.complete();
  }

  /// The intro video is a flourish, never a gate.
  ///
  /// Measured on an Android emulator whose h264 decoder never delivers a first
  /// frame: [VideoPlayerController.initialize] neither returned nor threw, so
  /// the nine-second fallback that used to sit *below* it was never armed and
  /// the app stayed on the splash until the user tapped it. The escape was
  /// armed downstream of the thing that fails, which is the real defect: not
  /// that a video can fail, but that nothing could recover from it failing.
  ///
  /// Now the fallback is armed before the controller exists, [initialize] and
  /// [play] are bounded, and a timeout drops the video and shows the static
  /// brand frame, so a slow or broken decoder costs seconds rather than a
  /// frozen screen with no way forward.
  static const Duration _introInitTimeout = Duration(seconds: 8);
  static const Duration _introFallbackDelay = Duration(seconds: 9);
  Timer? _introFallback;

  /// Total budget for everything the splash does before it may route.
  ///
  /// The user's experience is "does the app open", not "did six services each
  /// answer in time", so the pre-navigation chain gets one deadline rather
  /// than six per-service timeouts. Whatever misses the budget finishes in the
  /// background and the screen that needs it shows its own loading state.
  ///
  /// Must be ready before routing: nothing. Each step degrades on its own:
  /// ForceUpdate and AdMob are optional, RevenueCat only warms the paywall,
  /// OneSignal only registers a push token, and the onboarding flag has a
  /// fallback decision inside [_navigateToNextScreen]. Can complete after
  /// routing: all of them. Nothing in this chain is required for /home to draw
  /// and load its own feed.
  static const Duration _initBudget = Duration(seconds: 15);

  /// The routing decision itself, bounded separately: [_navigateToNextScreen]
  /// reads a config, an onboarding flag and a consent record, and each of
  /// those can hang without throwing.
  static const Duration _routeBudget = Duration(seconds: 6);

  Timer? _initBudgetTimer;
  bool _routed = false;
  bool _navigated = false;

  Future<void> _startIntro() async {
    // Armed first, on purpose: it has to fire whether initialize returns,
    // throws, or never completes at all.
    _introFallback = Timer(_introFallbackDelay, _finishIntro);
    try {
      final c = VideoPlayerController.asset('assets/splash/hero_intro.mp4');
      _intro = c;
      var timedOut = false;
      await Future.any<void>([
        c.initialize(),
        Future<void>.delayed(_introInitTimeout, () {
          timedOut = true;
        }),
      ]);
      if (timedOut) {
        // Abandon the controller instead of waiting on it. The static splash
        // is the honest thing to show: a still brand frame with tap-to-skip
        // beats a frozen video frame with no sign that anything went wrong.
        debugPrint(
          'intro video: no first frame in ${_introInitTimeout.inSeconds}s '
          '- showing the static splash',
        );
        _intro = null;
        if (mounted) setState(() => _introSkipped = true);
        unawaited(c.dispose());
        _finishIntro();
        return;
      }
      if (!mounted) return;
      c.addListener(() {
        final v = c.value;
        if (v.hasError ||
            (v.isInitialized &&
                v.duration > Duration.zero &&
                v.position >= v.duration)) {
          _finishIntro();
        }
      });
      setState(() {});
      await c.play();
    } catch (_) {
      _finishIntro();
    }
  }

  @override
  void initState() {
    super.initState();
    _splashStartTime = DateTime.now();
    _startIntro();
    _setupAnimations();
    _initializeApp();
  }

  void _setupAnimations() {
    // Logo animation controller
    _logoAnimationController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );

    // Logo scale animation
    _logoScaleAnimation = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(
        parent: _logoAnimationController,
        curve: Curves.elasticOut,
      ),
    );

    // Logo fade animation
    _logoFadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _logoAnimationController,
        curve: const Interval(0.0, 0.6, curve: Curves.easeIn),
      ),
    );

    // Start logo animation
    _logoAnimationController.forward();
  }

  Future<void> _initializeApp() async {
    // Retry (from the error dialog) re-enters here: clear the routing latches
    // and re-arm the budget.
    _routed = false;
    _navigated = false;
    _initBudgetTimer?.cancel();
    _initBudgetTimer = Timer(_initBudget, () {
      debugPrint(
          'splash: init budget ${_initBudget.inSeconds}s expired - routing without it');
      unawaited(_routeSafely());
    });
    try {
      // Hide system UI for immersive experience
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

      await _updateProgress(0.10);
      // Heavy core init (Firebase, Remote Config, Auth, push) runs
      // here — after the first frame — so the native splash was already
      // dismissed and the user sees this custom splash with its progress bar.
      await AppBootstrap.ensureInitialized();

      await _updateProgress(0.20);
      try {
        await RevenueCatService.initialize();
        debugPrint('✅ RevenueCat initialized successfully');
      } catch (e) {
        debugPrint('❌ RevenueCat initialization failed: $e');
      }

      // Preload paywall offerings + user pro status in parallel (non-blocking for UI)
      if (mounted) {
        final userProvider = Provider.of<UserProvider>(context, listen: false);
        unawaited(PaywallPreloadService.instance.preload());
        unawaited(userProvider.refreshUserInBackground(syncProStatus: true));
        // Auto-claim today's daily check-in in the background (no manual claim).
        // The RPC is a no-op if already claimed or not yet authenticated.
        unawaited(
          DramaService.instance.claimDailyCheckin().then((res) {
            // A successful grant refreshes the balance; a refused claim
            // (null) and a failed call both leave it as it is.
            if (res.valueOrNull != null) {
              userProvider.refreshUserInBackground();
            }
          }),
        );
      }

      await _updateProgress(0.25);
      try {
        await ForceUpdateService.instance.initialize();
        final updateStatus = await ForceUpdateService.instance.checkForUpdate();
        if (updateStatus.needsUpdate && mounted) {
          await ForceUpdateDialog.show(context, updateStatus);
          if (updateStatus.isMandatory) return;
        }
      } catch (e) {
        debugPrint('❌ Force update check failed: $e');
      }

      await _updateProgress(0.30);
      try {
        await AdmobService.instance.initialize();
        debugPrint('✅ AdMob initialized successfully');
      } catch (e) {
        debugPrint('❌ AdMob initialization failed: $e');
      }

      await _updateProgress(0.40);
      await OnboardingService.instance.initialize();

      await _updateProgress(0.55);

      await _updateProgress(0.75);

      // Preload onboarding hero images on first launch
      final isOnboardingCompleted =
          await OnboardingService.instance.isOnboardingCompleted();
      if (!isOnboardingCompleted && mounted) {
        // Precache is a warm-up, not a gate. A decoder that never returns must
        // not hold the splash: the same unbounded await that let the intro
        // video trap the user sat here too.
        await _preloadOnboardingImages(context).timeout(
          const Duration(seconds: 3),
          onTimeout: () => debugPrint(
            'splash: onboarding image preload did not finish in 3s - moving on',
          ),
        );
      }

      await _updateProgress(1.0);

      // TEST: Ensure minimum splash display time for visibility
      if (_minSplashDisplaySeconds > 0) {
        final elapsed = DateTime.now().difference(_splashStartTime).inSeconds;
        final remaining = _minSplashDisplaySeconds - elapsed;
        if (remaining > 0) {
          await Future.delayed(Duration(seconds: remaining));
        }
      }

      // Let the intro video finish before leaving the splash.
      debugPrint('splash: init stages done, waiting for the intro');
      await _introDone.future;
      debugPrint('splash: intro done, routing');
      if (!mounted) return;

      // Returning users may route to /pricing — warm caches during splash.
      if (isOnboardingCompleted) {
        // Bounded wait, not cancelled work: a slow store must not hold the
        // splash, and the preload carries on for the paywall that follows.
        final preloaded = await boundedWait(
            PaywallPreloadService.instance.preload(),
            const Duration(seconds: 5));
        if (!preloaded) {
          debugPrint('splash: paywall preload still running - routing anyway');
        }
      }

      // Navigate based on onboarding status
      await _routeSafely();
    } catch (e) {
      // The error dialog owns the next move; the budget must not route behind
      // it.
      _initBudgetTimer?.cancel();
      _initBudgetTimer = null;
      // Handle initialization errors gracefully
      await _handleInitializationError();
    }
  }

  static const _onboardingImages = [
    'assets/images/onboarding/onboarding_welcome.webp',
    'assets/images/onboarding/onboarding_ai_covers.webp',
  ];

  Future<void> _preloadOnboardingImages(BuildContext context) async {
    for (final asset in _onboardingImages) {
      final started = DateTime.now();
      try {
        await precacheImage(AssetImage(asset), context);
        debugPrint(
          'splash: precached $asset in '
          '${DateTime.now().difference(started).inMilliseconds}ms',
        );
      } catch (e) {
        debugPrint('splash: precache $asset failed: $e');
      }
    }
  }

  Future<void> _updateProgress(double progress) async {
    // One line per stage, with the time since the splash started: a splash that
    // never leaves has to say which stage it stopped at and how long each one
    // took, otherwise the only way to find out is to guess.
    debugPrint('splash: stage $progress '
        '+${DateTime.now().difference(_splashStartTime).inMilliseconds}ms');
    if (mounted) {
      setState(() {
        _initializationProgress = progress;
      });
    }
  }

  /// Syncs the marketing SDKs' collection state with the stored consent
  /// record. Only an explicit stored Accept enables collection: a stored
  /// Refuse keeps it OFF, and no record at all also means OFF — nothing
  /// on the launch path can turn collection on without a real consent
  /// decision by the user (consent repair, C1/F11).
  Future<void> _applyStoredConsentToCollection() async {
    final record = await OnboardingService.instance.consentRecord();
    await MarketingAnalyticsService.instance
        .setCollectionEnabled(record?.analyticsEnabled ?? false);
  }

  /// Every route out of the splash goes through here, so [_routeSafely] can
  /// tell "decided and navigated" from "returned without deciding".
  void _navigate(String route) {
    _navigated = true;
    debugPrint('splash: navigate $route');
    Navigator.pushReplacementNamed(context, route);
    _confirmNavigated(route);
  }

  /// Puts the result of a navigation on the record a frame later.
  ///
  /// The acceptance harness reads the ui tree, and on the last run the tree
  /// still showed the splash 80 seconds after the log said the app had
  /// navigated. This line settles which of the two is lying: if the splash is
  /// gone a frame after the push, the navigation took effect and the dump was
  /// stale; if it is still mounted, the push did not take and the route table
  /// is the problem.
  void _confirmNavigated(String where) {
    // Past the transition, not one frame after the push.
    //
    // A pushReplacement keeps the outgoing route mounted until its transition
    // ends, so a frame-later check printed stillMounted=true for a navigation
    // that had worked perfectly - a line that reads like a defect and is not
    // one. The replacement transition is 300ms; 600ms is clear of it, so the
    // line now records disposal rather than "the push was accepted".
    Future<void>.delayed(const Duration(milliseconds: 600), () {
      debugPrint('splash: post-navigate check $where: stillMounted=$mounted');
    });
  }

  /// A route that carries a widget instead of a name, tracked the same way as
  /// [_navigate].
  ///
  /// This exists because the guard could not see it: the first-launch consent
  /// chain leaves the splash through a MaterialPageRoute straight to
  /// GettingStartedScreen, so [_navigated] stayed false, [_routeSafely]
  /// concluded that nothing had been decided, and pushed /home on top of the
  /// screen the app had just chosen. Every exit from the splash has to be
  /// visible to the guard, or the guard is the bug.
  void _navigateTo(Widget page) {
    _navigated = true;
    debugPrint('splash: navigate to ${page.runtimeType}');
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => page),
    );
    _confirmNavigated('${page.runtimeType}');
  }

  /// Routes exactly once, and never lets the splash outlive its own budget.
  ///
  /// A splash that cannot decide is still a splash, so the decision gets a
  /// deadline and the deadline's answer is /home: the feed loads its own
  /// content and retries, which is strictly better than a progress bar that
  /// stopped at 30% and never moves again.
  Future<void> _routeSafely() async {
    if (_routed || !mounted) return;
    _routed = true;
    _initBudgetTimer?.cancel();
    _initBudgetTimer = null;
    final decided = await boundedWait(
      _navigateToNextScreen(),
      _routeBudget,
      onError: (e, _) => debugPrint('splash: routing decision failed: $e'),
    );
    if (!decided) {
      debugPrint(
          'splash: routing decision did not finish in ${_routeBudget.inSeconds}s');
    }
    if (_navigated || !mounted) return;
    debugPrint('splash: no route was taken - falling back to /home');
    _navigate('/home');
  }

  Future<void> _navigateToNextScreen() async {
    // Restore system UI before navigation
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

    if (!mounted) return;

    // Round 4 — maintenance gate: /config is exempt from the backend's
    // maintenance gate precisely so this check can run. Bootstrap loads
    // the config fire-and-forget, so await a load here when it has not
    // landed yet. When maintenance is on, the MaintenanceScreen takes
    // over; its Retry restarts the flow from splash once the flag clears.
    if (!AppConfigService.instance.isLoaded) {
      debugPrint('splash: route step: config not loaded yet - loading it');
      await AppConfigService.instance.load();
      debugPrint('splash: route step: config load returned');
    }
    if (!mounted) return;
    if (AppConfigService.instance.maintenanceMode) {
      _navigate('/maintenance');
      return;
    }

    // Check if onboarding is completed
    debugPrint('splash: route step: reading the onboarding flag');
    final isOnboardingCompleted =
        await OnboardingService.instance.isOnboardingCompleted();
    debugPrint(
        'splash: route step: onboarding completed=$isOnboardingCompleted');

    // Remote kill-switch: when onboarding is disabled, the first launch goes
    // straight to Home (no onboarding, no paywall). It's marked complete so the
    // NEXT launch follows the normal returning-user flow (paywall → home).
    final onboardingEnabled = RemoteConfigService.instance.showReadyToStart;
    // Logged before the kill-switch branch, not after it: when onboarding is
    // switched off remotely the app routes to /home from here, and the first
    // version of this line sat below that branch, so it never printed on the
    // very launches it was added to explain.
    debugPrint('splash: route inputs onboarding=$isOnboardingCompleted '
        'onboardingEnabled=$onboardingEnabled '
        'rcInitialized=${RemoteConfigService.instance.isInitialized}');
    // One decision for the first screen, and the consent chain is evaluated
    // before the kill-switch: a remote flag may skip onboarding, it may not
    // skip a viewer's consent (2026-12-05: show_ready_to_start resolved false
    // on the acceptance emulator and every fresh install went to /home with no
    // chain).
    final hasConsentRecord = await OnboardingService.instance.hasConsentRecord();
    // Read the stored session BEFORE deciding: hasStoredSession reads the
    // in-memory TokenStore, and on a cold start that is empty until load()
    // runs. On the web that meant a reload had no session at the moment the
    // routing decision was made, so a signed-in viewer was sent back through
    // the consent chain - the record was there, the decision just could not
    // see it. One decision, from the two stored records, before the first
    // frame routes.
    var hasSession = false;
    try {
      await TokenStore.instance.load();
    } catch (_) {
      // No store, no session: the routing decision below says so honestly.
    }
    try {
      hasSession = AuthService.instance.hasStoredSession ||
          AuthService.instance.currentUser != null;
    } catch (_) {
      hasSession = false;
    }
    if (!mounted) return;
    // hasSession is read for the log line below and is NOT part of the
    // decision: an anonymous session the app made for itself is not a session
    // to restore, and counting it skipped the consent chain (consent_gate.dart).
    final first = ConsentGate.firstScreen(
      onboardingCompleted: isOnboardingCompleted,
      hasConsentRecord: hasConsentRecord,
      onboardingEnabled: onboardingEnabled,
    );
    debugPrint('splash: first screen=$first onboarding=$isOnboardingCompleted '
        'consentRecord=$hasConsentRecord session=$hasSession '
        'onboardingEnabled=$onboardingEnabled');
    // A QA boot that named its screen has answered every first-run question
    // already: straight to the shell, and QA_START_SCREEN picks the tab. This
    // is here rather than in the branches below because those read the raw
    // stored flags, and the first-run chain has grown a screen twice now.
    if (QaBoot.straightToShell || QaBoot.skipOnboarding) {
      _navigate('/home');
      return;
    }
    if (first == FirstScreen.consentChain) {
      _navigateTo(const GettingStartedScreen());
      return;
    }
    if (first == FirstScreen.homeByKillSwitch) {
      await OnboardingService.instance.setOnboardingCompleted();
      // Consent repair (C1/F11): the kill-switch must not fabricate
      // consent — this user may have NO consent record at all. Collection
      // follows the stored record only; no record means collection OFF.
      await _applyStoredConsentToCollection();
      _navigate('/home');
      return;
    }

    if (isOnboardingCompleted) {
      debugPrint('splash: route step: re-applying stored consent');
      // Consent repair (C1/F11): a stored Refuse is sticky. Re-apply the
      // STORED decision on every launch — never a hardcoded `true`,
      // which silently re-enabled collection (and, on iOS, the ATT
      // prompt path) for every returning user, Refusers included.
      await _applyStoredConsentToCollection();
    }

    if (!isOnboardingCompleted) {
      // Round 4 — consent chain gate: on FIRST launch only (no stored
      // consent record and no session), the explicit chain runs first:
      // GettingStarted → PrivacyConsent → (PrivacySettings) → Login (the
      // consent screens exit through navigateOnboardingExit, which lands
      // session-less users on '/login'). Every completion path stamps a
      // consent record, so this can never re-fire for the same user;
      // returning users skip it entirely via the checks below.
      // First time — onboarding only; paywall is shown on later app opens.
      // NOTE (login gate): onboarding completion itself navigates straight
      // to '/home' (OnboardingFlowController.completeOnboarding) without
      // creating a session — bootstrap no longer creates a guest session
      // on fresh installs. That first post-onboarding Home visit is
      // therefore session-less by design for now; the login gate below
      // applies from the NEXT launch onwards. Restructuring onboarding's
      // completion navigation is out of scope for the auth change.
      _navigate('/ready-to-start');
    } else {
      // Login gate (returning users): a stored session must restore
      // before any paywall/home routing. No stored session — or a dead
      // one — goes to '/login' and stops here.
      final restored = await AuthService.instance.restoreSession();
      if (!mounted) return;
      if (!restored) {
        // Offline library mode: no server, no login wall. Create the local
        // session and open the catalogue; the login screen stays reachable
        // from Profile. Real builds keep the '/login' gate below.
        if (RemoteConfigService.instance.isMockMode) {
          var offline = false;
          try {
            offline = await AuthService.instance.signInOffline();
          } catch (_) {}
          if (!mounted) return;
          if (offline) {
            _navigate('/home');
            return;
          }
        }
        _navigate('/login');
        return;
      }

      // Returning user — show paywall each launch until subscribed.
      try {
        final userProvider = Provider.of<UserProvider>(context, listen: false);
        await userProvider.waitForBackgroundRefresh();
        final isPro = userProvider.isPro;

        if (!isPro) {
          // Not pro - show paywall (offerings already preloaded during splash),
          // subject to the launch frequency cap (round 2 wiring): round 1
          // implemented the cap inside a PaywallGate widget that is mounted
          // NOWHERE, so the real launch path never consulted it. With the
          // server flag paywall_daily_cap ON (default), the paywall shows at
          // most once per 24h; capped launches go straight home.
          if (await PaywallFrequency.shouldShowLaunchPaywall()) {
            await PaywallFrequency.markShown();
            await MarketingFunnelEvents.trackViewPaywall(
              trigger: PaywallTrigger.splashReturning,
            );
            if (!mounted) return;
            // Fail open: a paywall that cannot load packages (server parked,
            // offline, store not ready) must never hold the app.
            final hasContent = await _paywallHasPackages();
            if (!mounted) return;
            _navigate(hasContent ? '/pricing' : '/home');
          } else {
            _navigate('/home');
          }
        } else {
          // Pro user - go to home
          _navigate('/home');
        }
      } catch (e) {
        // If check fails, show paywall anyway
        debugPrint('⚠️ Error checking pro status: $e');
        // Fail open: an error here is no reason to hold the user on a paywall.
        if (mounted) _navigate('/home');
      }
    }
  }

  /// True only when the paywall has real packages to show. Any failure, an
  /// empty offering or a slow store answers false, and the launch continues
  /// into the app.
  Future<bool> _paywallHasPackages() async {
    try {
      await PaywallPreloadService.instance
          .preload()
          .timeout(const Duration(seconds: 5));
      final o = PaywallPreloadService.instance.cachedOffering;
      return o != null && o.availablePackages.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Debug: Handle logo tap to reset onboarding (tap 5 times within 2 seconds)
  Future<void> _handleLogoTap() async {
    final now = DateTime.now();

    // Reset counter if more than 2 seconds have passed since last tap
    if (_lastTapTime != null && now.difference(_lastTapTime!).inSeconds > 2) {
      _logoTapCount = 0;
    }

    _logoTapCount++;
    _lastTapTime = now;

    if (_logoTapCount >= 5) {
      // Reset onboarding
      await OnboardingService.instance.reset();
      _logoTapCount = 0;

      if (mounted) {
        showAppToastSuccess(
            context,
            (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).splashOnboardingResetToast);
      }
    }
  }

  Future<void> _handleInitializationError() async {
    if (mounted) {
      setState(() {});

      // Show error dialog after a delay
      await Future.delayed(const Duration(seconds: 1));

      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) {
            final l10n = (AppLocalizations.of(context) ??
                lookupAppLocalizations(const Locale('en')));
            final support = LegalConfig.supportEmail;
            return AlertDialog(
              backgroundColor: AppTheme.darkTheme.colorScheme.surface,
              title: Text(
                l10n.splashInitErrorTitle,
                style: AppTheme.darkTheme.textTheme.titleLarge?.copyWith(
                  color: AppTheme.error,
                  fontFamilyFallback: AppType.fallback,
                ),
              ),
              content: Text(
                l10n.splashInitErrorMessage(support),
                style: AppTheme.darkTheme.textTheme.bodyMedium
                    ?.copyWith(fontFamilyFallback: AppType.fallback),
              ),
              actionsOverflowDirection: VerticalDirection.down,
              actions: [
                // Two doors out, and neither of them is a corner text link on
                // a screen that cannot be dismissed: a full-width retry, and a
                // way to reach a person if the retry keeps failing.
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilledButton(
                      key: const ValueKey('splash-error-retry'),
                      onPressed: () {
                        Navigator.of(context).pop();
                        _initializeApp(); // Retry initialization
                      },
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      child: Text(l10n.splashInitErrorRetry),
                    ),
                    const SizedBox(height: 4),
                    TextButton(
                      key: const ValueKey('splash-error-email'),
                      onPressed: () => _emailSupport(support),
                      child: Text(l10n.splashInitErrorEmailUs),
                    ),
                  ],
                ),
              ],
            );
          },
        );
      }
    }
  }

  /// Opens the viewer's mail client to the one support address. A failure here
  /// must not swallow the dialog: the retry is still on screen behind it.
  Future<void> _emailSupport(String support) async {
    final uri = Uri(
      scheme: 'mailto',
      path: support,
      query: 'subject=${Uri.encodeComponent('HERO DRAMA')}',
    );
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  @override
  void dispose() {
    _introFallback?.cancel();
    _initBudgetTimer?.cancel();
    _logoAnimationController.dispose();
    _intro?.dispose();
    AudioService.instance?.releaseSplash();
    // The splash leaving the stack is the moment its routing has settled:
    // release any deep link that arrived during the cold start, so it
    // pushes over the landed route instead of being destroyed by the
    // splash's finishing pushReplacementNamed.
    NotificationDeepLink.markSplashSettled();
    super.dispose();
  }

  Widget _introSplash(VideoPlayerController c) {
    return Scaffold(
      key: const Key('splash_intro_video'),
      backgroundColor: Colors.black,
      // R6-H1 (F11): a tap anywhere skips the intro video.
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _skipIntro,
        child: Stack(
          fit: StackFit.expand,
          children: [
            FittedBox(
              fit: BoxFit.cover,
              child: SizedBox(
                width: c.value.size.width,
                height: c.value.size.height,
                child: VideoPlayer(c),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 9.h,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).splashTagline,
                    style: AppTheme.darkTheme.textTheme.bodyMedium?.copyWith(
                      color: Colors.white70,
                      letterSpacing: 0.8,
                    ),
                  ),
                  SizedBox(height: 2.h),
                  _buildLoadingSection(),
                ],
              ),
            ),
            Positioned(
              right: 4.w,
              bottom: 3.h,
              child: Text(
                zt('点按跳过', 'Tap to skip'),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.55),
                  fontSize: 11,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final intro = _intro;
    if (intro != null &&
        intro.value.isInitialized &&
        !intro.value.hasError &&
        !_introSkipped) {
      return _introSplash(intro);
    }
    return Scaffold(
      backgroundColor: AppTheme.backgroundDark,
      body: SafeArea(
        child: SizedBox(
          width: double.infinity,
          height: double.infinity,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Spacer(flex: 2),

              // App Logo with Animation
              AnimatedBuilder(
                animation: _logoAnimationController,
                builder: (context, child) {
                  return FadeTransition(
                    opacity: _logoFadeAnimation,
                    child: ScaleTransition(
                      scale: _logoScaleAnimation,
                      child: GestureDetector(
                        onTap: _handleLogoTap,
                        child: _buildAppLogo(),
                      ),
                    ),
                  );
                },
              ),

              SizedBox(height: 8.h),

              // App Name
              FadeTransition(
                opacity: _logoFadeAnimation,
                child: Text(
                  (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).appTitle,
                  // The wordmark is Cinzel (see AppType): the one place the
                  // brand face is used on a splash.
                  style: AppType.display(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                    letterSpacing: 1.2,
                  ),
                ),
              ),

              SizedBox(height: 2.h),

              // Tagline
              FadeTransition(
                opacity: _logoFadeAnimation,
                child: Text(
                  (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).splashTagline,
                  style: AppTheme.darkTheme.textTheme.bodyMedium?.copyWith(
                    color: AppTheme.textSecondary,
                    letterSpacing: 0.8,
                  ),
                ),
              ),

              const Spacer(flex: 2),

              // Loading Section
              _buildLoadingSection(),

              SizedBox(height: 8.h),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAppLogo() {
    return Image.asset(
      'assets/images/hero_logo.png',
      width: 25.w,
      height: 25.w,
      fit: BoxFit.contain,
    );
  }

  Widget _buildLoadingSection() {
    return Column(
      children: [
        // Progress Bar with inset/depth background
        Container(
          width: 60.w,
          height: 0.6.h,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(4),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.12),
              width: 0.5,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.3),
                blurRadius: 4,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: _initializationProgress,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ),
        ),
        SizedBox(height: 10),
        if (festivalFor(DateTime.now()) != null)
          Padding(
            padding: EdgeInsets.only(bottom: 4),
            child: Text(festivalFor(DateTime.now())!.greeting,
                key: Key('splash_festival'),
                style: TextStyle(color: Color(0xFFE8C65A), fontSize: 16, fontWeight: FontWeight.w700)),
          ),
        Text(loadingProverb(DateTime.now()),
            key: Key('splash_proverb'),
            style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 12)),
      ],
    );
  }
}

/// (zh, en) pairs, NOT pre-resolved. `zt` reads a global that only carries the
/// locale once the app has built its first frame; a top-level list built with
/// zt() therefore froze in English on a zh build (item 132). The pair is
/// resolved in [loadingProverb], which runs from build.
final kLoadingProverbs = <(String, String)>[
  ('千里之行，始于足下', 'A journey of a thousand miles begins with a single step'),
  ('慢工出细活', 'Good things take time'),
  ('好戏在后头', 'The best is yet to come'),
  ('一寸光阴一寸金', 'Time is gold'),
  ('山重水复疑无路，柳暗花明又一村', 'When the road seems to end, a new view appears'),
  ('读万卷书，行万里路', 'Read ten thousand books, walk ten thousand miles'),
];

/// One proverb per day, in the current locale's language.
String loadingProverb(DateTime d) {
  final p = kLoadingProverbs[(d.year * 372 + d.month * 31 + d.day) % kLoadingProverbs.length];
  return zt(p.$1, p.$2);
}
