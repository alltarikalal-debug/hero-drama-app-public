import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sizer/sizer.dart';

import '../../core/app_export.dart';
import '../../l10n/app_localizations.dart';

import 'package:drama_now/models/user/order_history_item.dart';
import 'package:drama_now/services/api/api_client.dart';
import 'package:drama_now/services/auth/auth_service.dart';
import '../../widgets/top_toast.dart';
import '../../theme/typography.dart';
import '../../widgets/app_bar_title.dart';

/// Screen displaying list of purchase/subscription history
class PurchaseHistoryScreen extends StatefulWidget {
  const PurchaseHistoryScreen({super.key});

  @override
  State<PurchaseHistoryScreen> createState() => _PurchaseHistoryScreenState();
}

class _PurchaseHistoryScreenState extends State<PurchaseHistoryScreen> {
  List<OrderHistoryItem> _items = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadPurchaseHistory();
  }

  Future<void> _loadPurchaseHistory() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      // initState calls this, and AppLocalizations.of(context) is an inherited
      // lookup that throws there in debug. Yield once so the lookups below run
      // after the first frame's dependencies exist.
      await Future<void>.delayed(Duration.zero);
      if (!mounted) return;
      final userId = AuthService.instance.currentUserId;
      if (userId == null) {
        setState(() {
          _error = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).userNotAuthenticated;
          _isLoading = false;
        });
        return;
      }

      final data = await ApiClient.instance.get('/user/orders');
      final orders = (data['orders'] as List?) ?? const [];
      // SIM-B F2/F3: parsing lives in parseOrderHistoryItem — it uses the
      // API's periodEnd verbatim (no fabricated createdAt+30d), and keeps
      // kind/productId/amountCents/currency for display.
      final items = orders
          .whereType<Map>()
          .map((raw) => parseOrderHistoryItem(
                Map<String, dynamic>.from(raw),
                userId: userId,
              ))
          .toList();

      setState(() {
        _items = items;
        _isLoading = false;
      });
    } catch (e) {
      // A raw exception is never something a viewer should read. Whatever the
      // cause - no Firebase app, no network, a bad response - the screen says
      // it in words and offers the retry it already had. The exception is
      // dropped rather than printed: "[core/no-app] No Firebase App
      // '[DEFAULT]' has been created" was reaching the screen.
      debugPrint('purchase history load failed: $e');
      setState(() {
        _error = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).purchaseHistoryUnavailable;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    final bgColor = isDark ? AppTheme.backgroundDark : AppTheme.backgroundLight;
    final textColor =
        isDark ? AppTheme.textPrimaryDark : AppTheme.textPrimaryLight;
    final secondaryTextColor =
        isDark ? AppTheme.textSecondaryDark : AppTheme.textSecondaryLight;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
            toolbarHeight: appBarTitleHeight(context),
        backgroundColor: bgColor,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: textColor),
          onPressed: () => Navigator.pop(context),
        ),
        title: appBarTitle(context, Text(
          l10n.purchaseHistoryTitle,
          style: AppType.body(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: textColor,
          ),
        )),
        centerTitle: true,
      ),
      body: _isLoading
          ? Center(
              child: CircularProgressIndicator(),
            )
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.error_outline,
                        size: 48,
                        color: AppTheme.error,
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        _error!,
                        style: AppType.body(
                          fontSize: 16,
                          color: textColor,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      SizedBox(height: 2.h),
                      ElevatedButton(
                        onPressed: _loadPurchaseHistory,
                        child: Text(l10n.retry),
                      ),
                    ],
                  ),
                )
              : _items.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.receipt_long_outlined,
                            size: 64,
                            color: secondaryTextColor,
                          ),
                          SizedBox(height: 2.h),
                          Text(
                            l10n.purchaseHistoryEmptyTitle,
                            style: AppType.body(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: textColor,
                            ),
                          ),
                          SizedBox(height: 1.h),
                          Text(
                            l10n.purchaseHistoryEmptyBody,
                            style: AppType.body(
                              fontSize: 14,
                              color: secondaryTextColor,
                            ),
                          ),
                        ],
                      ),
                    )
                  : RefreshIndicator(
                      color: AppTheme.accentBlue,
                      onRefresh: _loadPurchaseHistory,
                      child: ListView.builder(
                        padding: EdgeInsets.only(
                          top: 1.h,
                          // Clear the gesture nav bar in Android 15 edge-to-edge
                          bottom: 1.h + MediaQuery.of(context).padding.bottom,
                        ),
                        itemCount: _items.length,
                        itemBuilder: (context, index) =>
                            PurchaseHistoryCard(item: _items[index]),
                      ),
                    ),
    );
  }
}

