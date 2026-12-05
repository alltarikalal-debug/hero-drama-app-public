import 'dart:io';

import '../../services/character/character_service.dart';
import '../character/character_choice_screen.dart';
import '../../l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import '../app_settings/sound_settings_screen.dart';
import 'drama_navigation.dart';
import '../character/progress_screen.dart';
import '../scrapbook/scrapbook_screen.dart';
import '../trial/trial_screen.dart';
import '../watchparty/watchparty_lobby_screen.dart';
import '../character/widgets/character_peek.dart';
import '../../services/home_prefs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide Provider;
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:sizer/sizer.dart';

import '../../core/app_export.dart';
import '../../theme/world_theme.dart';
import '../../models/user/user_model.dart';
import '../../services/auth/auth_service.dart';
import '../../services/legal_url_launcher.dart';
import '../../providers/app/user_provider.dart';
import '../../services/api/mock_api.dart';
import '../../widgets/top_toast.dart';
import '../account/account_helpers.dart';
import '../account/coin_history_screen.dart';
import '../account/edit_profile_screen.dart';
import '../purchase_history/purchase_history_screen.dart';
import '../app_settings/widgets/email_auth_bottom_sheet.dart';
import '../app_settings/widgets/sign_in_options_bottom_sheet.dart';
import 'widgets/coin_balance_header.dart';
import 'widgets/viewer_badges_card.dart';
import '../../widgets/bubble_keepout.dart';
import '../../services/paywall_preload_service.dart';

/// Profile tab — the account hub.
class ProfileContent extends ConsumerStatefulWidget {
  const ProfileContent({super.key, this.onGoToRewards, this.onGoToMyList});

  /// Callbacks to switch the parent MainTabs to another tab.
  final VoidCallback? onGoToRewards;
  final VoidCallback? onGoToMyList;

  @override
  ConsumerState<ProfileContent> createState() => _ProfileContentState();
}

class _ProfileContentState extends ConsumerState<ProfileContent> {
  final ValueNotifier<bool> _googleBusy = ValueNotifier(false);
  final ValueNotifier<bool> _appleBusy = ValueNotifier(false);

