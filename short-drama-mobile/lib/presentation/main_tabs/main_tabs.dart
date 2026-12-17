import '../character/widgets/pack_character.dart';
import 'dart:async';
import '../../widgets/music_route_observer.dart';
import 'dart:ui' as ui;
import '../../services/image_ads.dart';

import 'package:provider/provider.dart';
import '../../services/character/character_service.dart';
import '../character/character_choice_screen.dart';
import '../character/character_splash.dart';
import '../../services/media/audio_service.dart';
import '../character/widgets/character_peek.dart';
import 'package:flutter/material.dart';
import '../../services/character/character_lines.dart';
import 'package:flutter/services.dart';

import '../../core/app_export.dart';
import '../../l10n/app_localizations.dart';
import '../../core/tab_router.dart';
import '../drama/widgets/mini_player_bar.dart';
import '../../services/system/app_lock_service.dart';
import '../../providers/app/user_provider.dart';
import '../../services/double_back_guard.dart';
import '../../services/drama/drama_service.dart';
import '../../services/interest_prefs.dart';
import '../onboarding/interest_picker_screen.dart';
import '../../widgets/app_header.dart';
import '../../widgets/main_tab_bar.dart';
import '../../widgets/top_toast.dart';
import '../drama/discover_content.dart';
import '../drama/shorts_content.dart';
import '../drama/rewards_content.dart';
import '../drama/my_list_content.dart';
import '../drama/profile_content.dart';
import '../games/games_hub.dart';
import '../../services/thief/thief_runtime.dart';
import '../thief/thief_card.dart';
import '../drama/drama_navigation.dart';
import '../../services/media/weather_service.dart';
import '../../qa/qa_boot.dart';
import '../../widgets/bubble_keepout.dart';

/// Main 5-tab shell: Discover, Shorts, Rewards, My List, Profile.
///
/// Uses [IndexedStack] so tab widgets stay mounted and Riverpod caches survive
/// tab switches without refetching.
class MainTabs extends StatefulWidget {
  const MainTabs({super.key, this.initialIndex = 0});

  /// QA only: open on this tab (a review still should not need a tap chain).
  final int initialIndex;

  @override
  State<MainTabs> createState() => _MainTabsState();
}