/// One purchase-history row. Stateless and driven entirely by
/// [OrderHistoryItem]'s display mapping, so it is widget-testable without
/// the API layer (SIM-B F2/F3).
class PurchaseHistoryCard extends StatelessWidget {
  const PurchaseHistoryCard({super.key, required this.item});

  final OrderHistoryItem item;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = isDark ? AppTheme.surfaceDark : AppTheme.surfaceLight;
    final textColor =
        isDark ? AppTheme.textPrimaryDark : AppTheme.textPrimaryLight;
    final secondaryTextColor =
        isDark ? AppTheme.textSecondaryDark : AppTheme.textSecondaryLight;
    final dividerColor = isDark ? AppTheme.dividerDark : AppTheme.dividerLight;

    final subscription = item.subscription;
    final state = item.badgeState();
    final isActive = state == OrderBadgeState.active;
    final isCoins = state == OrderBadgeState.coins;
    final isCancelledRunning = state == OrderBadgeState.cancelledActiveUntil;
    final badgeColor = isActive
        ? AppTheme.success
        : isCoins
            ? AppTheme.accentBlue
            : isCancelledRunning
                ? Colors.orange
                : Colors.grey;
    final badgeIcon = isActive
        ? Icons.check_circle
        : isCoins
            ? Icons.monetization_on_outlined
            : isCancelledRunning
                ? Icons.schedule
                : Icons.cancel;
    // Coin orders have no period; the period-type badge is VIP-only.
    final expirationText = item.expiryText();

    return Container(
      margin: EdgeInsets.symmetric(horizontal: 4.w, vertical: 0.5.h),
      padding: EdgeInsets.all(4.w),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: dividerColor.withOpacity(0.3),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // First row: Badges and expiration
          Row(
            children: [
              // Status badge — coin orders get a neutral "Coins" state,
              // never Active/Expired (SIM-B F3).
              Container(
                padding: EdgeInsets.symmetric(horizontal: 2.5.w, vertical: 1.h),
                decoration: BoxDecoration(
                  color: badgeColor.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      badgeIcon,
                      size: 3.5.w,
                      color: badgeColor,
                    ),
                    SizedBox(width: 1.w),
                    Text(
                      item.badgeLabel(),
                      style: AppType.body(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: badgeColor,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: 2.w),
              // Period type badge - clean color
              if (!item.isCoinOrder && subscription.periodType != null)
                Container(
                  padding:
                      EdgeInsets.symmetric(horizontal: 2.5.w, vertical: 1.h),
                  decoration: BoxDecoration(
                    color: AppTheme.accentBlue
                        .withValues(alpha: isDark ? 0.2 : 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    subscription.periodType!.toUpperCase(),
                    style: AppType.body(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: isDark
                          ? AppTheme.accentBlueLight
                          : AppTheme.accentBlueDark,
                    ),
                  ),
                ),
              Spacer(),
              // Expiration info - simple text near badges. Only rendered
              // when the API supplied a real periodEnd (SIM-B F2).
              if (expirationText != null)
                Text(
                  expirationText,
                  style: AppType.body(
                    fontSize: 10,
                    color: secondaryTextColor,
                  ),
                ),
            ],
          ),
          // Second row: product label + price (SIM-B F3)
          SizedBox(height: 1.5.h),
          Row(
            children: [
              Expanded(
                child: Text(
                  item.productLabel,
                  style: AppType.body(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: textColor,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (item.priceLabel != null)
                Text(
                  item.priceLabel!,
                  style: AppType.body(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: textColor,
                  ),
                ),
            ],
          ),
          // Third row: Transaction ID (copyable)
          SizedBox(height: 1.5.h),
          Row(
            children: [
              Icon(
                Icons.receipt_outlined,
                size: 3.5.w,
                color: secondaryTextColor,
              ),
              SizedBox(width: 1.5.w),
              Expanded(
                child: Text(
                  subscription.transactionId,
                  style: AppType.body(
                    fontSize: 11,
                    color: secondaryTextColor,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              SizedBox(width: 1.w),
              InkWell(
                onTap: () {
                  Clipboard.setData(
                      ClipboardData(text: subscription.transactionId));
                  showAppToastInfo(context, (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).purchaseHistoryTxnCopied,
                      duration: const Duration(seconds: 2));
                },
                borderRadius: BorderRadius.circular(4),
                child: Padding(
                  padding: EdgeInsets.all(1.w),
                  child: Icon(
                    Icons.copy_outlined,
                    size: 4.w,
                    color: secondaryTextColor,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
