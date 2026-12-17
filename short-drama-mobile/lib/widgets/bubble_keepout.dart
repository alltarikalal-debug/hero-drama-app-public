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

  static final Map<Object, Rect? Function()> _zones =
      <Object, Rect? Function()>{};

  /// True while a full-screen ad is up (the dashboard image ad, which covers
  /// most of the screen). No bubble is drawn or spawned then: the ad is paid
  /// inventory and a poster bubble sat on its headline.
  static final ValueNotifier<bool> adShowing = ValueNotifier<bool>(false);

  /// Places a screen reserves for a bubble (Profile's header under the
  /// avatar). A reserved slot is not a keep-out: a bubble lands there first.
  static final Map<Object, Rect? Function()> _slots =
      <Object, Rect? Function()>{};

  static void register(Object key, Rect? Function() rect) => _zones[key] = rect;

  /// Bands a screen reserves for the companion peek (its figure and line).
  /// A screen that has not reserved one gets no peek at all: the companion
  /// may only stand where the page made room for it.
  static final Map<Object, Rect? Function()> _peekBands =
      <Object, Rect? Function()>{};

  static void registerPeekBand(Object key, Rect? Function() rect) =>
      _peekBands[key] = rect;

  static void unregisterPeekBand(Object key) => _peekBands.remove(key);

  /// True while a mounted page has reserved a band for the companion, whether
  /// or not its rectangle is measurable yet. Presence, not geometry: a band is
  /// registered in initState, before the page is laid out, so the peek can
  /// decide on its very first build instead of waiting for a second frame.
  static bool get hasPeekBand => _peekBands.isNotEmpty;

  static List<Rect> get peekBands {
    final out = <Rect>[];
    for (final f in _peekBands.values) {
      final r = f();
      if (r != null && !r.isEmpty) out.add(r);
    }
    return out;
  }

  static void registerSlot(Object key, Rect? Function() rect) =>
      _slots[key] = rect;

  static void unregisterSlot(Object key) => _slots.remove(key);

  /// The tab the viewer is on, set by the tab bar. Zones and slots inside a
  /// [BubbleTabScope] only count while their own tab is the visible one: an
  /// IndexedStack keeps every tab mounted, and without this the hidden tabs'
  /// zones would cover the visible tab and no bubble could ever land.
  static int currentTab = 0;

  /// Reserved landing rects that are on screen right now.
  static List<Rect> get slots {
    final out = <Rect>[];
    for (final f in _slots.values) {
      final r = f();
      if (r != null && !r.isEmpty) out.add(r);
    }
    return out;
  }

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

  /// Chrome: the tab bar and anything else that is not content. An overlay
  /// never draws on it, and unlike a zone this is not optional per screen -
  /// whatever registers here is permanently off limits.
  static final Map<Object, Rect? Function()> _chrome =
      <Object, Rect? Function()>{};

  static void registerChrome(Object key, Rect? Function() rect) =>
      _chrome[key] = rect;

  static void unregisterChrome(Object key) => _chrome.remove(key);

  /// Every chrome rect on screen right now.
  static List<Rect> get chrome {
    final out = <Rect>[];
    for (final f in _chrome.values) {
      final r = f();
      if (r != null && !r.isEmpty) out.add(r);
    }
    return out;
  }

  /// True when [rect] may hold an overlay: it touches no registered zone
  /// (each grown by [pad]) and no chrome at all. This is the one rule both the
  /// companion peek and the coin bubble go through, so neither can land on a
  /// card line, a label or the tab bar.
  static bool clears(Rect rect, {double pad = 8, Object? ignore}) {
    if (hits(rect, pad: pad, ignore: ignore)) return false;
    for (final f in _chrome.values) {
      final c = f();
      if (c == null || c.isEmpty) continue;
      if (rect.overlaps(c)) return false;
    }
    return true;
  }

  /// True when [rect] touches any zone, each grown by [pad] so a bubble never
  /// lands flush against a control either.
  static bool hits(Rect rect, {double pad = 8, Object? ignore}) {
    for (final e in _zones.entries) {
      // An overlay's own band is where it is, not something it has to clear:
      // without this a bubble blocks the very corner it is standing in.
      if (ignore != null && identical(e.key, ignore)) continue;
      final z = e.value();
      if (z == null || z.isEmpty) continue;
      if (rect.overlaps(z.inflate(pad))) return true;
    }
    return false;
  }

  @visibleForTesting
  static void clear() {
    _zones.clear();
    _slots.clear();
    _peekBands.clear();
    _chrome.clear();
  }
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
    final tab = BubbleTabScope.of(context);
    if (tab != null && tab != BubbleKeepOut.currentTab) return null;
    final ro = context.findRenderObject();
    if (ro is! RenderBox || !ro.hasSize || !ro.attached) return null;
    final origin = ro.localToGlobal(Offset.zero);
    return origin & ro.size;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Tags everything under one tab so its keep-out zones and landing slots only
