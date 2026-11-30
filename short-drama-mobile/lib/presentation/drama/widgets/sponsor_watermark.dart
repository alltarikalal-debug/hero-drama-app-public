import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sizer/sizer.dart';

import '../../../models/drama/sponsor_model.dart';
import '../../../providers/drama/drama_providers.dart';
import '../../../services/app_config_service.dart';

/// How long a watermark stays on the video (fixed by design: 3 seconds).
const Duration kWatermarkDuration = Duration(seconds: 3);

Alignment watermarkAlignment(String position) {
  switch (position) {
    case 'top-left':
      return Alignment.topLeft;
    case 'top-right':
      return Alignment.topRight;
    case 'bottom-left':
      return Alignment.bottomLeft;
    case 'center':
      return Alignment.center;
    default:
      return Alignment.bottomRight;
  }
}

/// Sponsor mark drawn over the video for exactly 3 seconds, once per
/// episode, when playback reaches the dashboard-set second. Never takes
/// touches. Renders nothing when there is no watermark for the episode.
class SponsorWatermark extends ConsumerStatefulWidget {
  const SponsorWatermark({
    super.key,
    required this.providerKey,
    required this.listenable,
    required this.positionOf,
  });

  final String providerKey;
  final Listenable listenable;
  final Duration Function() positionOf;

  @override
  ConsumerState<SponsorWatermark> createState() => _SponsorWatermarkState();
}

class _SponsorWatermarkState extends ConsumerState<SponsorWatermark> {
  final Set<String> _done = {};
  SponsorModel? _visible;
  Timer? _hide;

  @override
  void initState() {
    super.initState();
    widget.listenable.addListener(_check);
  }

  void _check() {
    if (!mounted || _visible != null) return;
    if (!AppConfigService.instance.sponsorsEnabled) return;
    final list = ref.read(sponsorsProvider(widget.providerKey)).asData?.value;
    if (list == null || list.isEmpty) return;
    final pos = widget.positionOf().inMilliseconds / 1000.0;
    for (final s in list) {
      if (_done.contains(s.id)) continue;
      // Trigger when playback reaches the set second (not if the user
      // already skipped far past it).
      if (pos >= s.atSeconds && pos < s.atSeconds + 6) {
        _done.add(s.id);
        setState(() => _visible = s);
        _hide?.cancel();
        _hide = Timer(kWatermarkDuration, () {
          if (mounted) setState(() => _visible = null);
        });
        break;
      }
    }
  }

  @override
  void dispose() {
    widget.listenable.removeListener(_check);
    _hide?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(sponsorsProvider(widget.providerKey)); // keep loaded
    final s = _visible;
    if (s == null) return const SizedBox.shrink();
    final logo = s.logoUrl;
    return IgnorePointer(
      child: SafeArea(
        child: Align(
          alignment: watermarkAlignment(s.position),
          child: Padding(
            padding: EdgeInsets.fromLTRB(5.w, 9.h, 5.w, 22.h),
            child: Container(
              key: ValueKey('watermark-${s.id}'),
              constraints: BoxConstraints(maxWidth: 30.w, maxHeight: 9.h),
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(10),
              ),
              child: (logo == null || logo.isEmpty)
                  ? Text(s.name,
                      style: TextStyle(
                          fontSize: 10.sp,
                          fontWeight: FontWeight.w800,
                          color: Colors.black87))
                  : sponsorLogoImage(logo,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => Text(s.name,
                          style: const TextStyle(color: Colors.black87))),
            ),
          ),
        ),
      ),
    );
  }
}
