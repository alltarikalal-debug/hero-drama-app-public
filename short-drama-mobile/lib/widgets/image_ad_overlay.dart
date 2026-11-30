import 'dart:async';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/image_ads.dart';
import 'custom_image_widget.dart';

/// IMAGE ad covering about 3/4 of the screen with the content behind it still
/// visible. The close button appears after [ImageAd.skipSeconds] (0 = at once).
class ImageAdOverlay extends StatefulWidget {
  const ImageAdOverlay({super.key, required this.ad});
  final ImageAd ad;

  static Future<void> show(BuildContext context, ImageAd ad) {
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      transitionDuration: const Duration(milliseconds: 250),
      pageBuilder: (_, __, ___) => ImageAdOverlay(ad: ad),
      transitionBuilder: (_, a, __, child) => FadeTransition(
        opacity: a,
        child: ScaleTransition(scale: Tween(begin: 0.95, end: 1.0).animate(a), child: child),
      ),
    );
  }

  @override
  State<ImageAdOverlay> createState() => _ImageAdOverlayState();
}

class _ImageAdOverlayState extends State<ImageAdOverlay> {
  late int _left = widget.ad.skipSeconds;
  Timer? _t;

  @override
  void initState() {
    super.initState();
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
    final w = size.width * 0.88, h = size.height * 0.75;
    final canClose = _left == 0;
    return PopScope(
      canPop: canClose,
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
                  onTap: _open,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: CustomImageWidget(imageUrl: widget.ad.imageUrl, width: w, height: h),
                  ),
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: canClose
                    ? IconButton.filled(
                        key: const Key('image_ad_close'),
                        style: IconButton.styleFrom(backgroundColor: Colors.black54),
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close_rounded, color: Colors.white),
                        tooltip: 'Close',
                      )
                    : Container(
                        key: const Key('image_ad_countdown'),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                            color: Colors.black54, borderRadius: BorderRadius.circular(16)),
                        child: Text('Skip in $_left s',
                            style: const TextStyle(color: Colors.white, fontSize: 13)),
                      ),
              ),
              Positioned(
                left: 10,
                bottom: 8,
                child: Text('Ad',
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 11)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
