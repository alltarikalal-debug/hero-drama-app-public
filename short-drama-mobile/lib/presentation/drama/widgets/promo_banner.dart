import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sizer/sizer.dart';
import '../../../theme/world_theme.dart';

import '../../../l10n/app_localizations.dart';
import '../../../models/drama/sponsor_model.dart';
import '../../../providers/drama/drama_providers.dart';
import '../../../services/app_config_service.dart';
import 'sponsor_strip.dart';

/// Small dismissible promo card (products / series) managed from the
/// dashboard. Appears every `promo.intervalSeconds` (default 10), stays a few
/// seconds, and can be closed or ignored. Never shown over the video player:
/// it lives under browse / detail screens only. Renders nothing when off or
/// when there are no promos.
///
/// One creative per session, the same rule the image ad uses: the first promo
/// that shows is the promo for the rest of the session, so a screen that sits
/// open does not turn into a carousel. Rotation read as an unfinished screen on
/// the detail page; a held creative still gets the message across and stays
/// still while it is being looked at.
class PromoBanner extends ConsumerStatefulWidget {
  const PromoBanner({super.key, this.seriesId, this.intervalOverride});

  final String? seriesId;

  /// Test hook.
  final Duration? intervalOverride;

  @override
  ConsumerState<PromoBanner> createState() => _PromoBannerState();
}

class _PromoBannerState extends ConsumerState<PromoBanner> {
  Timer? _tick;
  Timer? _hide;
  SponsorModel? _current;

  /// The creative this session is holding. Static on purpose: the banner is
  /// rebuilt per screen, the held creative is not.
  static String? _sessionCreativeId;

  Duration get _interval =>
      widget.intervalOverride ??
      Duration(seconds: AppConfigService.instance.promoIntervalSeconds);

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(_interval, (_) => _show());
  }

  void _show() {
    if (!mounted || !AppConfigService.instance.promoEnabled) return;
    final list = ref
            .read(sponsorsProvider('promo:${widget.seriesId ?? ''}'))
            .asData
            ?.value ??
        const <SponsorModel>[];
    if (list.isEmpty) return;
    // Hold the session's creative. If this screen's list does not carry it
    // (promos can be scoped per series), take this list's first and hold that
    // instead, so the screen still never rotates under the viewer.
    final held = _sessionCreativeId;
    final item = held == null
        ? list.first
        : list.firstWhere((e) => e.id == held, orElse: () => list.first);
    _sessionCreativeId = item.id;
    _hide?.cancel();
    setState(() => _current = item);
    final stay = _interval.inMilliseconds > 8000
        ? const Duration(seconds: 7)
        : Duration(milliseconds: (_interval.inMilliseconds * 0.7).round());
    _hide = Timer(stay, () {
      if (mounted) setState(() => _current = null);
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _hide?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Keep the list warm so the first tick has data.
    ref.watch(sponsorsProvider('promo:${widget.seriesId ?? ''}'));
    final p = _current;
    return AnimatedSize(
      duration: const Duration(milliseconds: 250),
      child: p == null
          ? const SizedBox(width: double.infinity)
          : SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(3.w, 0.6.h, 3.w, 0.8.h),
                child: Material(
                  color: WorldTheme.accent == null
                      ? const Color(0xFF2A0A0F)
                      : Color.lerp(WorldTheme.accent!, Colors.black, 0.85)!,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    key: ValueKey('promo-${p.id}'),
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => openSponsorLink(p),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Row(children: [
                        // Sponsor creatives are wide (2:1). A square box with
                        // BoxFit.cover sliced half of each logo off, so the
                        // box is 2:1 and the fit is contain: the whole logo,
                        // never cropped, on a light backing so dark marks read.
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            width: 28.w,
                            height: 14.w,
                            color: Colors.white.withValues(alpha: 0.92),
                            padding: const EdgeInsets.all(4),
                            child: (p.logoUrl ?? '').isEmpty
                                ? const Icon(Icons.campaign_rounded,
                                    color: Colors.black54)
                                : sponsorLogoImage(p.logoUrl!,
                                    fit: BoxFit.contain,
                                    errorBuilder: (_, __, ___) => const Icon(
                                        Icons.campaign_rounded,
                                        color: Colors.black54)),
                          ),
                        ),
                        SizedBox(width: 3.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(p.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 11.sp,
                                      fontWeight: FontWeight.w700)),
                              if ((p.body ?? '').isNotEmpty)
                                Text(p.body!,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        color: Colors.white70, fontSize: 9.sp)),
                              Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).promoAdLabel,
                                  style: TextStyle(
                                      color: Colors.white38, fontSize: 8.sp)),
                            ],
                          ),
                        ),
                        IconButton(
                          key: const ValueKey('promo-close'),
                          // An unconstrained IconButton inside this row was
                          // squeezed to about 16 dp. The glyph stays 20 dp; the
                          // target is 48.
                          constraints: const BoxConstraints(
                              minWidth: 48, minHeight: 48),
                          padding: EdgeInsets.zero,
                          tooltip: (AppLocalizations.of(context) ??
                                  lookupAppLocalizations(const Locale('en')))
                              .promoAdLabel,
                          icon: const Icon(Icons.close_rounded,
                              color: Colors.white70, size: 20),
                          onPressed: () {
                            _hide?.cancel();
                            setState(() => _current = null);
                          },
                        ),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}
