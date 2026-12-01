import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../services/weather_service.dart';

/// Which looping clip (if any) matches a weather kind in a world.
/// Only the five story worlds ship clips. Returns null otherwise.
String? weatherClipFor(String charId, WxKind? kind) {
  const worlds = {'huoling', 'shenyue', 'fengyu', 'xuelian', 'jinlei'};
  if (kind == null || !worlds.contains(charId)) return null;
  final w = const {
    'huoling': 'w1',
    'shenyue': 'w2',
    'fengyu': 'w3',
    'xuelian': 'w4',
    'jinlei': 'w5',
  }[charId]!;
  switch (kind) {
    case WxKind.clouds:
      return 'assets/art/wxvideo_${w}_clouds.mp4';
    case WxKind.storm:
    case WxKind.rain:
      return 'assets/art/wxvideo_${w}_storm.mp4';
    default:
      return null;
  }
}

/// Muted looping video behind the character. One controller at a time,
/// created only while a matching weather event runs, disposed after.
/// Any failure (no codec, no plugin) leaves the static backdrop as is.
class WeatherVideoBackdrop extends StatefulWidget {
  const WeatherVideoBackdrop({super.key, required this.charId});
  final String charId;

  @override
  State<WeatherVideoBackdrop> createState() => _WeatherVideoBackdropState();
}

class _WeatherVideoBackdropState extends State<WeatherVideoBackdrop> {
  final WeatherService _w = WeatherService.instance;
  VideoPlayerController? _c;
  String? _clip;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _w.addListener(_sync);
    _sync();
  }

  Future<void> _sync() async {
    final want = _w.blocked ? null : weatherClipFor(widget.charId, _w.current?.kind);
    if (want == _clip) return;
    final old = _c;
    _clip = want;
    _c = null;
    if (mounted) setState(() => _ready = false);
    await old?.dispose();
    if (want == null) return;
    try {
      final c = VideoPlayerController.asset(want,
          videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true));
      await c.initialize();
      if (!mounted || _clip != want) {
        await c.dispose();
        return;
      }
      await c.setVolume(0);
      await c.setLooping(true);
      await c.play();
      _c = c;
      setState(() => _ready = true);
    } catch (_) {
      // Leave the static backdrop.
    }
  }

  @override
  void dispose() {
    _w.removeListener(_sync);
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (c == null || !_ready) return const SizedBox.shrink();
    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedOpacity(
          key: const ValueKey('wx-video'),
          opacity: _ready ? 0.85 : 0,
          duration: const Duration(milliseconds: 400),
          child: FittedBox(
            fit: BoxFit.cover,
            clipBehavior: Clip.hardEdge,
            child: SizedBox(
              width: c.value.size.width,
              height: c.value.size.height,
              child: VideoPlayer(c),
            ),
          ),
        ),
      ),
    );
  }
}
