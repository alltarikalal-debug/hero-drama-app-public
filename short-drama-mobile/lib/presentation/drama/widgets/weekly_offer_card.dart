import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sizer/sizer.dart';

import '../../../l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../services/accessory_service.dart';
import '../../../services/character/character_service.dart';
import '../../../services/app_config_service.dart';
import '../../../services/coins/weekly_offer.dart';
import '../../../services/coins/weekly_offer_service.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/typography.dart';

/// Item 9: this week's coin offer.
///
/// One featured series, its next three locked episodes, [WeeklyOffer
/// .discountPercent] off the normal coin price, for a week. The price shown is
/// read from the same function the unlock route charges with
/// ([WeeklyOffer.chargeFor]), so the card cannot advertise one number and take
/// another. There is no money here and no server call: it is coins the viewer
/// already earned, against the bundled catalogue.
class WeeklyOfferCard extends ConsumerStatefulWidget {
  const WeeklyOfferCard({super.key, this.balance, this.itemsForTest});

  /// Tests only: the items the offer features, instead of reading the bundled
  /// accessory catalogue from the asset bundle.
  @visibleForTesting
  final List<WeeklyOfferItem>? itemsForTest;

  /// Coin balance, when the caller already has it. Null means "not known yet",
  /// which disables the buy button rather than guessing.
  final int? balance;

  @override
  ConsumerState<WeeklyOfferCard> createState() => _WeeklyOfferCardState();
}

class _WeeklyOfferCardState extends ConsumerState<WeeklyOfferCard> {
  /// The screen's own language, from the tree rather than the process-wide
  /// ZT.code: a widget and the test that mounts it then agree on it.
  AppLocalizations get _l10n =>
      AppLocalizations.of(context) ??
      lookupAppLocalizations(const Locale('en'));

  bool _buying = false;
  bool _bought = false;
  Future<WeeklyOfferState>? _offer;

  @override
  void initState() {
    super.initState();
    _offer = _resolve();
  }

  /// The items the offer can feature: the bundled accessory catalogue, the one
  /// coin sink that exists in the shipped offline build.
  Future<WeeklyOfferState> _resolve() async {
    // The dashboard owns the discount percent. Set it before the offer is
    // resolved so the price on the card and the price the charge path takes
    // are computed from the same number.
    WeeklyOffer.setDiscountPercent(
        AppConfigService.instance.weeklyOfferDiscountPercent);
    final injected = widget.itemsForTest;
    if (injected != null) {
      return WeeklyOfferService.instance.ensure(injected);
    }
    final items = <WeeklyOfferItem>[];
    try {
      final raw = await rootBundle.loadString('assets/config/accessories.json');
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      for (final e in (decoded['catalog'] as List)) {
        // An item withheld from sale is not offered either: the card would
        // otherwise name a price the purchase path refuses.
        if (AccessoryService.withheldFromSale.contains(e['id'])) continue;
        items.add(WeeklyOfferItem(
          id: e['id'] as String,
          label: e['name'] as String,
          normalPrice: (e['coins'] as num).toInt(),
        ));
      }
    } catch (_) {}
    return WeeklyOfferService.instance.ensure(items);
  }

