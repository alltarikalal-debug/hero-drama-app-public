import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/app_config_service.dart';
import '../services/engagement.dart';

/// User setting for the flying preset comments (danmaku). ON by default.
class DanmakuService extends ChangeNotifier {
  DanmakuService._();
  static final DanmakuService instance = DanmakuService._();
  bool enabled = true;
  bool _loaded = false;

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      enabled = (await SharedPreferences.getInstance()).getBool('danmaku_on') ?? true;
    } catch (_) {}
    notifyListeners();
  }

  Future<void> setEnabled(bool v) async {
    enabled = v;
    notifyListeners();
    try {
      (await SharedPreferences.getInstance()).setBool('danmaku_on', v);
    } catch (_) {}
  }
}

/// Sparse flying comments over the playing video. Preset only (emoji and
/// canned phrases), never free text, at most 2 alive at once. One of the three
/// things allowed over video (with the sponsor and Hero H watermarks).
class DanmakuLayer extends StatefulWidget {
  const DanmakuLayer({super.key, required this.playing, this.seed = 0, this.gap});
  final bool Function() playing;
  final int seed;
  final Duration? gap;

  @override
  State<DanmakuLayer> createState() => _DanmakuLayerState();
}

class _Bubble {
  _Bubble(this.text, this.lane, this.c);
  final String text;
  final int lane;
  final AnimationController c;
}

class _DanmakuLayerState extends State<DanmakuLayer> with TickerProviderStateMixin {
  final List<_Bubble> _alive = [];
  late final math.Random _rnd = math.Random(widget.seed);
  Timer? _t;
  int _sinceLast = 0;

  @override
  void initState() {
    super.initState();
    DanmakuService.instance.load();
    DanmakuService.instance.addListener(_onSetting);
    _t = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _onSetting() {
    if (!DanmakuService.instance.enabled) {
      for (final b in _alive) {
        b.c.dispose();
      }
      _alive.clear();
    }
    if (mounted) setState(() {});
  }

  void _tick() {
    if (!mounted || !DanmakuService.instance.enabled || !AppConfigService.instance.expDanmaku || !widget.playing()) return;
    _sinceLast++;
    final every = widget.gap != null ? widget.gap!.inSeconds : AppConfigService.instance.expDanmakuGapSeconds;
    if (_sinceLast < every + _rnd.nextInt(5)) return;
    if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) return;
    if (!canShowDanmaku(_alive.length)) return;
    _sinceLast = 0;
    final lane = _alive.any((b) => b.lane == 0) ? 1 : 0;
    final c = AnimationController(vsync: this, duration: const Duration(seconds: 7));
    final b = _Bubble(kDanmakuPresets[_rnd.nextInt(kDanmakuPresets.length)], lane, c);
    _alive.add(b);
    c.addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) {
        setState(() => _alive.remove(b));
        c.dispose();
      }
    });
    c.forward();
    setState(() {});
  }

  @override
  void dispose() {
    _t?.cancel();
    DanmakuService.instance.removeListener(_onSetting);
    for (final b in _alive) {
      b.c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!DanmakuService.instance.enabled || _alive.isEmpty) return const SizedBox.shrink();
    final w = MediaQuery.of(context).size.width;
    final h = MediaQuery.of(context).size.height;
    return IgnorePointer(
      child: Stack(children: [
        for (final b in _alive)
          AnimatedBuilder(
            animation: b.c,
            builder: (_, __) => Positioned(
              left: w - (w + 220) * b.c.value,
              top: h * (0.24 + 0.07 * b.lane),
              child: Text(
                b.text,
                key: const Key('danmaku_bubble'),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  shadows: [Shadow(blurRadius: 4, color: Colors.black87)],
                ),
              ),
            ),
          ),
      ]),
    );
  }
}
