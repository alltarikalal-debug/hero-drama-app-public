import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sizer/sizer.dart';

import '../core/app_export.dart';
import '../l10n/app_localizations.dart';
import '../services/paywall_preload_service.dart';
import '../qa/test_flags.dart';
import '../presentation/app_settings/app_settings.dart';
import '../presentation/drama/widgets/coin_balance_header.dart';
import '../presentation/account/coin_history_screen.dart';
import '../presentation/notifications/notifications_screen.dart';
import '../services/drama/drama_service.dart';
import '../services/marketing/marketing_event_names.dart';
import '../providers/app/user_provider.dart';
import '../services/api/mock_api.dart';
import 'light_line.dart';
import '../widgets/discount_offer.dart';
import 'header_glass_chip.dart';
import 'music_mute_button.dart';

/// Where a flying coin should land: the coin glyph in the header chip.
class CoinTarget {
  static final List<GlobalKey> keys = [];

  /// Screen rect of the first visible header coin, or null if none is shown.
  static Rect? rect() {
    for (final k in keys.reversed) {
      final ro = k.currentContext?.findRenderObject();
      if (ro is RenderBox && ro.attached && ro.hasSize) {
        final o = ro.localToGlobal(Offset.zero);
        if (o.dy >= 0) return o & ro.size;
      }
    }
    return null;
  }
}

class AppHeader extends StatefulWidget {
  const AppHeader({super.key, this.includeTopSafeArea = true});

  /// When false, the top status-bar inset is not reserved here (the caller is
  /// expected to provide a persistent spacer). Used by the collapsing header
  /// in the main tab shell.
  final bool includeTopSafeArea;

  static EdgeInsets pagePadding(BuildContext context) =>
      EdgeInsets.symmetric(horizontal: 4.w, vertical: 2.h);

  @override
  State<AppHeader> createState() => _AppHeaderState();
}

class _AppHeaderState extends State<AppHeader> {
  final GlobalKey _coinKey = GlobalKey();


  int _notificationCount = 0;

  @override
  void initState() {
    super.initState();
    CoinTarget.keys.add(_coinKey);
    // Reading a notification moves the badge at once, from wherever the read
    // happened: the count used to be loaded once when the header was built and
    // again only when the list was closed, so the number looked stuck.
    MockApi.unreadFeed.addListener(_onUnreadFeed);
    _loadNotifications();
  }

  void _onUnreadFeed() {
    if (!mounted) return;
    setState(() => _notificationCount = MockApi.unreadFeed.value);
  }

  @override
  void dispose() {
    CoinTarget.keys.remove(_coinKey);
    MockApi.unreadFeed.removeListener(_onUnreadFeed);
    super.dispose();
  }

  Future<void> _loadNotifications() async {
    // Badge decoration: a failed count deliberately shows no badge.
    final count =
        (await DramaService.instance.fetchUnreadNotificationCount())
            .valueOr(0);
    if (!mounted) return;
    MockApi.unreadFeed.value = count;
    setState(() => _notificationCount = count);
  }