class _MainTabsState extends State<MainTabs>
    with SingleTickerProviderStateMixin {
  late int _currentIndex = widget.initialIndex.clamp(0, 5);

  /// Double-back-to-exit window logic (round 5, item 5b).
  final DoubleBackGuard _exitGuard = DoubleBackGuard();

  /// Section titles shown by the collapsed smart header (item 4).
  static final _peekLines = [
    CharacterLines.of('tab0', salt: 0),
    '',
    CharacterLines.of('tab2', salt: 0),
    CharacterLines.of('tab3', salt: 0),
    CharacterLines.of('tab4', salt: 0),
    '',
  ];

  static List<String> _tabTitlesFor(AppLocalizations l10n) => [
        l10n.tabDiscover,
        l10n.tabShorts,
        l10n.tabRewards,
        l10n.tabMyList,
        l10n.tabProfile,
        l10n.tabGames,
      ];

  /// Progress (0..1) of the most recent in-progress Continue Watching
  /// entry, shown as a thin bar in the collapsed header. Null = no
  /// in-progress entry → the bar is hidden (never faked).
  double? _cwProgress;
  static bool _resumeShown = false; // once per app session
  String? _resumeSeriesId;

  /// Drives the collapsing app header on the Home tab.
  /// 1.0 = header fully shown, 0.0 = header fully hidden (only the tabs remain).
  late final AnimationController _headerController;

  /// Distance from the very top before we allow the header to hide, so a tiny
  /// scroll near the top does not flicker the header away.
  static const double _hideThreshold = 8;

  /// Which tab is on screen, shared with the tab children as a value: a tab
  /// tap rebuilds this shell (header, bar, stack index), and passing the index
  /// as a constructor flag rebuilt all six tab subtrees with it — both game
  /// boards included — on every tap.
  final ActiveTab _activeTab = ActiveTab();

  /// Built once. The children read [_activeTab] themselves, so a shell rebuild
  /// leaves them untouched (Element.updateChild short-circuits on an identical
  /// widget) and only the tab that changed answers the switch.
  late final List<Widget> _tabs = [
    const DiscoverContent(),
    // Round 4: the Shorts feed plays video — it needs to know when its
    // tab is not the visible one so clips pause (IndexedStack keeps
    // every tab mounted).
    ShortsContent(activeTab: _activeTab),
    const RewardsContent(),
    const MyListContent(),
    ProfileContent(
      onGoToRewards: () => _onTabTapped(2),
      onGoToMyList: () => _onTabTapped(3),
    ),
    GamesHub(
      activeTab: _activeTab,
      onClose: () => _onTabTapped(0),
    ),
  ];

  @override
  void initState() {
    super.initState();
    _headerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
      value: 1,
    );
    // Let pushed screens (e.g. the player after a failed unlock) jump to a
    // tab — see TabRouter.
    TabRouter.register(_onTabTapped);
    _activeTab.value = _currentIndex;
    // Round 5 (item 12): reaching the home shell arms the app lock —
    // this is the first "content" surface after splash routing, so an
    // enabled lock gates here, never during the splash/consent chain.
    AppLockService.instance.arm();
    // Pages pushed above these tabs hide the floating music button.
    WidgetsBinding.instance.addPostFrameCallback((_) => MusicRouteObserver.markBase());
    _loadContinueWatching();
    // Coin Thief: roll the day and resolve a finished quest. Never throws.
    // A strike or a payout moves the header coin chip with it.
    ThiefRuntime.instance.onBalance =
        (b) => context.read<UserProvider>().applyCoinBalance(b);
    unawaited(ThiefRuntime.instance.open());
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _maybeShowCharacterChoice();
      await _maybeShowInterests();
    });
    // No image ad opens unless Home is the visible tab with nothing above it:
    // never over Games or a running Snake/Match-3 board.
    ImageAdService.instance.gate =
        () => mounted && _currentIndex == 0 && _isTopRoute();
    _appOpenAd();
    // Repeating Home ad (dashboard: "Repeat every N seconds"): checked every 5 s
    // while Home is the visible screen.
    // The repeat's cadence is the ad's own repeatSeconds (40 s), capped by its
    // per-day count, so this tick only asks; the once-per-session and
    // ten-minute rules belong to the app-open and Home-entry ads.
    _syncAdTimer();
  }

  Timer? _adTimer;
  Timer? _appOpenTimeout;
  bool _appOpenPending = true;

  /// The repeat-ad tick only exists while Home is the visible tab. It used to
  /// run every 5 s for the whole session on every tab; the ad service rate
  /// limits it anyway, so the tick was pure wakeups.
  void _syncAdTimer() {
    final want = _currentIndex == 0;
    if (want && _adTimer == null) {
      _adTimer = Timer.periodic(const Duration(seconds: 5), (_) {
        if (!mounted || _currentIndex != 0 || !_isTopRoute() || _appOpenPending) {
          return;
        }
        ImageAdService.instance.triggerRepeat(context);
      });
    } else if (!want && _adTimer != null) {
      _adTimer!.cancel();
      _adTimer = null;
    }
  }

  bool _isTopRoute() => ModalRoute.of(context)?.isCurrent ?? false;

  /// The shell route's secondaryAnimation: it runs while anything is pushed
  /// above the shell and sits at 0 when nothing is. Watching it is how the
  /// app-open ad learns that the gates above Home have closed, without asking
  /// ModalRoute every two seconds for five minutes.
  Animation<double>? _above;

  void _watchAbove() {
    final anim = ModalRoute.of(context)?.secondaryAnimation;
    if (anim == null) return;
    _above = anim..addListener(_onAboveChanged);
  }

  void _onAboveChanged() {
    if (!_appOpenPending || !mounted) return;
    final anim = _above;
    if (anim != null && anim.value != 0) return;
    if (_currentIndex != 0 || !_isTopRoute()) return;
    _fireAppOpenAd();
  }

  void _fireAppOpenAd() {
    if (!_appOpenPending) return;
    _appOpenPending = false;
    _appOpenTimeout?.cancel();
    _appOpenTimeout = null;
    ImageAdService.instance.trigger(context, 'app_open');
  }

  /// App-open ad: waits until Home itself is on screen (not the world choice
  /// or another pushed screen), then fires once.
  Future<void> _appOpenAd() async {
    // Never fall through on a timeout: after ~80 s this used to fire the ad
    // over the companion chooser when onboarding was still open. The ad only
    // runs once Home itself is the top route, and is skipped for this launch
    // if that never happens within five minutes.
    //
    // The first look is one delayed check (the first-run gates are pushed a
    // frame or two after this shell mounts, so an immediate check would land
    // before them); after that the route animation above drives it.
    WidgetsBinding.instance.addPostFrameCallback((_) => _watchAbove());
    await Future<void>.delayed(const Duration(seconds: 2));
    if (!mounted || !_appOpenPending) return;
    _onAboveChanged();
    if (!_appOpenPending) return;
    _appOpenTimeout = Timer(const Duration(minutes: 5), () {
      _appOpenPending = false;
    });
  }

  /// First launch only: let the user pick a companion or Classic.
  Future<void> _maybeShowCharacterChoice() async {
    // A QA boot that names its screen is not here to answer first-run
    // questions. This chooser sat over the player on the controls run
    // (47945529791): the run had no companion define, so the shell pushed the
    // chooser over the screen under test and the taps went to it.
    if (QaBoot.straightToShell) return;
    final svc = context.read<CharacterService>();
    await svc.ready;
    if (!mounted) return;
    if (!svc.needsChoice) {
      // World already chosen (e.g. on the login screen): character splash.
      await CharacterSplash.maybeShow(context);
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute(
        fullscreenDialog: true, builder: (_) => const CharacterChoiceScreen()));
    if (mounted && svc.choice == null) {
      await svc.choose(CharacterService.classicId);
    }
    if (mounted) await CharacterSplash.maybeShow(context);
  }

  /// First run only: a short interest picker so Discover is not generic on
  /// day one. Skippable, and it never blocks the catalogue: it is a pushed
  /// route over an already-built Discover.
  static bool _interestsUp = false;

  /// Once per app session, not once per shell: an in-app route reset remounts
  /// the tabs, and re-asking then put the picker over whatever the viewer was
  /// doing (D14: the Arena match). Skipping counts as asked.
  static bool _interestsAsked = false;

  /// A QA boot opens one named screen; the first-run picker must not sit on
  /// top of it, which is what made the screen pass see the picker for its
  /// whole run.
  static const String _qaStartScreen = String.fromEnvironment('QA_START_SCREEN');
  static const String _qaStartRoute = String.fromEnvironment('QA_START_ROUTE');

  Future<void> _maybeShowInterests() async {
    // One picker at a time, whichever shell instance asks.
    if (_interestsUp || _interestsAsked) return;
    if (_qaStartScreen.isNotEmpty || _qaStartRoute.isNotEmpty) return;
    _interestsUp = true;
    _interestsAsked = true;
    try {
      if (await InterestPrefs.isDone()) return;
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(
          settings: const RouteSettings(name: InterestPickerScreen.routeName),
          fullscreenDialog: true,
          builder: (_) => const InterestPickerScreen()));
    } catch (_) {
      // Never let onboarding preferences keep anyone out of the app.
    } finally {
      _interestsUp = false;
    }
  }

  /// Latest in-progress Continue Watching entry → header progress bar.
  bool get _offerResume =>
      _currentIndex == 0 && !_resumeShown && _resumeSeriesId != null;

  Future<void> _loadContinueWatching() async {
    try {
      final history =
          (await DramaService.instance.fetchWatchHistory(limit: 5))
              .requireValue;
      if (!mounted) return;
      double? progress;
      for (final e in history) {
        if (!e.completed && e.episodeProgress > 0) {
          progress = e.episodeProgress;
          _resumeSeriesId = e.series.id.toString();
          break;
        }
      }
      if (progress != _cwProgress || _resumeSeriesId != null) {
        setState(() => _cwProgress = progress);
      }
    } catch (_) {
      // Header decoration only; failures keep the previous value.
    }
  }

  @override
  void dispose() {
    ImageAdService.instance.gate = null;
    WeatherService.instance.shortsActive = false;
    _activeTab.dispose();
    TabRouter.unregister(_onTabTapped);
    _adTimer?.cancel();
    _appOpenTimeout?.cancel();
    _above?.removeListener(_onAboveChanged);
    _headerController.dispose();
    super.dispose();
  }

  void _onTabTapped(int index) {
    if (_currentIndex != index) {
      AudioService.instance?.sfx('tab');
      setState(() => _currentIndex = index);
      _activeTab.value = index;
      WeatherService.instance.shortsActive = index == 1;
      if (index != 0) _resumeShown = true;
      _revealHeader();
      _exitGuard.reset();
      _syncAdTimer();
      // A tab tap is not a route change, so a pending app-open ad checks here.
      if (index == 0) _onAboveChanged();
      if (index == 0) {
        _loadContinueWatching();
        // A return to Home is a new visit, but the service still allows only
        // one ad per session and never twice on the same visit.
        ImageAdService.instance.noteHomeVisit();
        ImageAdService.instance.trigger(context, 'home');
      }
    }
  }

  bool _onHomeScroll(ScrollNotification notification) {
    // Only react to the Home tab's own vertical scrolling.
    if (_currentIndex != 0) return false;
    if (notification.metrics.axis != Axis.vertical) return false;

    if (notification is ScrollUpdateNotification) {
      final delta = notification.scrollDelta ?? 0;
      final pixels = notification.metrics.pixels;

      if (pixels <= _hideThreshold) {
        _revealHeader();
      } else if (delta > 0.5) {
        _hideHeader();
      } else if (delta < -0.5) {
        _revealHeader();
      }
    }
    return false;
  }

  void _hideHeader() {
    if (_headerController.status != AnimationStatus.reverse &&
        _headerController.value != 0) {
      _headerController.reverse();
    }
  }

  void _revealHeader() {
    if (_headerController.status != AnimationStatus.forward &&
        _headerController.value != 1) {
      _headerController.forward();
    }
  }

  Future<bool> _onWillPop() async {
    if (_currentIndex != 0) {
      _onTabTapped(0);
      return false;
    }
    // Round 5 (item 5b): first press arms the guard and tells the
    // user; a second press inside the window actually exits.
    if (_exitGuard.registerPress(DateTime.now())) {
      SystemNavigator.pop();
    } else if (mounted) {
      showAppToastInfo(context, (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).pressAgainToExit);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    // Keep-out zones read this: only the visible tab's zones count.
    BubbleKeepOut.currentTab = _currentIndex;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (!didPop) await _onWillPop();
      },
      child: Scaffold(
        backgroundColor: AppTheme.pageBackground(isDark),
        body: Stack(children: [
          Column(
            children: [
              if (_currentIndex != 5)
                // The header carries the coin pill, the badges and settings:
                // chrome, exactly like the tab bar. No overlay sits on it.
                ChromeKeepOut(
                  child: _CollapsingHeader(
                    controller: _headerController,
                    title: _tabTitlesFor((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))))[_currentIndex],
                    progress: _cwProgress,
                  ),
                ),
              // Coin Thief deadline, visible on every tab except Shorts, the
              // full-screen tab and Rewards (which shows the full card).
              if (_currentIndex != 1 && _currentIndex != 2 && _currentIndex != 5)
                ThiefBanner(onTap: () => _onTabTapped(2)),
              Expanded(
                child: NotificationListener<ScrollNotification>(
                  onNotification: _onHomeScroll,
                  // While the companion is on screen the feed gives up
                  // exactly the band the toast occupies, so the toast cannot
                  // cover a sponsor chip or a quest line.
                  child: ValueListenableBuilder<bool>(
                    valueListenable: CharacterPeek.visible,
                    builder: (_, peekUp, __) => AnimatedPadding(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOut,
                      padding: EdgeInsets.only(
                          // Rewards and Profile scroll to the tab bar: a reserved
                          // band there is just an empty strip under clipped rows.
                          bottom: (peekUp &&
                                  _currentIndex != 2 &&
                                  _currentIndex != 4)
                              ? CharacterPeek.reservedHeight
                              : 0),
                      child: IndexedStack(
                        index: _currentIndex,
                        children: [
                          for (var i = 0; i < _tabs.length; i++)
                            // Every tab stays mounted, so tell the pack
                            // characters inside whether theirs is the tab on
                            // screen: a figure on a hidden tab must not hold
                            // the single animation slot.
                            PackTabVisibility(
                              visible: i == _currentIndex,
                              child: BubbleTabScope(index: i, child: _tabs[i]),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              // Mini player: the episode the viewer left, still playing.
              // Not on Shorts or the full-screen tab - both are already
              // full-bleed video and a second surface there is noise.
              if (_currentIndex != 1 && _currentIndex != 5)
                const MiniPlayerBar(),
              // Chrome: no overlay ever draws here. Registered rather than
              // assumed, so the peek and the coin bubble both see it.
              ChromeKeepOut(
                child: MainTabBar(
                  currentIndex: _currentIndex,
                  onTap: _onTabTapped,
                  isDark: isDark,
                ),
              ),
            ],
          ),
          // The companion walks in on each tab (not over Shorts video) and
          // walks out again. Nothing in Classic.
          if (_currentIndex != 1 && _currentIndex != 5)
            Positioned(
              // Inset from the edge: the figure was cut by the screen's left
              // border.
              left: 8,
              // Above the tab bar, not on it: the figure stood over the
              // DISCOVER and SHORTS labels. The bar is 7% of the screen plus
              // the system inset, so the figure's feet clear it by 6.
              bottom: MediaQuery.of(context).size.height * 0.07 +
                  MediaQuery.of(context).padding.bottom +
                  6,
              child: IgnorePointer(
                ignoring: false,
                // An Arena room holds the companion off while it is up.
                child: ValueListenableBuilder<int>(
                    valueListenable: CharacterPeek.held,
                    builder: (context, held, child) =>
                        held > 0 ? const SizedBox.shrink() : child!,
                    child: GestureDetector(
                  onTap: _offerResume
                      ? () {
                          _resumeShown = true;
                          DramaNav.openSeriesById(context, _resumeSeriesId!);
                        }
                      : null,
                  child: PeekBand(
                      child: CharacterPeek(
                    key: ValueKey(_offerResume ? 'resume-peek' : 'tab-peek'),
                    line: _offerResume
                        ? CharacterLines.of('continue', salt: 0)
                        : _peekLines[_currentIndex],
                    pose: _currentIndex == 2 ? 'celebrate' : 'greeting',
                    height: 150,
                  )),
                ),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

/// The `RadioPod` app header row that smoothly collapses and fades as the Home
/// feed is scrolled down, letting the tab chips rise into its place. The top
/// status-bar inset is always preserved so content never slides under the notch.
///
/// Round 5 (item 4 — "smart header"): instead of vanishing completely,
/// the header collapses INTO a slim frosted bar that keeps the current
/// section title visible plus a thin Continue Watching progress bar
/// (hidden when there is no in-progress entry).
class _CollapsingHeader extends StatefulWidget {
  const _CollapsingHeader({
    required this.controller,
    required this.title,
    required this.progress,
  });

  final AnimationController controller;

  /// Contextual section title for the collapsed slim bar.
  final String title;

  /// Continue Watching progress 0..1, or null to hide the bar.
  final double? progress;

  @override
  State<_CollapsingHeader> createState() => _CollapsingHeaderState();
}

class _CollapsingHeaderState extends State<_CollapsingHeader> {
  late final CurvedAnimation curved;

  @override
  void initState() {
    super.initState();
    curved = CurvedAnimation(
      parent: widget.controller,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
  }

  @override
  void dispose() {
    curved.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final topInset = MediaQuery.of(context).padding.top;

    return Container(
      color: AppTheme.pageBackground(isDark),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(height: topInset),
          AnimatedBuilder(
            animation: curved,
            builder: (context, child) {
              final t = curved.value;
              return ClipRect(
                child: Align(
                  alignment: Alignment.topCenter,
                  heightFactor: t,
                  child: Opacity(
                    opacity: t.clamp(0.0, 1.0),
                    child: child,
                  ),
                ),
              );
            },
            child: const AppHeader(includeTopSafeArea: false),
          ),
          // Slim smart bar: grows in exactly as the full header leaves.
          AnimatedBuilder(
            animation: curved,
            builder: (context, _) {
              final t = curved.value;
              final height = (1 - t) * 38.0;
              if (height < 1) return const SizedBox.shrink();
              return ClipRect(
                child: SizedBox(
                  height: height,
                  child: Opacity(
                    opacity: (1 - t).clamp(0.0, 1.0),
                    child: SlimSmartBar(
                      title: widget.title,
                      progress: widget.progress,
                      isDark: isDark,
                      balance:
                          context.watch<UserProvider>().user?.coinBalance ?? 0,
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// The collapsed form of the smart header: frosted slim bar with the
/// current section title and an optional watch-progress hairline.
class SlimSmartBar extends StatelessWidget {
  const SlimSmartBar({super.key, 
    required this.title,
    required this.progress,
    required this.isDark,
    required this.balance,
  });

  final String title;
  final double? progress;
  final bool isDark;

  /// The profile balance, used until the live feed has a value.
  final int balance;

  @override
  Widget build(BuildContext context) {
    final bg = AppTheme.pageBackground(isDark);
    final textColor =
        isDark ? AppTheme.textPrimaryDark : AppTheme.textPrimaryLight;
    return ClipRect(
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          color: bg.withValues(alpha: 0.78),
          child: Column(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: textColor,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                      // The balance survives the collapse: same chip, same
                      // feed, same tap as the expanded header.
                      HeaderCoinChip(
                        isDark: isDark,
                        badgeHeight: 26,
                        fallbackBalance: balance,
                        showLabel: true,
                      ),
                    ],
                  ),
                ),
              ),
              if (progress != null)
                LinearProgressIndicator(
                  value: progress!.clamp(0.0, 1.0),
                  minHeight: 2,
                  backgroundColor: textColor.withValues(alpha: 0.12),
                  valueColor:
                      AlwaysStoppedAnimation<Color>(AppTheme.accentBlue),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
