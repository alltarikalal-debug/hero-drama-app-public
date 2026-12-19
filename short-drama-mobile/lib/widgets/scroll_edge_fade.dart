import 'package:flutter/material.dart';

/// A right-edge fade for a row that scrolls sideways.
///
/// A horizontal strip that runs past the viewport looks finished: the last
/// visible chip is cut flat at the screen edge and nothing says there is more.
/// This fades the trailing edge of the row, and only while something is
/// actually past that edge, so a row that already fits is left alone.
///
/// The fade is a mask on the row itself (`BlendMode.dstIn`), not a painted
/// gradient, so it fades to whatever is behind the row and needs no colour of
/// its own: the same widget works on discover's gradient and on the arena's
/// paper. The mask is driven by the row's own scroll metrics, so it appears
/// when the content grows and disappears when the row is scrolled to its end.
class ScrollEdgeFade extends StatefulWidget {
  const ScrollEdgeFade({
    super.key,
    required this.child,
    this.fadeWidth = 32,
  });

  /// The scrollable row to fade. It must scroll on the horizontal axis.
  final Widget child;

  /// How much of the trailing edge is faded, in logical pixels.
  final double fadeWidth;

  @override
  State<ScrollEdgeFade> createState() => ScrollEdgeFadeState();
}

/// Public so a test can read [fading]: the switch is the whole behaviour, and
/// a private state class left nothing a test could name.
class ScrollEdgeFadeState extends State<ScrollEdgeFade> {
  bool _hasMore = false;

  /// True while the row has content past its trailing edge, which is exactly
  /// when the fade is painted.
  bool get fading => _hasMore;

  void _update(ScrollMetrics m) {
    // 0.5 because a fractional remainder is not content anybody can scroll to.
    final more = m.extentAfter > 0.5;
    if (more != _hasMore && mounted) setState(() => _hasMore = more);
  }

  @override
  Widget build(BuildContext context) {
    // The mask is always in the tree, and only its stops change. Wrapping the
    // row in a ShaderMask the first time content runs past the edge re-parents
    // the list, which rebuilds its element and resets the scroll offset: a
    // drag test that scrolled a chip into view watched it scroll back out one
    // frame later. A stable tree keeps the position.
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (n) {
        _update(n.metrics);
        return false;
      },
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          _update(n.metrics);
          return false;
        },
        child: ShaderMask(
          // No key that carries the state. A key that changes when the row
          // starts scrolling remounts everything under it, the row's list
          // included, and the scroll offset resets to zero: a drag scrolled a
          // chip into view and the next frame put it back off screen.
          blendMode: BlendMode.dstIn,
          shaderCallback: (rect) {
            if (!_hasMore) {
              return const LinearGradient(
                colors: [Colors.white, Colors.white],
              ).createShader(rect);
            }
            final w = rect.width <= 0
                ? 0.0
                : (widget.fadeWidth / rect.width).clamp(0.0, 0.95);
            return LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: const [Colors.white, Colors.white, Colors.transparent],
              stops: [0.0, 1.0 - w, 1.0],
            ).createShader(rect);
          },
          child: widget.child,
        ),
      ),
    );
  }
}
