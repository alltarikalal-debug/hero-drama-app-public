import 'package:flutter/widgets.dart';

/// Rectangles the floating poster bubbles must never cover, in global (screen)
/// coordinates.
///
/// A widget that has to stay readable (the Play button, the XP row, an empty
/// shelf's text, a card's title line) wraps itself in [BubbleKeepOutZone]. The
/// zone registers a *getter*, not a snapshot, so a scrolled or relaid-out
/// widget reports its current rectangle every time the bubble layer asks.
class BubbleKeepOut {
  BubbleKeepOut._();

  static final Map<Object, Rect? Function()> _zones = <Object, Rect? Function()>{};

  /// True while a full-screen ad is up (the dashboard image ad, which covers
  /// most of the screen). No bubble is drawn or spawned then: the ad is paid
  /// inventory and a poster bubble sat on its headline.
  static final ValueNotifier<bool> adShowing = ValueNotifier<bool>(false);

  static void register(Object key, Rect? Function() rect) => _zones[key] = rect;

  static void unregister(Object key) => _zones.remove(key);

  /// Every zone that currently has a rectangle on screen.
  static List<Rect> get zones {
    final out = <Rect>[];
    for (final f in _zones.values) {
      final r = f();
      if (r != null && !r.isEmpty) out.add(r);
    }
    return out;
  }

  /// True when [rect] touches any zone, each grown by [pad] so a bubble never
  /// lands flush against a control either.
  static bool hits(Rect rect, {double pad = 8}) {
    for (final f in _zones.values) {
      final z = f();
      if (z == null || z.isEmpty) continue;
      if (rect.overlaps(z.inflate(pad))) return true;
    }
    return false;
  }

  @visibleForTesting
  static void clear() => _zones.clear();
}

/// Marks a piece of UI a bubble must not cover. Reports its rectangle lazily,
/// so the value is always the current one, including after a scroll.
class BubbleKeepOutZone extends StatefulWidget {
  const BubbleKeepOutZone({super.key, required this.child});

  final Widget child;

  @override
  State<BubbleKeepOutZone> createState() => _BubbleKeepOutZoneState();
}

class _BubbleKeepOutZoneState extends State<BubbleKeepOutZone> {
  @override
  void initState() {
    super.initState();
    BubbleKeepOut.register(this, _rect);
  }

  @override
  void dispose() {
    BubbleKeepOut.unregister(this);
    super.dispose();
  }

  Rect? _rect() {
    if (!mounted) return null;
    final ro = context.findRenderObject();
    if (ro is! RenderBox || !ro.hasSize || !ro.attached) return null;
    final origin = ro.localToGlobal(Offset.zero);
    return origin & ro.size;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