  void _onBalance() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    // The header chip reads this feed; the profile must show the same number.
    MockApi.balanceFeed.addListener(_onBalance);
  }

  @override
  void dispose() {
    MockApi.balanceFeed.removeListener(_onBalance);
    _googleBusy.dispose();
    _appleBusy.dispose();
    super.dispose();
  }

  // ── Link account (guests) ──────────────────────────────────────────────
  Future<void> _showLinkAccountSheet() async {
    await SignInOptionsBottomSheet.show(
      context,
      googleLoadingListenable: _googleBusy,
      appleLoadingListenable: _appleBusy,
      onGoogle: _handleGoogle,
      onApple: _handleApple,
      onEmail: () {
        Navigator.of(context).pop();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          final isDark = Theme.of(context).brightness == Brightness.dark;
          showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            useSafeArea: true,
            backgroundColor: AppTheme.elevatedPanelBackground(isDark),
            shape: AppTheme.settingsSheetShape,
            builder: (_) => const EmailAuthBottomSheet(),
          );
        });
      },
    ).whenComplete(() {
      _googleBusy.value = false;
      _appleBusy.value = false;
    });
  }

  Future<void> _handleGoogle() async {
    if (_googleBusy.value) return;
    _googleBusy.value = true;
    try {
      final ok = await AuthService.instance.signInWithGoogle();
      if (!mounted) return;
      if (ok) {
        showTopToastSuccess(context, (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).profileAccountLinked);
        await Provider.of<UserProvider>(context, listen: false)
            .refreshUser(syncProStatus: true);
        if (Navigator.of(context).canPop()) Navigator.of(context).pop();
      } else {
        showTopToastError(context, (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).profileGoogleLinkFailed);
      }
    } catch (e) {
      if (mounted) {
        showTopToastError(context, AuthService.instance.getAuthErrorMessage(e));
      }
    } finally {
      _googleBusy.value = false;
    }
  }

  Future<void> _handleApple() async {
    if (_appleBusy.value) return;
    if (!Platform.isIOS && !Platform.isMacOS) {
      showTopToastError(context, (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).profileAppleOnlyIos);
      return;
    }
    _appleBusy.value = true;
    try {
      final ok = await AuthService.instance.signInWithApple();
      if (!mounted) return;
      if (ok) {
        showTopToastSuccess(context, (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).profileAccountLinked);
        await Provider.of<UserProvider>(context, listen: false)
            .refreshUser(syncProStatus: true);
        if (Navigator.of(context).canPop()) Navigator.of(context).pop();
      } else {
        showTopToastError(context, (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).profileAppleLinkFailed);
      }
    } catch (e) {
      if (mounted) {
        showTopToastError(context, AuthService.instance.getAuthErrorMessage(e));
      }
    } finally {
      _appleBusy.value = false;
    }
  }

  // ── Navigation helpers ─────────────────────────────────────────────────
  Future<void> _openEditProfile(UserModel user) async {
    final updated = await Navigator.of(context).push<UserModel>(
      MaterialPageRoute(builder: (_) => EditProfileScreen(user: user)),
    );
    if (updated != null && mounted) {
      await Provider.of<UserProvider>(context, listen: false).refreshUser();
    }
  }

  void _openCoinHistory(int balance) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => CoinHistoryScreen(balance: balance)),
    );
  }

  void _openLegal() {
    if (!tryPushLegal(context)) {
      // '/legal' route not registered yet — fall back to the configured
      // legal URLs so the row is never dead.
      LegalUrlLauncher.openPrivacy(context);
    }
  }

  Future<void> _confirmLogout() async {
    final isGuest =
        Provider.of<UserProvider>(context, listen: false).isAnonymous;
    if (isGuest) {
      // A guest's library lives on the anonymous account and
      // signOutToLogin deliberately does NOT re-sign-in anonymously — so
      // for a guest this tap is permanent data loss, not a log out. Say so,
      // and offer the link path (which relinks the guest's data onto the
      // real account) before letting it happen.
      final action = await showDialog<String>(
        context: context,
        builder: (ctx) {
          final l10n = AppLocalizations.of(ctx) ??
              lookupAppLocalizations(const Locale('en'));
          final scheme = Theme.of(ctx).colorScheme;
          return AlertDialog(
            title: Text(l10n.guestLogoutTitle),
            // The same two keys and the same weight as the settings dialog:
            // one voice for both screens.
            content: Text(
                '${l10n.guestLogoutBody}\n\n${l10n.guestLogoutHint}'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, 'cancel'),
                  style: TextButton.styleFrom(
                      foregroundColor: scheme.onSurfaceVariant),
                  child: Text(l10n.cancel)),
              TextButton(
                  onPressed: () => Navigator.pop(ctx, 'logout'),
                  style: TextButton.styleFrom(foregroundColor: scheme.error),
                  child: Text(l10n.guestLogoutAnyway)),
              ElevatedButton(
                  onPressed: () => Navigator.pop(ctx, 'link'),
                  style: ElevatedButton.styleFrom(
                      backgroundColor: scheme.primary,
                      foregroundColor: scheme.onPrimary),
                  child: Text(l10n.guestLogoutLink)),
            ],
          );
        },
      );
      if (!mounted) return;
      if (action == 'link') {
        await _showLinkAccountSheet();
        return;
      }
      if (action != 'logout') return;
    } else {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text((AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))).profileLogoutTitle),
          content: Text((AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))).profileLogoutBody),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text((AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))).cancel)),
            ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text((AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))).profileLogout)),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    try {
      await AuthService.instance.signOutToLogin();
    } catch (e) {
      if (mounted) {
        showTopToastError(context, AuthService.instance.getAuthErrorMessage(e));
      }
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil('/login', (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        isDark ? AppTheme.textPrimaryDark : AppTheme.textPrimaryLight;
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    final userProvider = context.watch<UserProvider>();
    final user = userProvider.user;
    final isVip = userProvider.isPro;
    final isGuest = userProvider.isAnonymous;
    final coins = MockApi.balanceFeed.value ?? user?.coinBalance ?? 0;

    final name = (user?.displayName?.isNotEmpty ?? false)
        ? user!.displayName!
        : (isGuest ? l10n.profileGuest : (user?.email ?? l10n.profileMember));
    final provider = providerLabel(user, l10n);

    String? vipExpiry;
    if (isVip && user?.subscriptionExpirationDate != null) {
      final parsed = DateTime.tryParse(user!.subscriptionExpirationDate!);
      if (parsed != null) {
        vipExpiry = l10n.profileVipUntil(DateFormat.yMMMd().format(parsed.toLocal()));
      }
    }

    // The whole profile page is a keep-out zone: it is dense rows of text and
    // taps with no clean landing area, so a poster bubble waits instead of
    // sitting on a setting.
    return BubbleKeepOutZone(
      // A gap under the header's gold hairline: a scrolled row used to be cut
      // right against it and read as a sliver of card (owner report, 19:53).
      child: Padding(
        padding: const EdgeInsets.only(top: 6),
        child: ListView(
      padding: EdgeInsets.only(top: 2.h, bottom: 4.h + 32),
      children: [
        // ── Identity header ──────────────────────────────────────────────
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 4.w),
          child: Row(
            children: [
              accountAvatar(user: user, displayName: name),
              SizedBox(width: 4.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: textColor,
                            fontSize: 15.sp,
                            fontWeight: FontWeight.w800)),
                    SizedBox(height: 0.4.h),
                    Text(
                      isGuest ? l10n.profileGuestAccount : (user?.email ?? ''),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: textColor.withValues(alpha: 0.6),
                          fontSize: 10.sp),
                    ),
                    SizedBox(height: 0.6.h),
                    Wrap(
                      spacing: 2.w,
                      runSpacing: 0.5.h,
                      children: [
                        _chip(
                          label: provider,
                          textColor: textColor,
                          filled: false,
                        ),
                        _chip(
                          label: isVip ? l10n.profileVipMember : l10n.profileFreeMember,
                          textColor: textColor,
                          filled: isVip,
                        ),
                        if (vipExpiry != null)
                          _chip(
                              label: vipExpiry,
                              textColor: textColor,
                              filled: false),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        // No reserved bubble band: the empty slot read as a collapsed section
        // (about 90 dp of nothing between the member chips and the Go VIP card,
        // screen pass 1.1.9g). The bubble layer still lands here when the page
        // has a clear spot, exactly as it does on the other tabs.
        SizedBox(height: 1.h),

        // Absent, not greyed: with nothing to sell the row does not exist and
        // the list closes up, so no dead end is reachable from Profile.
        if (!isVip && PaywallPreloadService.instance.showsUpgradeControls)
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 4.w),
            child: _UpgradeBanner(
              onTap: () => Navigator.pushNamed(context, '/pricing'),
            ),
          ),
        SizedBox(height: 1.5.h),

        // ── Stat row (preserved) ─────────────────────────────────────────
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 4.w),
          child: Row(
            children: [
              Expanded(
                child: _StatTile(
                  glyph: const CoinGlyph(size: 22),
                  value: '$coins',
                  label: l10n.profileCoins,
                  onTap: () => _openCoinHistory(coins),
                ),
              ),
              SizedBox(width: 3.w),
              Expanded(
                child: _StatTile(
                  icon: Icons.bookmark_rounded,
                  value: l10n.tabMyList,
                  label: l10n.profileCollection,
                  onTap: widget.onGoToMyList,
                ),
              ),
            ],
          ),
        ),
        const ViewerBadgesCard(),
        SizedBox(height: 1.h),

        // ── Account menu ─────────────────────────────────────────────────
        _menuCard(context, textColor, isDark, [
          if (user != null)
            _MenuItem(Icons.edit_rounded, l10n.profileEditProfile,
                () => _openEditProfile(user)),
          _MenuItem(
              Icons.auto_awesome_rounded,
              l10n.profileCompanionName(context.watch<CharacterService>().current?.name ?? l10n.worldClassic),
              () => DramaNav.pushOnce(context,
                  key: 'character-choice',
                  builder: (_) => const CharacterChoiceScreen())),
          // Classic has no world layer, so it has no level ring or XP either:
          // the row was the back door into it.
          if (!context.watch<CharacterService>().isClassic)
            _MenuItem(
                Icons.trending_up_rounded,
                l10n.profileLevelProgress,
                () => DramaNav.pushOnce(context,
                    key: 'progress',
                    builder: (_) => const ProgressScreen())),
          _MenuItem(
              Icons.groups_rounded,
              l10n.watchpartyTitle,
              () => DramaNav.pushOnce(context,
                  key: 'watch-party',
                  builder: (_) => const WatchPartyLobbyScreen())),
          _MenuItem(
              Icons.photo_album_rounded,
              l10n.profileScrapbook,
              () => DramaNav.pushOnce(context,
                  key: 'scrapbook', builder: (_) => const ScrapbookScreen())),
          _MenuItem(
              Icons.hourglass_bottom_rounded,
              l10n.profileFreeTrial,
              () => DramaNav.pushOnce(context,
                  key: 'trial', builder: (_) => const TrialScreen())),
          _MenuItem(
              Icons.volume_up_rounded,
              l10n.profileSound,
              () => DramaNav.pushOnce(context,
                  key: 'sound-settings',
                  builder: (_) => const SoundSettingsScreen())),
          _MenuItem(Icons.public_rounded, l10n.profileChangeWorld,
              () => SmartBackButton.changeWorld(context)),
          if (!context.watch<CharacterService>().isClassic)
            _MenuItem(Icons.logout_rounded, l10n.profileExitWorldClassic,
                () => SmartBackButton.exitWorld(context)),
          // Worlds-layer rows: Classic Home has no Arena card and no
          // companion banner, so these toggles do nothing there.
          if (!context.watch<CharacterService>().isClassic) ...[
            _MenuItem(Icons.emoji_events_rounded,
                HomePrefs.instance.showArena.value ? l10n.profileArenaCardOn : l10n.profileArenaCardOff,
                () async {
              await HomePrefs.instance
                  .setArena(!HomePrefs.instance.showArena.value);
              if (mounted) setState(() {});
            }),
            _MenuItem(Icons.face_retouching_natural_rounded,
                HomePrefs.instance.showCompanion.value ? l10n.profileCompanionBannerOn : l10n.profileCompanionBannerOff,
                () async {
              await HomePrefs.instance
                  .setCompanion(!HomePrefs.instance.showCompanion.value);
              if (mounted) setState(() {});
            }),
          ],
          _MenuItem(null, l10n.profileMyCoins(coins),
              () => _openCoinHistory(coins), glyph: const CoinGlyph(size: 20)),
          if (isVip || PaywallPreloadService.instance.showsUpgradeControls)
            _MenuItem(Icons.workspace_premium_rounded, l10n.profileSubscription, () {
            if (isVip) {
              // One tap, one place: the subscriber gets the management hint
              // only, not the hint plus a pricing page for plans they hold.
              showTopToastInfo(context,
                  l10n.profileSubscriptionsManaged);
              return;
            }
            Navigator.pushNamed(context, '/pricing');
          }),
          // Round 4: PurchaseHistoryScreen was orphaned (no caller) while
          // its endpoint was missing; both now exist — GET /user/orders.
          _MenuItem(Icons.receipt_long_outlined, l10n.profilePurchaseHistory, () {
            DramaNav.pushOnce(context,
                key: 'purchase-history',
                builder: (_) => const PurchaseHistoryScreen());
          }),
          if (isGuest)
            _MenuItem(
                Icons.link_rounded, l10n.profileLinkAccount, _showLinkAccountSheet),
          _MenuItem(Icons.card_giftcard_rounded, l10n.profileRewardsCoins,
              widget.onGoToRewards),
          _MenuItem(
              Icons.bookmark_border_rounded, l10n.tabMyList, widget.onGoToMyList),
          _MenuItem(Icons.settings_rounded, l10n.settings,
              () => Navigator.pushNamed(context, '/app-settings')),
          _MenuItem(Icons.privacy_tip_outlined, l10n.profileAccountPrivacy,
              () => Navigator.pushNamed(context, '/app-settings')),
          _MenuItem(Icons.description_outlined, l10n.profileLegal, _openLegal),
        ]),
        SizedBox(height: 2.h),

        // ── Log out ──────────────────────────────────────────────────────
        if (!isGuest)
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 4.w),
            child: OutlinedButton.icon(
              onPressed: _confirmLogout,
              icon: const Icon(Icons.logout_rounded),
              label: Text(l10n.profileLogout),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.accentBlue,
                padding: EdgeInsets.symmetric(vertical: 1.4.h),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),
      ],
        ),
      ),
    );
  }

  Widget _chip(
      {required String label, required Color textColor, required bool filled}) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 2.5.w, vertical: 0.3.h),
      decoration: BoxDecoration(
        gradient: filled
            ? const LinearGradient(
                colors: [Color(0xFFFFD54F), Color(0xFFFFB300)])
            : null,
        color: filled ? null : textColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: filled ? Colors.black87 : textColor.withValues(alpha: 0.7),
          fontSize: 8.5.sp,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _menuCard(BuildContext context, Color textColor, bool isDark,
      List<_MenuItem> items) {
    // A Material, not a decorated Container: the menu rows are ListTiles, and
    // a ListTile inside a DecoratedBox with a background colour paints its ink
    // splash on the Material above the box, so the box hides it. Every row on
    // this card gave no tap feedback (and Flutter asserts about it in debug).
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 4.w),
      child: Material(
        color: isDark ? AppTheme.cardDarkBlue : AppTheme.cardLight,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            for (int i = 0; i < items.length; i++) ...[
            ListTile(
              leading: items[i].glyph ??
                  Icon(items[i].icon!, color: textColor.withValues(alpha: 0.8)),
              title: Text(items[i].label,
                  style: TextStyle(
                      color: textColor,
                      fontSize: 11.sp,
                      fontWeight: FontWeight.w600)),
              trailing: Icon(Icons.chevron_right_rounded,
                  color: textColor.withValues(alpha: 0.4)),
              onTap: items[i].onTap,
            ),
            if (i != items.length - 1)
              Divider(
                  height: 1,
                  indent: 4.w,
                  endIndent: 4.w,
                  color: textColor.withValues(alpha: 0.06)),
            ],
          ],
        ),
      ),
    );
  }
}

