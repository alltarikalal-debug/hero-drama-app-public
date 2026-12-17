import 'dart:async';
import '../l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_knobs.dart';
import '../theme/typography.dart';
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
    // The overlay sits above every route, so on its own it outlives the screen
    // it was shown over: pressing back popped the page underneath while the ad
    // stayed on top, and the viewer ended up on a screen they had not chosen
    // with the ad closing over it later. The ad's lifetime is the route's.
    final route = ModalRoute.of(context);
    // A route's own animation is what says it is leaving: it reverses the
    // moment the route is popped, and it is dismissed if the pop is immediate.
    final leaving = route?.animation;
    var closed = false;
    var listening = false;
    late OverlayEntry entry;
    late final AnimationStatusListener onStatus;
    void close() {
      if (closed) return;
      closed = true;
      if (listening) leaving?.removeStatusListener(onStatus);
      entry.remove();
      if (!done.isCompleted) done.complete();
    }

    onStatus = (status) {
      if (status == AnimationStatus.reverse ||
          status == AnimationStatus.dismissed) {
        close();
      }
    };

    entry = OverlayEntry(
      builder: (_) => _ImageAdHost(
        ad: ad,
        onClose: close,
      ),
    );
    listening = true;
    leaving?.addStatusListener(onStatus);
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
  /// The hold the viewer actually gets. The server value is already capped
  /// when the ad is parsed, but an ImageAd can also be constructed directly (a
  /// harness fixture did, at 15s), so the bound lives here too: no caller and
  /// no creative can make the viewer wait longer than
  /// [AppKnobs.imageAdSkipSeconds] before they can close an interstitial.
  int get _skip => widget.ad.skipSeconds.clamp(0, AppKnobs.imageAdSkipSeconds);

  late int _left = _skip;
  Timer? _t;
  Timer? _auto;

  /// An ad can never hold the screen: it closes itself this long after the
  /// close button becomes available.
  static const int _autoCloseAfter = 8;

  @override
  void initState() {
    super.initState();
    _auto = Timer(Duration(seconds: _skip + _autoCloseAfter), () {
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
    final l10n = AppLocalizations.of(context) ??
        lookupAppLocalizations(const Locale('en'));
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
                // No tap handler: the creative is a picture, not a button. A
                // tap on it does nothing at all, and the only thing that
                // leaves the app is the labelled control below.
                child: ClipRRect(
                  key: const Key('image_ad_body'),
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
              // The close control is on screen from the first frame, not
              // conjured when the countdown reaches zero: a viewer can always
              // see how the ad ends. It is usable once the countdown is done.
              Positioned(
                top: 4,
                right: 4,
                child: TextButton.icon(
                  key: canClose
                      ? const Key('image_ad_close')
                      : const Key('image_ad_countdown'),
                  style: TextButton.styleFrom(
                      backgroundColor: Colors.black87,
                      foregroundColor:
                          canClose ? Colors.white : Colors.white70,
                      minimumSize: const Size(112, 48),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24))),
                  onPressed: canClose
                      ? () => widget.onClosed != null
                          ? widget.onClosed!()
                          : Navigator.of(context).pop()
                      : null,
                  icon: const Icon(Icons.close_rounded, size: 20),
                  // A word, not just an icon: nobody has to recognise it.
                  label: Text(
                      canClose
                          ? l10n.paywallClose
                          : l10n.imageAdSkipIn(_left),
                      style: AppType.ui(
                          fontSize: 16, fontWeight: FontWeight.w700)),
                ),
              ),
              // The only control that leaves the app. A creative with no link
              // gets no button at all, and a paid ad that supplied no label of
              // its own gets the neutral one so it is never unclickable.
              if (widget.ad.linkUrl.isNotEmpty)
                Positioned(
                  right: 16,
                  bottom: 12,
                  child: FilledButton(
                    key: const Key('image_ad_cta'),
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: Colors.black,
                      minimumSize: const Size(112, 44),
                    ),
                    onPressed: _open,
                    // The style goes on the child, not on styleFrom(textStyle:).
                    // A ButtonStyle text style replaces the inherited one with
                    // fontFamily and fontFamilyFallback null, so a Chinese label
                    // here lost the CJK chain and boxed out. The skip chip above
                    // styles its Text for the same reason.
                    child: Text(widget.ad.ctaLabel.isNotEmpty
                        ? widget.ad.ctaLabel
                        : l10n.imageAdLearnMore,
                        style: AppType.ui(
                            fontSize: 15, fontWeight: FontWeight.w800)),
                  ),
                ),
              Positioned(
                // Panel radius is 18: the label sits radius + 4 inside it
                // instead of in the corner's curve zone.
                left: 22,
                bottom: 22,
                child: Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).promoAdLabel,
                    style: AppType.ui(
                        fontSize: 11,
                        color: Colors.white.withValues(alpha: 0.8))),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
