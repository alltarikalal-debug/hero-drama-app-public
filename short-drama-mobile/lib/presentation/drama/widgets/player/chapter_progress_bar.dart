import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import '../../../../theme/app_theme.dart';
import '../../../../theme/world_theme.dart';

/// Worlds mode (a character is active): [world]. Classic: the fixed [classic]
/// colour exactly as before. No new colour source: [world] is always an
/// AppTheme accent token.
Color _wc(Color classic, Color world) =>
    WorldTheme.accent == null ? classic : world;


String _fmt(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return h > 0 ? '$h:$m:$s' : '$m:$s';
}

/// Progress bar with buffered indicator, drag scrubbing + time tooltip and
/// chapter tick marks at 25% / 50% / 75%.
class ChapterProgressBar extends StatefulWidget {
  const ChapterProgressBar({super.key, required this.controller});

  final VideoPlayerController controller;

  @override
  State<ChapterProgressBar> createState() => _ChapterProgressBarState();
}

class _ChapterProgressBarState extends State<ChapterProgressBar> {
  double? _dragFraction;
  bool _wasPlaying = false;

  @override
  Widget build(BuildContext context) {
    final value = widget.controller.value;
    final duration = value.duration;
    final totalMs = duration.inMilliseconds;
    if (totalMs <= 0) return const SizedBox(height: 28);

    final playedFraction = _dragFraction ??
        (value.position.inMilliseconds / totalMs).clamp(0.0, 1.0);

    double bufferedFraction = 0;
    for (final range in value.buffered) {
      final f = range.end.inMilliseconds / totalMs;
      if (f > bufferedFraction) bufferedFraction = f.clamp(0.0, 1.0);
    }

    final dragPos = Duration(milliseconds: (playedFraction * totalMs).round());

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        void updateDrag(double dx) {
          setState(() => _dragFraction = (dx / width).clamp(0.0, 1.0));
        }

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: (d) {
            _wasPlaying = widget.controller.value.isPlaying;
            widget.controller.pause();
            updateDrag(d.localPosition.dx);
          },
          onHorizontalDragUpdate: (d) => updateDrag(d.localPosition.dx),
          onHorizontalDragEnd: (_) async {
            final target = dragPos;
            setState(() => _dragFraction = null);
            await widget.controller.seekTo(target);
            if (_wasPlaying) await widget.controller.play();
          },
          onTapDown: (d) {
            final f = (d.localPosition.dx / width).clamp(0.0, 1.0);
            widget.controller
                .seekTo(Duration(milliseconds: (f * totalMs).round()));
          },
          child: SizedBox(
            height: 28,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // Track + buffered + played + chapters + thumb
                Positioned(
                  left: 0,
                  right: 0,
                  top: 12,
                  child: SizedBox(
                    height: 4,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            color: AppTheme.hairline,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        FractionallySizedBox(
                          widthFactor: bufferedFraction,
                          child: Container(
                            decoration: BoxDecoration(
                              color: AppTheme.bone.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                        FractionallySizedBox(
                          widthFactor: playedFraction.toDouble(),
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(colors: [
                                _wc(AppTheme.signal, AppTheme.accentBlueDark),
                                AppTheme.accentBlueLight
                              ]),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                        for (final f in const [0.25, 0.5, 0.75])
                          Positioned(
                            left: width * f - 1,
                            top: -2,
                            child: Container(
                              width: 2,
                              height: 8,
                              color: Colors.white.withValues(alpha: 0.7),
                            ),
                          ),
                        Positioned(
                          left: width * playedFraction - 14,
                          top: -4,
                          child: const SizedBox(
                            key: Key('sword_thumb'),
                            width: 28,
                            height: 12,
                            child: CustomPaint(painter: SwordThumbPainter()),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // Tooltip while scrubbing
                if (_dragFraction != null)
                  Positioned(
                    left: (width * playedFraction - 44).clamp(0.0, width - 88),
                    top: -22,
                    child: Container(
                      width: 88,
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.75),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${_fmt(dragPos)} / ${_fmt(duration)}',
                        style:
                            const TextStyle(color: Colors.white, fontSize: 10),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Small sword used as the scrubber thumb: gold guard, pale blade pointing right.
class SwordThumbPainter extends CustomPainter {
  const SwordThumbPainter();
  @override
  void paint(Canvas c, Size s) {
    final cy = s.height / 2;
    final blade = Path()
      ..moveTo(9, cy - 2)
      ..lineTo(s.width - 5, cy - 2)
      ..lineTo(s.width, cy)
      ..lineTo(s.width - 5, cy + 2)
      ..lineTo(9, cy + 2)
      ..close();
    // Chic: the playhead is bone metal with a red edge — no gold.
    c.drawPath(blade, Paint()..color = AppTheme.bone);
    c.drawRect(Rect.fromLTWH(7, 0, 3, s.height),
        Paint()..color = AppTheme.signal);
    c.drawRect(Rect.fromLTWH(0, cy - 1.5, 7, 3),
        Paint()..color = _wc(AppTheme.signal, AppTheme.accentBlueDark));
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