  @override
  Widget build(BuildContext context) {
    // The bell and the gear are tappable controls on every tab: each one gets
    // a name, and the unread count is announced as the bell's own value.
    final l10n = AppLocalizations.of(context) ??
        lookupAppLocalizations(const Locale('en'));
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final badgeHeight = 14.sp + 3.w;
    final userProvider = context.watch<UserProvider>();
    final isPro = TestFlags.forceProForTest || userProvider.isPro;
    final coins = userProvider.user?.coinBalance ?? 0;

    final inner = Padding(
      padding: AppHeader.pagePadding(context),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.asset(
              'assets/images/app_icon.png',
              width: 7.w,
              height: 7.w,
              fit: BoxFit.cover,
            ),
          ),
          // Clearance for the tile: the coin chip used to sit on its edge and
          // the tile read as clipped (owner report, 19:53).
          SizedBox(width: 2.w),
          const Spacer(),
          HeaderCoinChip(
            isDark: isDark,
            badgeHeight: badgeHeight,
            fallbackBalance: coins,
            coinKey: _coinKey,
          ),
          // Day streak, only when there is one: a check-in updates it live.
          ValueListenableBuilder<int?>(
            valueListenable: MockApi.streakFeed,
            builder: (_, streak, __) {
              if (streak == null || streak <= 0) return const SizedBox.shrink();
              return Padding(
                padding: EdgeInsets.only(left: 2.w),
                child: HeaderGlassChip(
                  isDark: isDark,
                  height: badgeHeight,
                  borderRadius: BorderRadius.circular(badgeHeight / 2),
                  padding: EdgeInsets.symmetric(horizontal: 2.w),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.local_fire_department_rounded,
                          size: 12.sp, color: const Color(0xFFFF7A45)),
                      SizedBox(width: 0.8.w),
                      Text(
                        '$streak',
                        style: TextStyle(
                          fontSize: 10.sp,
                          fontWeight: FontWeight.w800,
                          color: isDark
                              ? AppTheme.textPrimaryDark
                              : AppTheme.textPrimaryLight,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          SizedBox(width: 2.w),
          // The first control in the header on every tab. It used to draw for
          // every non-subscriber whether or not anything was for sale, so
          // tapping it opened a paywall reading "no plans available" with no
          // price and no plan. Nothing to sell means no chip.
          if (!isPro && PaywallPreloadService.instance.showsUpgradeControls) ...[
            HeaderGlassProChip(
              isDark: isDark,
              height: badgeHeight,
              onTap: () async {
                await presentPaywallWithDiscount(
                  context,
                  trigger: PaywallTrigger.header,
                );
                if (!context.mounted) return;
                await context.read<UserProvider>().refreshUser(
                      syncProStatus: true,
                    );
              },
            ),
            SizedBox(width: 2.w),
          ],
          // The music switch belongs to the header, in its own place: as a
          // floating button over the page it sat on Claim buttons, the sponsor
          // bar's close control and the picker CTA (owner report).
          const MusicMuteButton(),
          SizedBox(width: 2.w),
          Stack(
            clipBehavior: Clip.none,
            children: [
              HeaderGlassIconButton(
                isDark: isDark,
                badgeHeight: badgeHeight,
                icon: Icons.notifications_outlined,
                semanticLabel: l10n.notifications,
                // The count belongs to the bell, not to a separate node that
                // announced a bare number next to it.
                semanticValue:
                    _notificationCount > 0 ? '$_notificationCount' : null,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const NotificationsScreen(),
                    ),
                  ).then((_) => _loadNotifications());
                },
              ),
              if (_notificationCount > 0)
                Positioned(
                  // The bell's tap box is 48 dp and the glass inside it is
                  // badgeHeight (D47), so the badge hangs off the glass corner,
                  // not the box corner.
                  right: (HeaderGlassIconButton.minTapTarget - badgeHeight) / 2 - 1,
                  top: (HeaderGlassIconButton.minTapTarget - badgeHeight) / 2 - 1,
                  child: ExcludeSemantics(
                    child: CircleAvatar(
                    radius: 7,
                    backgroundColor: AppTheme.accentBlue,
                    child: Text(
                      _notificationCount > 9 ? '9+' : '$_notificationCount',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          SizedBox(width: 2.w),
          HeaderGlassIconButton(
            isDark: isDark,
            badgeHeight: badgeHeight,
            icon: Icons.settings_rounded,
            semanticLabel: l10n.settings,
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AppSettings()),
              );
            },
          ),
        ],
      ),
    );

    final content = Stack(
      clipBehavior: Clip.none,
      children: [
        inner,
        const Positioned(left: 16, right: 16, bottom: 0, child: LightLine()),
      ],
    );
    if (!widget.includeTopSafeArea) return content;
    return SafeArea(bottom: false, child: content);
  }
}

/// The header's coin chip, in one place so the expanded header and the
/// collapsed slim bar show the same balance the same way.
///
/// Live balance comes from [MockApi.balanceFeed]; before the feed has a value
/// the caller's [fallbackBalance] (the user profile's balance) is shown. The
/// chip is tappable in both states and opens the wallet history.
class HeaderCoinChip extends StatelessWidget {
  const HeaderCoinChip({
    super.key,
    required this.isDark,
    required this.badgeHeight,
    required this.fallbackBalance,
    this.coinKey,
    this.showLabel = false,
  });

  final bool isDark;
  final double badgeHeight;
  final int fallbackBalance;

  /// The key registered with CoinTarget, so the coin-bubble layer can find the
  /// chip. Only the expanded header registers it.
  final Key? coinKey;

  /// The collapsed bar has room for the word; the expanded row does not, so it
  /// carries the same word as a semantics label instead.
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final textColor =
        isDark ? AppTheme.textPrimaryDark : AppTheme.textPrimaryLight;
    return Semantics(
      button: true,
      label: 'Coins',
      child: GestureDetector(
        key: const Key('header_coin_chip'),
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => CoinHistoryScreen(balance: fallbackBalance),
          ),
        ),
        // A real touch target in both states: the chip is short, so the tap
        // area is grown to 40 px without changing how the chip looks.
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40, minWidth: 40),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: IntrinsicWidth(
              child: HeaderGlassChip(
            isDark: isDark,
            height: badgeHeight,
            borderRadius: BorderRadius.circular(badgeHeight / 2),
            padding: EdgeInsets.symmetric(horizontal: 2.5.w),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (coinKey != null)
                  KeyedSubtree(key: coinKey!, child: const CoinGlyph(size: 14))
                else
                  const CoinGlyph(size: 14),
                SizedBox(width: 1.w),
                ValueListenableBuilder<int?>(
                  valueListenable: MockApi.balanceFeed,
                  builder: (_, feed, __) => Text(
                    showLabel ? 'Coins ${feed ?? fallbackBalance}' : '${feed ?? fallbackBalance}',
                    style: TextStyle(
                      fontSize: 10.sp,
                      fontWeight: FontWeight.w800,
                      color: textColor,
                    ),
                  ),
                ),
              ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
