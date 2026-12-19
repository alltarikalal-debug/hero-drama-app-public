import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sizer/sizer.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/app_export.dart';
import '../../../l10n/app_localizations.dart';
import '../../../services/app_config_service.dart';
import '../../../models/drama/sponsor_model.dart';
import '../../../providers/drama/drama_providers.dart';
import '../../../theme/typography.dart';

/// Horizontal strip of sponsor logos managed from the dashboard.
/// [seriesId] null = home placement. Renders nothing when there are none.
/// Tapping a logo opens the sponsor's link in the external browser.
class SponsorStrip extends ConsumerWidget {
  const SponsorStrip({super.key, this.seriesId, this.playerSeriesId});

  final String? seriesId;

  /// Set on the video player: compact, translucent strip that sits under the
  /// scrubber and never blocks the video.
  final String? playerSeriesId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!AppConfigService.instance.sponsorsEnabled) {
      return const SizedBox.shrink();
    }
    final async = ref.watch(sponsorsProvider(
        playerSeriesId != null ? 'p:$playerSeriesId' : (seriesId ?? '')));
    // A sponsor renders only when it arrived with a real logo. The tile's
    // fallback paints the brand name alone, which is the shape of an invented
    // placement, so a logo-less entry is dropped here rather than drawn as a
    // wordmark box. Filtering before the empty check keeps the "nothing to
    // show" contract for the whole strip, header included.
    final items = (async.asData?.value ?? const <SponsorModel>[])
        .where((s) => (s.logoUrl ?? '').trim().isNotEmpty)
        .toList(growable: false);
    if (items.isEmpty) return const SizedBox.shrink();
    if (playerSeriesId != null) {
      return SizedBox(
        height: 4.2.h,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: 4.w),
          itemCount: items.length,
          separatorBuilder: (_, __) => SizedBox(width: 2.w),
          itemBuilder: (_, i) => _SponsorLogo(sponsor: items[i], compact: true),
        ),
      );
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: EdgeInsets.only(top: 1.5.h, bottom: 0.5.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 4.w),
            child: Text(
                (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')))
                    .sponsorSponsoredBy,
                style: AppType.eyebrow(
                  fontSize: 8.5,
                  letterSpacing: 1.6,
                  color: isDark ? AppTheme.dimText : AppTheme.textSecondaryLight,
                  fontWeight: FontWeight.w600,
                )),
          ),
          SizedBox(height: 0.8.h),
          SizedBox(
            height: 7.h,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: 4.w),
              itemCount: items.length,
              separatorBuilder: (_, __) => SizedBox(width: 3.w),
              itemBuilder: (_, i) => _SponsorLogo(sponsor: items[i]),
            ),
          ),
        ],
      ),
    );
  }
}

Future<bool> openSponsorLink(SponsorModel s) async {
  final uri = s.launchUri;
  if (uri == null) return false;
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}

class _SponsorLogo extends StatelessWidget {
  const _SponsorLogo({required this.sponsor, this.compact = false});
  final SponsorModel sponsor;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final logo = sponsor.logoUrl;
    final fallback = Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 3.w),
        child: Text(sponsor.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                fontSize: 10.sp,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white : Colors.black87)),
      ),
    );
    return GestureDetector(
      key: ValueKey('sponsor-${sponsor.id}'),
      behavior: HitTestBehavior.opaque,
      onTap: () => openSponsorLink(sponsor),
      child: Container(
        width: compact ? 16.w : 24.w,
        decoration: BoxDecoration(
          color: compact
              ? Colors.white.withValues(alpha: 0.85)
              : (isDark ? Colors.white.withValues(alpha: 0.08) : Colors.white),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
              color: (isDark ? Colors.white : Colors.black)
                  .withValues(alpha: 0.08)),
        ),
        padding: EdgeInsets.all(compact ? 3 : 6),
        child: (logo == null || logo.isEmpty)
            ? fallback
            : sponsorLogoImage(logo,
                fit: BoxFit.contain, errorBuilder: (_, __, ___) => fallback),
      ),
    );
  }
}