/// count while that tab is the visible one.
class BubbleTabScope extends InheritedWidget {
  const BubbleTabScope({super.key, required this.index, required super.child});

  final int index;

  static int? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<BubbleTabScope>()?.index;

  @override
  bool updateShouldNotify(BubbleTabScope old) => old.index != index;
}

/// A band a screen reserves for the companion peek. Without one on the page
/// the peek does not draw, so it can never stand on a title, a card line, a
/// list row or the tab bar.
class PeekBand extends StatefulWidget {
  const PeekBand({super.key, required this.child});

  final Widget child;

  @override
  State<PeekBand> createState() => _PeekBandState();
}

class _PeekBandState extends State<PeekBand> {
  @override
  void initState() {
    super.initState();
    BubbleKeepOut.registerPeekBand(this, _rect);
  }

  @override
  void dispose() {
    BubbleKeepOut.unregisterPeekBand(this);
    super.dispose();
  }

  Rect? _rect() {
    if (!mounted) return null;
    final tab = BubbleTabScope.of(context);
    if (tab != null && tab != BubbleKeepOut.currentTab) return null;
    final ro = context.findRenderObject();
    if (ro is! RenderBox || !ro.hasSize || !ro.attached) return null;
    return ro.localToGlobal(Offset.zero) & ro.size;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Marks chrome - the tab bar - that no overlay may ever occupy. Not a zone:
/// a zone is a per-screen promise, chrome is permanent.
class ChromeKeepOut extends StatefulWidget {
  const ChromeKeepOut({super.key, required this.child});

  final Widget child;

  @override
  State<ChromeKeepOut> createState() => _ChromeKeepOutState();
}

class _ChromeKeepOutState extends State<ChromeKeepOut> {
  @override
  void initState() {
    super.initState();
    BubbleKeepOut.registerChrome(this, _rect);
  }

  @override
  void dispose() {
    BubbleKeepOut.unregisterChrome(this);
    super.dispose();
  }

  Rect? _rect() {
    if (!mounted) return null;
    final ro = context.findRenderObject();
    if (ro is! RenderBox || !ro.hasSize || !ro.attached) return null;
    return ro.localToGlobal(Offset.zero) & ro.size;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// A place a screen deliberately leaves free for a bubble. The bubble layer
/// lands here before it looks for a random clean spot, so a screen can give
/// the bubble a home (Profile's header) instead of losing it entirely.
class BubbleLandingSlot extends StatefulWidget {
  const BubbleLandingSlot({super.key, required this.child});

  final Widget child;

  @override
  State<BubbleLandingSlot> createState() => _BubbleLandingSlotState();
}

class _BubbleLandingSlotState extends State<BubbleLandingSlot> {
  @override
  void initState() {
    super.initState();
    BubbleKeepOut.registerSlot(this, _rect);
  }

  @override
  void dispose() {
    BubbleKeepOut.unregisterSlot(this);
    super.dispose();
  }

  Rect? _rect() {
    if (!mounted) return null;
    final tab = BubbleTabScope.of(context);
    if (tab != null && tab != BubbleKeepOut.currentTab) return null;
    final ro = context.findRenderObject();
    if (ro is! RenderBox || !ro.hasSize || !ro.attached) return null;
    return ro.localToGlobal(Offset.zero) & ro.size;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
