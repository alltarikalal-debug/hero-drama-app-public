import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../services/admob_service.dart';
import '../services/consent/ad_consent.dart';

/// Anchored banner ad that renders only after the ad loads successfully.
class AdBannerWidget extends StatefulWidget {
  const AdBannerWidget({super.key});

  /// The height the banner's box always takes, so the layout below it never
  /// moves when the ad arrives late.
  static const double kBannerHeight = 50;

  /// Tests only: the host has no Android or iOS platform, so the reservation
  /// rule is forced from the test instead of inferred from the platform.
  @visibleForTesting
  static bool? reserveForTest;

  @override
  State<AdBannerWidget> createState() => _AdBannerWidgetState();
}

class _AdBannerWidgetState extends State<AdBannerWidget> {
  BannerAd? _bannerAd;
  bool _isLoaded = false;

  @override
  void initState() {
    super.initState();
    _loadBanner();
  }

  Future<void> _loadBanner() async {
    if (kIsWeb || !(Platform.isAndroid || Platform.isIOS)) return;
    if (!AdmobService.instance.isAdsEnabled) return;

    await AdmobService.instance.initialize();

    final banner = BannerAd(
      adUnitId: AdmobService.instance.bannerAdUnitId,
      size: AdSize.banner,
      request: await AdConsent.request(),
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          if (!mounted) {
            ad.dispose();
            return;
          }
          setState(() => _isLoaded = true);
        },
        onAdFailedToLoad: (ad, error) {
          debugPrint(
            '[AdMob] Banner failed to load: ${error.message} (code: ${error.code})',
          );
          ad.dispose();
          if (mounted) {
            setState(() {
              _bannerAd = null;
              _isLoaded = false;
            });
          }
        },
      ),
    );

    _bannerAd = banner;
    await banner.load();
  }

  @override
  void dispose() {
    _bannerAd?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The box is reserved whether or not an ad arrives. The load is async, so
    // a banner that landed after the first frame used to grow the column at
    // that moment and push the content down under the viewer's thumb. A
    // no-fill is now nothing inside a reserved box, not a box that appears.
    if (!_reservesSpace) return const SizedBox.shrink();
    return SafeArea(
      top: false,
      child: SizedBox(
        height: AdBannerWidget.kBannerHeight,
        width: double.infinity,
        child: !_isLoaded || _bannerAd == null
            ? const SizedBox.shrink()
            : Center(
                child: SizedBox(
                  width: _bannerAd!.size.width.toDouble(),
                  height: _bannerAd!.size.height.toDouble(),
                  child: AdWidget(ad: _bannerAd!),
                ),
              ),
      ),
    );
  }

  /// True only where a banner can actually load, so the reserved box never
  /// appears on a platform or in a build where no ad will ever fill it.
  bool get _reservesSpace =>
      AdBannerWidget.reserveForTest ??
      (!kIsWeb &&
          (Platform.isAndroid || Platform.isIOS) &&
          AdmobService.instance.isAdsEnabled);
}
