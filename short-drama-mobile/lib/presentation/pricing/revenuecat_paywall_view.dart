import 'package:flutter/material.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:provider/provider.dart';

import '../../core/zt.dart';
import '../../l10n/app_localizations.dart';
import '../../services/legal_url_launcher.dart';
import '../../services/paywall_preload_service.dart';
import '../../services/revenuecat_service.dart';
import '../../providers/app/user_provider.dart';
import '../../services/marketing/marketing_event_names.dart';
import '../../services/marketing/marketing_funnel_events.dart';
import '../../services/auth/auth_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/top_toast.dart';
import 'paywall_router.dart';

/// In-app pricing screen: custom RadioPod paywall UI via RevenueCat.
class RevenueCatPaywallView extends StatefulWidget {
  final VoidCallback? onDismiss;
  final VoidCallback? onPurchaseComplete;
  final String? paywallTrigger;

  const RevenueCatPaywallView({
    super.key,
    this.onDismiss,
    this.onPurchaseComplete,
    this.paywallTrigger,
  });

  @override
  State<RevenueCatPaywallView> createState() => _RevenueCatPaywallViewState();
}

class _RevenueCatPaywallViewState extends State<RevenueCatPaywallView> {
  Offering? _offering;
  bool _isLoading = true;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    if (widget.paywallTrigger != null) {
      MarketingFunnelEvents.trackViewPaywall(trigger: widget.paywallTrigger!);
    }
    final cached = PaywallPreloadService.instance.cachedOffering;
    if (cached != null) {
      _offering = cached;
      _isLoading = false;
      _refreshOfferingInBackground();
    } else {
      _loadOffering();
    }
  }

  Future<void> _refreshOfferingInBackground() async {
    try {
      final offering = await RevenueCatService.getOfferingWithPaywall(
        forceRefresh: true,
        useCache: false,
      );
      if (mounted && offering != null) {
        setState(() => _offering = offering);
      }
    } catch (_) {}
  }

  Future<void> _loadOffering() async {
    try {
      final offering = await RevenueCatService.getOfferingWithPaywall();
      if (!mounted) return;
      setState(() {
        _offering = offering;
        _isLoading = false;
        _loadError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = '$e';
      });
    }
  }

  Future<void> _persistPurchase(
    CustomerInfo customerInfo,
    StoreTransaction storeTransaction,
  ) async {
    debugPrint('✅ Purchase completed!');
    debugPrint(
        '   Active entitlements: ${customerInfo.entitlements.active.keys.toList()}');
    debugPrint('   Transaction ID: ${storeTransaction.transactionIdentifier}');

    try {
      await RevenueCatService.saveSubscriptionAfterPurchase(
        customerInfo,
        storeTransaction,
      );

      final userId = AuthService.instance.currentUserId;
      if (userId != null) {
        final userProvider = Provider.of<UserProvider>(context, listen: false);
        await userProvider.refreshUser(syncProStatus: true);
        debugPrint('✅ Pro status synced for user: $userId');
      } else {
        debugPrint('⚠️ No user ID to refresh pro status');
      }

      if (mounted) {
        showTopToastSuccess(
            context, (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).paywallPurchaseSuccess,
            useOverlay: true);
        widget.onPurchaseComplete?.call();
        if (widget.onPurchaseComplete == null &&
            Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
      }
    } catch (e, stackTrace) {
      debugPrint('❌ Error handling purchase completion: $e');
      debugPrint('Stack trace: $stackTrace');

      if (mounted) {
        showTopToastError(
            context,
            (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).paywallPurchaseSaveError('$e'));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Theme(
        data: AppTheme.darkTheme,
        child: Scaffold(
          backgroundColor: AppTheme.paywallShell,
          body: Center(
            child: CircularProgressIndicator(
              color: AppTheme.accentBlue,
            ),
          ),
        ),
      );
    }

    if (_loadError != null ||
        _offering == null ||
        _offering!.availablePackages.isEmpty) {
      return PaywallUnavailableView(
        onLeave: () {
          if (widget.onDismiss != null) {
            widget.onDismiss!();
          } else if (Navigator.of(context).canPop()) {
            Navigator.of(context).pop();
          }
        },
        onRetry: () {
          setState(() {
            _isLoading = true;
            _loadError = null;
          });
          _loadOffering();
        },
      );
    }

    return PaywallRouter(
      offering: _offering!,
      onDismiss: widget.onDismiss,
      onProUnlocked: widget.onPurchaseComplete,
      onPurchaseCompleted: _persistPurchase,
    );
  }
}

/// The paywall when there is nothing to sell: no store account, no offering,
/// or a failed load. Every user of a build without a store account sees this
/// screen, so it is laid out as a deliberate state rather than an error page:
/// one filled control (the way out), one outlined recovery, a quiet close, and
/// the two legal documents together on one muted line at the bottom.
///
/// Tap targets stay at 48dp or more on every control at every width.
class PaywallUnavailableView extends StatelessWidget {
  const PaywallUnavailableView({
    super.key,
    required this.onLeave,
    required this.onRetry,
  });

  final VoidCallback onLeave;
  final VoidCallback onRetry;

  static const double _minTarget = 48;

  @override
  Widget build(BuildContext context) {
    final l10n =
        AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'));
    final title = l10n.paywallEmptyTitle;
    final body = l10n.paywallEmptyBody;

    return Theme(
      data: AppTheme.darkTheme,
      child: Scaffold(
        backgroundColor: AppTheme.paywallShell,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 4),
            child: Column(
              children: [
                Expanded(
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Icon(Icons.workspace_premium_rounded,
                            size: 40,
                            color: Colors.white.withValues(alpha: 0.28)),
                        const SizedBox(height: 18),
                        Text(
                          title,
                          // LTR copy: keep its punctuation at its own end of
                          // the line under an RTL locale (V2 audit D5).
                          textDirection: textDirectionFor(title),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppTheme.textPrimaryDark,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            height: 1.3,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          body,
                          textDirection: textDirectionFor(body),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppTheme.textSecondaryDark,
                            fontSize: 13,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 26),
                        // The way out is the only filled control on the
                        // screen: a paywall that cannot load must never be a
                        // dead end.
                        FilledButton(
                          key: const Key('paywall_continue'),
                          onPressed: onLeave,
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(_minTarget),
                            shape: const StadiumBorder(),
                          ),
                          child: Text(l10n.paywallContinueToApp),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton(
                          key: const Key('paywall_retry'),
                          onPressed: onRetry,
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(_minTarget),
                            shape: const StadiumBorder(),
                            foregroundColor: Colors.white,
                            side: BorderSide(
                                color: Colors.white.withValues(alpha: 0.28)),
                          ),
                          child: Text(l10n.paywallRetry),
                        ),
                        const SizedBox(height: 2),
                        TextButton(
                          key: const Key('paywall_close'),
                          onPressed: onLeave,
                          style: TextButton.styleFrom(
                            minimumSize: const Size.fromHeight(_minTarget),
                            foregroundColor:
                                Colors.white.withValues(alpha: 0.45),
                          ),
                          child: Text(l10n.paywallClose),
                        ),
                      ],
                    ),
                  ),
                ),
                // The two legal documents live together on one muted line.
                // A Row, not a Wrap: they must never be split across two
                // lines, whatever the width.
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _LegalLink(
                      key: const Key('paywall_terms'),
                      label: l10n.paywallTerms,
                      onTap: () => LegalUrlLauncher.openTerms(context),
                    ),
                    Text('·',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.28),
                          fontSize: 12,
                        )),
                    _LegalLink(
                      key: const Key('paywall_privacy'),
                      label: l10n.paywallPrivacy,
                      onTap: () => LegalUrlLauncher.openPrivacy(context),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A legal link: text-quiet, but a 48dp tap target like everything else here.
///
/// A plain InkWell rather than a TextButton: the button's label box stretched
/// to the row's leftover width, which pushed the pair past 320 and split them.
class _LegalLink extends StatelessWidget {
  const _LegalLink({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        height: PaywallUnavailableView._minTarget,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Text(
          label,
          textDirection: textDirectionFor(label),
          style: TextStyle(
            color: AppTheme.textSecondaryDark,
            fontSize: 12,
            height: 1.2,
          ),
        ),
      ),
    );
  }
}

/// Presents the custom paywall as a full-screen route (RevenueCat purchases only; no Paywall UI SDK).
/// Returns `true` when the user completed a purchase.
Future<bool> presentRevenueCatPaywall(BuildContext context) async {
  await PaywallPreloadService.instance.preload();

  var purchased = false;
  await Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (ctx) => RevenueCatPaywallView(
        paywallTrigger: PaywallTrigger.generationWaiting,
        onDismiss: () {
          if (Navigator.of(ctx).canPop()) Navigator.of(ctx).pop();
        },
        onPurchaseComplete: () {
          purchased = true;
          if (Navigator.of(ctx).canPop()) Navigator.of(ctx).pop();
        },
      ),
    ),
  );
  return purchased;
}