  Future<void> _buy(WeeklyOfferState offer) async {
    if (_buying || _bought) return;
    setState(() => _buying = true);
    var ok = false;
    try {
      final acc = context.read<AccessoryService>();
      final ch = context.read<CharacterService>().current;
      final item = acc.catalog.firstWhere((i) => i.id == offer.itemId);
      if (ch != null) {
        // The accessory service passes the price to the purchase route, so the
        // number the viewer just read is the number that is taken.
        ok = await acc.buyAndEquip(ch.id, item, price: offer.offerPrice);
      }
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    setState(() {
      _buying = false;
      _bought = ok;
    });
    final coins = offer.offerPrice;
    _toast(ok
        ? _l10n.weeklyOfferUnlockedForCoins(coins)
        : _l10n.weeklyOfferPurchaseFailed);
  }

  void _toast(String text) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(text), duration: const Duration(seconds: 3)));
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<WeeklyOfferState>(
      future: _offer,
      builder: (context, snap) {
        final offer = snap.data ?? WeeklyOfferService.instance.state;
        if (!offer.hasOffer) return const SizedBox.shrink();
        return _card(context, offer);
      },
    );
  }

  Widget _card(BuildContext context, WeeklyOfferState offer) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        isDark ? AppTheme.textPrimaryDark : AppTheme.textPrimaryLight;
    final balance = widget.balance;
    final affordable = balance != null && offer.affordable(balance);
    final days = offer.daysLeft(DateTime.now().millisecondsSinceEpoch);
    return Container(
      key: const Key('weekly_offer_card'),
      margin: EdgeInsets.symmetric(horizontal: 4.w, vertical: 1.h),
      padding: EdgeInsets.all(3.w),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        // Chic: a premium offer is a hairline panel with brass marks, not a
        // brown gradient block. Brass stays on the tag, the price and the one
        // action, so the card reads as an offer without shouting.
        color: Colors.transparent,
        border: Border.all(color: AppTheme.hairlineOn(context), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.local_offer, size: 16, color: AppTheme.brassOn(context)),
              SizedBox(width: 1.5.w),
              Expanded(
                child: Text(
                  _l10n.weeklyOfferTitle,
                  style: AppType.body(
                      color: AppTheme.brassOn(context),
                      fontSize: 11.sp,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.6),
                ),
              ),
              Text(
                _l10n.weeklyOfferDaysLeft(days),
                key: const Key('weekly_offer_countdown'),
                style: TextStyle(
                    color: textColor.withValues(alpha: 0.7), fontSize: 9.sp),
              ),
            ],
          ),
          SizedBox(height: 0.8.h),
          Text(
            offer.itemLabel ?? '',
            key: const Key('weekly_offer_title'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                color: textColor,
                fontSize: 13.sp,
                fontWeight: FontWeight.w700),
          ),
          SizedBox(height: 0.4.h),
          Text(
            _l10n.weeklyOfferDiscount(WeeklyOffer.discountPercent),
            style:
                TextStyle(color: textColor.withValues(alpha: 0.6), fontSize: 9.sp),
          ),
          SizedBox(height: 1.h),
          // The price cluster and the buy button cannot share one row once the
          // text is enlarged. At 200% on a 320 phone the cluster is ~120 px and
          // the button's short-balance label alone makes the button 210 px,
          // in a 273 px row: 103 px past the right edge, and the survey filed it
          // as a RenderFlex overflow on this screen. Stack the two instead of
          // clipping, and never shrink the label below the size the viewer asked
          // for. The shipped app pins textScaler to 1.0 (main.dart, register
          // item 117), so the row still reads side by side in the build today.
          Builder(builder: (context) {
            final enlarged = MediaQuery.textScalerOf(context).scale(10) > 10;
            final prices = Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${offer.normalPrice}',
                  key: const Key('weekly_offer_normal_price'),
                  style: TextStyle(
                    color: textColor.withValues(alpha: 0.45),
                    fontSize: 11.sp,
                    decoration: TextDecoration.lineThrough,
                  ),
                ),
                SizedBox(width: 2.w),
                Text(
                  '${offer.offerPrice}',
                  key: const Key('weekly_offer_price'),
                  style: TextStyle(
                      color: AppTheme.brassOn(context),
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w900),
                ),
                SizedBox(width: 1.w),
                Text(_l10n.weeklyOfferCoins,
                    style: TextStyle(
                        color: textColor.withValues(alpha: 0.7),
                        fontSize: 9.sp)),
              ],
            );
            final buy = FilledButton(
              key: const Key('weekly_offer_buy'),
              onPressed:
                  (!affordable || _buying || _bought) ? null : () => _buy(offer),
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.brass,
                foregroundColor: const Color(0xFF1C1408),
                disabledBackgroundColor: Colors.transparent,
                disabledForegroundColor: AppTheme.dimText,
                elevation: 0,
                side: BorderSide(color: AppTheme.hairlineOn(context)),
              ),
              child: Text(
                _bought
                    ? _l10n.weeklyOfferUnlocked
                    : affordable
                        ? _l10n.weeklyOfferUnlock
                        : _l10n.weeklyOfferNotEnoughCoins,
                style: AppType.body(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5),
              ),
            );
            if (!enlarged) {
              return Row(children: [prices, const Spacer(), buy]);
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                prices,
                SizedBox(height: 0.6.h),
                buy,
              ],
            );
          }),
          if (!affordable && balance != null && !_bought) ...[
            SizedBox(height: 0.6.h),
            Text(
              _l10n.weeklyOfferNeedMoreCoins(offer.offerPrice - balance),
              key: const Key('weekly_offer_short'),
              style: TextStyle(
                  color: textColor.withValues(alpha: 0.6), fontSize: 9.sp),
            ),
          ],
        ],
      ),
    );
  }
}
