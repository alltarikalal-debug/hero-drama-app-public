import 'dart:async';
import '../l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/image_ads.dart';
import 'bubble_keepout.dart';
import 'custom_image_widget.dart';

/// IMAGE ad covering about 3/4 of the screen with the content behind it still
/// visible. The close button appears after [ImageAd.skipSeconds] (0 = at once).
class ImageAdOverlay extends StatefulWidget {
  const ImageAdOverlay({super.key, required this.ad, this.onClosed});
  final ImageAd ad;

  /// Called instead of popping a route when the ad is dismissed.
  final VoidCallback? onClosed;

  static Future<void> show(BuildContext context, ImageAd ad) {
    // An overlay entry, not a dialog route: a route's barrier swallows every
    // touch. The scrim here absorbs touches itself (see _ImageAdHost); the ad
    // closes on its own after a bounded time.
    final overlay = Overlay.of(context, rootOverlay: true);
    final done = Completer<void>();
    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _ImageAdHost(
        ad: ad,
        onClose: () {
          entry.remove();
          if (!done.isCompleted) done.complete();
        },
      ),
    );
    overlay.insert(entry);
    return done.future;
  }

  @override
  State<ImageAdOverlay> createState() => _ImageAdOverlayState();
}

/// Non-modal host: a dim scrim that ignores touches, and the panel itself.
class _ImageAdHost extends StatefulWidget {
  const _ImageAdHost({required this.ad, required this.onClose});
  final ImageAd ad;
  final VoidCallback onClose;

  @override
  State<_ImageAdHost> createState() => _ImageAdHostState();
}

class _ImageAdHostState extends State<_ImageAdHost> {
  @override
  void initState() {
    super.initState();
    BubbleKeepOut.adShowing.value = true;
  }

  @override
  void dispose() {
    BubbleKeepOut.adShowing.value = false;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    return Stack(
      children: [
        // The scrim absorbs every touch: nothing reaches the app under an ad
        // (no stray Play again / Claim taps, no accidental browser launch).
        // The ad always closes on its own, so this can never trap.
        Positioned.fill(
          child: GestureDetector(
            key: const Key('image_ad_scrim'),
            behavior: HitTestBehavior.opaque,
            onTap: () {},
            child: const ColoredBox(color: Color(0x59000000)),
          ),
        ),
        // An exact rectangle, so no full-screen widget exists that could
        // catch a touch outside the panel (tab bar, header, search stay live).
        Positioned(
          left: (size.width - size.width * 0.86) / 2,
          top: (size.height - size.height * 0.72) / 2,
          width: size.width * 0.86,
          height: size.height * 0.72,
          child: ImageAdOverlay(ad: widget.ad, onClosed: widget.onClose),
        ),
      ],
    );
  }
}

class _ImageAdOverlayState extends State<ImageAdOverlay> {
  late int _left = widget.ad.skipSeconds;
  Timer? _t;
  Timer? _auto;

  /// An ad can never hold the screen: it closes itself this long after the
  /// close button becomes available.
  static const int _autoCloseAfter = 8;

  @override
  void initState() {
    super.initState();
    _auto = Timer(Duration(seconds: (widget.ad.skipSeconds > 20 ? 20 : widget.ad.skipSeconds) + _autoCloseAfter), () {
      if (!mounted) return;
      widget.onClosed != null ? widget.onClosed!() : Navigator.of(context).pop();
    });
    if (_left > 0) {
      _t = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) return;
        setState(() => _left = _left > 0 ? _left - 1 : 0);
        if (_left == 0) t.cancel();
      });
    }
  }

  @override
  void dispose() {
    _t?.cancel();
    _auto?.cancel();
    super.dispose();
  }

  Future<void> _open() async {
    final u = Uri.tryParse(widget.ad.linkUrl);
    if (u == null || (u.scheme != 'http' && u.scheme != 'https')) return;
    try {
      await launchUrl(u, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final w = size.width * 0.86, h = size.height * 0.72;
    final canClose = _left == 0;
    return PopScope(
      canPop: canClose,
      // Material wraps only the panel: a full-screen Material absorbs every
      // touch over its whole area, which made the nav bar unreachable.
      child: Material(
        type: MaterialType.transparency,
        child: Center(
          child: SizedBox(
            width: w,
            height: h,
            child: Stack(children: [
              Positioned.fill(
                child: GestureDetector(
                  key: const Key('image_ad_body'),
                  onTapUp: (d) {
                    // The close target owns a 56dp square in the top-right
                    // corner; a tap there must never open the ad's link.
                    final close = Rect.fromLTWH(w - 124, 0, 124, 60);
                    if (close.contains(d.localPosition)) return;
                    _open();
                  },
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: ColoredBox(
                      // Letterbox behind a contained creative, so the fit is
                      // deliberate instead of a cropped title.
                      color: const Color(0xFF120B10),
                      child: CustomImageWidget(
                        imageUrl: widget.ad.imageUrl,
                        width: w,
                        height: h,
                        // contain, not cover: the creative's title was clipped
                        // at both panel edges and its H badge was cut by the
                        // corner radius when it was cropped to the panel.
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 4,
                right: 4,
                child: canClose
                    // 52dp touch target, above the body in the Stack, so a
                    // thumb that lands near the X closes the ad instead of
                    // opening its link and leaving the app.
                    ? TextButton.icon(
                        key: const Key('image_ad_close'),
                        style: TextButton.styleFrom(
                            backgroundColor: Colors.black87,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(112, 48),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(24))),
                        onPressed: () => widget.onClosed != null
                            ? widget.onClosed!()
                            : Navigator.of(context).pop(),
                        icon: const Icon(Icons.close_rounded, size: 20),
                        // A word, not just an icon: nobody has to recognise it.
                        label: Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).paywallClose,
                            style: TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w700)),
                      )
                    : Container(
                        key: const Key('image_ad_countdown'),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(16)),
                        child: Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).imageAdSkipIn(_left),
                            style: const TextStyle(
                                color: Colors.white, fontSize: 13)),
                      ),
              ),
              Positioned(
                // Panel radius is 18: the label sits radius + 4 inside it
                // instead of in the corner's curve zone.
                left: 22,
                bottom: 22,
                child: Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).promoAdLabel,
                    style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.8),
                        fontSize: 11)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
