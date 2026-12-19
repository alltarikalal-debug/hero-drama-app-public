import 'dart:async';
import 'dart:math' as math;
import '../l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/app_config_service.dart';
import '../services/engagement.dart';
import '../services/episode_social.dart';

/// User setting for the flying preset comments (danmaku). OFF by default.
///
/// It returns when real comments do: the presets are canned phrases and emoji
/// ("So good", "So hyped") that a viewer cannot tell from other people
/// reacting, so nothing here is drawn until there is a real comment stream
/// behind it.
class DanmakuService extends ChangeNotifier {
  DanmakuService._();
  static final DanmakuService instance = DanmakuService._();
  bool enabled = false;
  bool _loaded = false;

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      enabled = (await SharedPreferences.getInstance()).getBool('danmaku_on') ?? false;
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

/// Comment stack at the bottom left of the video, like live-stream comments:
/// new lines appear at the bottom and push older ones up, then each fades out.
/// Two sources: sparse preset comments (emoji and canned phrases, at most 2
/// alive) and the viewer's own comments, which show at once.
///
/// WAITING ON REAL COMMENTS. Both sources are off: the viewer half is inert
/// now that the player has no comment box, and the preset half is canned
/// phrases and emoji that a viewer reads as other people reacting, so
/// DanmakuService and AppConfigService.expDanmaku both default to false and
/// the player does not mount this layer at all. It returns when real comments
/// do.
class DanmakuLayer extends StatefulWidget {
  const DanmakuLayer(
      {super.key,
      required this.playing,
      this.seed = 0,
      this.gap,
      this.episodeId});
  final bool Function() playing;
  final int seed;
  final Duration? gap;
  final String? episodeId;

  @override
  State<DanmakuLayer> createState() => _DanmakuLayerState();
}

class _Line {
  _Line(this.text, {this.mine = false});
  final String text;
  final bool mine;

  /// Age in seconds, advanced once a second by the layer's timer.
  int age = 0;
}

class _DanmakuLayerState extends State<DanmakuLayer> {
  static const _lifeSeconds = 7;
  static const _maxShown = 4;
  final List<_Line> _lines = [];
  late final math.Random _rnd = math.Random(widget.seed);
  Timer? _t;
  int _sinceLast = 0;
  int _seenMine = 0;

  @override
  void initState() {
    super.initState();
    DanmakuService.instance.load();
    DanmakuService.instance.addListener(_onSetting);
    final id = widget.episodeId;
    if (id != null) {
      _seenMine = EpisodeSocial.instance.commentCount(id);
      EpisodeSocial.instance.addListener(_onSocial);
    }
    _t = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _onSetting() {
    if (!DanmakuService.instance.enabled) _lines.removeWhere((l) => !l.mine);
    if (mounted) setState(() {});
  }

  /// A new comment from the viewer appears straight away, even when the
  /// preset comments are switched off.
  void _onSocial() {
    final id = widget.episodeId;
    if (id == null || !mounted) return;
    final all = EpisodeSocial.instance.commentsOf(id);
    while (_seenMine < all.length) {
      _lines.add(_Line(all[_seenMine].text, mine: true));
      _seenMine++;
    }
    while (_lines.length > _maxShown) {
      _lines.removeAt(0);
    }
    setState(() {});
  }

  void _tick() {
    if (!mounted) return;
    for (final l in _lines) {
      l.age++;
    }
    final before = _lines.length;
    _lines.removeWhere((l) => l.age > _lifeSeconds);
    var changed = before != _lines.length || _lines.isNotEmpty;
    if (DanmakuService.instance.enabled &&
        AppConfigService.instance.expDanmaku &&
        widget.playing()) {
      _sinceLast++;
      final every = widget.gap != null
          ? widget.gap!.inSeconds
          : AppConfigService.instance.expDanmakuGapSeconds;
      if (_sinceLast >= every + _rnd.nextInt(5) &&
          !(MediaQuery.maybeOf(context)?.disableAnimations ?? false) &&
          canShowDanmaku(_lines.where((l) => !l.mine).length) &&
          _lines.length < _maxShown) {
        _sinceLast = 0;
        final presets = danmakuPresets(
            localeName: Localizations.localeOf(context).languageCode);
        _lines.add(_Line(presets[_rnd.nextInt(presets.length)]));
        changed = true;
      }
    }
    if (changed) setState(() {});
  }

  @override
  void dispose() {
    _t?.cancel();
    DanmakuService.instance.removeListener(_onSetting);
    if (widget.episodeId != null) {
      EpisodeSocial.instance.removeListener(_onSocial);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_lines.isEmpty) return const SizedBox.shrink();
    final size = MediaQuery.of(context).size;
    return IgnorePointer(
      child: Align(
        alignment: Alignment.bottomLeft,
        child: Padding(
          // Above the caption line and the scrubber, left of the side rail.
          padding: EdgeInsets.only(left: 12, bottom: size.height * 0.22),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: size.width * 0.62),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final l in _lines)
                  _CommentPill(
                      key: ObjectKey(l),
                      line: l,
                      fading: l.age >= _lifeSeconds),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CommentPill extends StatelessWidget {
  const _CommentPill({super.key, required this.line, required this.fading});
  final _Line line;
  final bool fading;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      builder: (_, t, child) => Opacity(
        opacity: t * (fading ? 0.0 : 1.0),
        child: Transform.translate(offset: Offset(0, 14 * (1 - t)), child: child),
      ),
      child: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.38),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            child: Text.rich(
              TextSpan(children: [
                if (line.mine)
                  TextSpan(
                      text: (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).danmakuYouPrefix,
                      style: TextStyle(
                          color: Color(0xFFFFC247), fontWeight: FontWeight.w800)),
                TextSpan(text: line.text),
              ]),
              key: const Key('danmaku_bubble'),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w600,
                decoration: TextDecoration.none,
                shadows: [Shadow(blurRadius: 3, color: Colors.black87)],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
