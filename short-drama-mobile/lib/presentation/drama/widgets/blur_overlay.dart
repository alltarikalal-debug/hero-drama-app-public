import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../models/drama/playback_model.dart';

/// Blurs part of the video during dashboard-defined time ranges. Sits above
/// the video, below the controls, and never takes touches.
class BlurSegmentsOverlay extends StatelessWidget {
  const BlurSegmentsOverlay({
    super.key,
    required this.listenable,
    required this.positionOf,
    required this.segments,
  });

  final Listenable listenable;
  final Duration Function() positionOf;
  final List<BlurSegment> segments;

  @override
  Widget build(BuildContext context) {
    if (segments.isEmpty) return const SizedBox.shrink();
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: listenable,
        builder: (context, _) {
          final pos = positionOf().inMilliseconds / 1000.0;
          BlurSegment? active;
          for (final s in segments) {
            if (s.activeAt(pos)) {
              active = s;
              break;
            }
          }
          if (active == null) return const SizedBox.shrink();
          return LayoutBuilder(builder: (context, c) {
            final seg = active!;
            return Stack(children: [
              Positioned(
                key: const ValueKey('blur-region'),
                left: seg.x * c.maxWidth,
                top: seg.y * c.maxHeight,
                width: (seg.w * c.maxWidth).clamp(0.0, c.maxWidth),
                height: (seg.h * c.maxHeight).clamp(0.0, c.maxHeight),
                child: ClipRect(
                  child: BackdropFilter(
                    filter: ui.ImageFilter.blur(
                        sigmaX: seg.sigma, sigmaY: seg.sigma),
                    child: const ColoredBox(color: Color(0x11000000)),
                  ),
                ),
              ),
            ]);
          });
        },
      ),
    );
  }
}
