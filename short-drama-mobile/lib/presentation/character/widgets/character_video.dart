import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

/// Optional video assets for characters, next to the images:
///   `assets/characters/<id>/<pose>.mp4`   (or .webm / .mov)
/// When a video exists for a pose, [AnimatedCharacter] plays it (looped,
/// muted) instead of the animated PNG. With no video the PNG path is used
/// exactly as before, so nothing breaks while the assets are missing.
///
/// Transparency: video_player on Android/iOS does not render an alpha channel
/// reliably, so a video plays on its own background (the world gradient behind
/// the card, or [background]). For a see-through character keep the PNG, or
/// ship a video whose background matches the world colour. A real alpha
/// pipeline (packed colour+mask video with a shader) is a later step.
class CharacterVideos {
  static const exts = ['mp4', 'webm', 'mov'];
  static Set<String>? _assets;
  static final Map<String, String?> _cache = {};

  static Future<void> _load() async {
    if (_assets != null) return;
    try {
      final m = await AssetManifest.loadFromAssetBundle(rootBundle);
      _assets = m.listAssets().where((a) => a.startsWith('assets/characters/')).toSet();
    } catch (_) {
      _assets = <String>{};
    }
  }

  /// The video asset path for [charId]/[pose], or null when there is none.
  static Future<String?> find(String charId, String pose) async {
    final key = '$charId/$pose';
    if (_cache.containsKey(key)) return _cache[key];
    await _load();
    String? hit;
    for (final e in exts) {
      final p = 'assets/characters/$charId/$pose.$e';
      if (_assets!.contains(p)) {
        hit = p;
        break;
      }
    }
    return _cache[key] = hit;
  }

  @visibleForTesting
  static void resetForTest() {
    _assets = null;
    _cache.clear();
  }
}

/// Plays one character video, looped and muted, fitted into its box.
/// Shows [fallback] until the first frame, and on any playback error.
class CharacterVideo extends StatefulWidget {
  const CharacterVideo({super.key, required this.asset, this.fallback, this.background, this.height = 260});
  final String asset;
  final Widget? fallback;
  final Color? background;
  final double height;

  @override
  State<CharacterVideo> createState() => _CharacterVideoState();
}

class _CharacterVideoState extends State<CharacterVideo> {
  VideoPlayerController? _c;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    final c = VideoPlayerController.asset(widget.asset, videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true));
    _c = c;
    c.initialize().then((_) async {
      await c.setLooping(true);
      await c.setVolume(0);
      await c.play();
      if (mounted) setState(() {});
    }).catchError((_) {
      if (mounted) setState(() => _failed = true);
    });
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (_failed || c == null || !c.value.isInitialized) {
      return widget.fallback ?? SizedBox(height: widget.height, width: widget.height * 0.68);
    }
    return SizedBox(
      height: widget.height,
      width: widget.height * c.value.aspectRatio,
      child: ColoredBox(
        color: widget.background ?? Colors.transparent,
        child: VideoPlayer(c),
      ),
    );
  }
}