class _MenuItem {
  const _MenuItem(this.icon, this.label, this.onTap, {this.glyph});
  final IconData? icon;

  /// A coin amount shows the coin art instead of a tinted icon.
  final Widget? glyph;
  final String label;
  final VoidCallback? onTap;
}

class _StatTile extends StatelessWidget {
  const _StatTile(
      {this.icon, this.glyph, required this.value, required this.label, this.onTap});
  final IconData? icon;

  /// A coin amount shows the coin art instead of a tinted icon.
  final Widget? glyph;
  final String value;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        isDark ? AppTheme.textPrimaryDark : AppTheme.textPrimaryLight;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 1.6.h),
        decoration: BoxDecoration(
          color: isDark ? AppTheme.cardDarkBlue : AppTheme.cardLight,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            glyph ?? Icon(icon!, color: AppTheme.accentBlue, size: 22),
            SizedBox(height: 0.6.h),
            Text(value,
                style: TextStyle(
                    color: textColor,
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w800)),
            Text(label,
                style: TextStyle(
                    color: textColor.withValues(alpha: 0.5), fontSize: 8.5.sp)),
          ],
        ),
      ),
    );
  }
}

class _UpgradeBanner extends StatelessWidget {
  const _UpgradeBanner({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 2.h),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            colors: WorldTheme.accent == null
                ? const [Color(0xFF2A1512), Color(0xFF4A241A)]
                : [AppTheme.surfaceDark, AppTheme.cardDarkBlue],
          ),
          border:
              Border.all(color: const Color(0xFFFFB300).withValues(alpha: 0.4)),
        ),
        child: Row(
          children: [
            const CoinGlyph(size: 30),
            SizedBox(width: 3.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).goVip,
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 12.sp,
                          fontWeight: FontWeight.w800)),
                  Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).profileUpgradeSubtitle,
                      style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.7),
                          fontSize: 9.sp)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Colors.white),
          ],
        ),
      ),
    );
  }
}
