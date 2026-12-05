import '../../../core/zt.dart';
import 'character_video.dart';
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../services/accessory_service.dart';
import '../../../services/character/character_expression.dart';
import '../../../services/character/character_service.dart';
import '../../../services/home_prefs.dart';
import '../character_choice_screen.dart';
import '../../../theme/app_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../../widgets/bubble_keepout.dart';
import '../../../services/media/audio_service.dart';
import '../../../services/level_service.dart';
import '../../../services/time_of_day_scene.dart';
import '../../../services/character/pack_characters.dart';
import 'pack_character.dart';

final Map<String, Future<ui.Image>> _imgCache = {};

/// Test hook: a decoded image belongs to the binding that made it.
@visibleForTesting
void clearCharacterImageCache() => _imgCache.clear();

Future<ui.Image> _loadImage(String asset) {
  return _imgCache.putIfAbsent(asset, () async {
    final data = await rootBundle.load(asset);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    return frame.image;
  });
}

/// A companion character on screen. The five pack characters (thunder, viper,
/// frost, blaze, luna) are drawn by [PackCharacterView], the animated clips,
/// everywhere this widget is used (chooser, quiz, welcome, world picker,
/// entry, weather, watch party). The old 600x900 cast art is only a fallback
/// for an id the pack does not own.
class AnimatedCharacter extends StatelessWidget {
  const AnimatedCharacter({
    super.key,
    required this.character,
    this.pose = 'greeting',
    this.height = 260,
    this.glow = true,
    this.particles = true,
    this.assetOverride,
    this.accessories = true,
    this.talking = false,
    this.priority = false,
  });

  /// Take the single animation slot (see [PackCharacterView.priority]).
  final bool priority;
  final String? assetOverride;
  final HeroCharacter character;
  final String pose;
  final double height;
  final bool glow;
  final bool particles;
  final bool accessories;
  final bool talking;

  static PackMoment momentFor(String pose, {bool talking = false}) {
    if (talking) return PackMoment.talk;
    switch (pose) {
      case 'greeting':
        return PackMoment.greeting;
      case 'celebrate':
      case 'chest':
      case 'present':
        return PackMoment.celebrate;
      case 'crying':
        return PackMoment.sad;
      case 'angry':
        return PackMoment.angry;
      case 'joyful':
      case 'touched':
        return PackMoment.joyful;
      case 'surprised':
        return PackMoment.surprised;
      case 'sleepy':
        return PackMoment.sleepy;
      default:
        return PackMoment.idle;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (PackCharacters.enabled && PackCharacters.byIdOrNull(character.id) != null) {
      // Scales down (never crops or overflows) when the space given is
      // shorter than [height].
      return FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.bottomCenter,
        child: PackCharacterView(
          key: ValueKey('pack-${character.id}-$pose'),
          characterId: character.id,
          moment: momentFor(pose, talking: talking),
          height: height,
          priority: priority,
        ),
      );
    }
    return _LegacyAnimatedCharacter(
      character: character,
      pose: pose,
      height: height,
      glow: glow,
      particles: particles,
      assetOverride: assetOverride,
      accessories: accessories,
      talking: talking,
    );
  }
}

/// Free in-app idle animation for a transparent character PNG:
/// breathing, float, strip-warp hair/cloth sway, glow pulse and embers.
/// Pure Flutter canvas, no paid services. Never place this over the player.
class _LegacyAnimatedCharacter extends StatefulWidget {
  const _LegacyAnimatedCharacter({
    required this.character,
    this.pose = 'greeting',
    this.height = 260,
    this.glow = true,
    this.particles = true,
    this.assetOverride,
    this.accessories = true,
    this.talking = false,
  });

  final String? assetOverride;
  final HeroCharacter character;
  final String pose;
  final double height;
  final bool glow;
  final bool particles;
  final bool accessories;

  /// Mouths the talk frame while true (greetings and chatter bubbles).
  final bool talking;

  @override
  State<_LegacyAnimatedCharacter> createState() => _AnimatedCharacterState();
}

class _AnimatedCharacterState extends State<_LegacyAnimatedCharacter>
    // Two controllers share this state: the idle breath (_c) and the gesture
    // cycle (_gesture). SingleTickerProviderStateMixin allows only one, and the
    // second one threw in debug/test builds.
    with TickerProviderStateMixin {
  late final AnimationController _c;
  ui.Image? _img;
  String? _loadedAsset;
  ui.Image? _blinkImg;
  ui.Image? _talkImg;
  ui.Image? _moodImg;
  CharacterMood? _moodPose;
  bool _blink = false;
  bool _talk = false;
  bool _noAnimations = false;
  String? _videoAsset;
  late final AnimationController _gesture = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2600));
  Timer? _gestureTimer;
  ui.Image? _gestureImg;
  Timer? _blinkTimer;
  Timer? _talkTimer;
  Timer? _moodTimer;
  int _exprSeq = 0;
  final math.Random _rnd = math.Random();
  List<_AccLayer> _layers = const [];
  AccessoryService? _acc;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(seconds: 8))
      ..repeat();
    // Optional video for this pose (assets/characters/<id>/<pose>.mp4|webm|mov).
    CharacterVideos.find(widget.character.id, widget.assetOverride == null ? widget.pose : '').then((v) {
      if (mounted && v != null) setState(() => _videoAsset = v);
    });
    CharacterExpression.instance.addListener(_onExpression);
    _load();
    _scheduleGesture(first: true);
  }

  @override
  void didUpdateWidget(covariant _LegacyAnimatedCharacter old) {
    super.didUpdateWidget(old);
    if (old.character.id != widget.character.id ||
        old.pose != widget.pose ||
        old.assetOverride != widget.assetOverride) {
      _load();
    }
    if (old.talking != widget.talking) _setTalking(widget.talking);
  }

  /// Blink and talk frames exist for the plain state art only. The leveled
  /// looks (lv5/lv10) keep the sway-and-breathe treatment, and so does any
  /// special override and reduced-motion.
  bool get _facesAllowed {
    if (_noAnimations) return false;
    if (_levelAsset() != null) return false;
    final o = widget.assetOverride;
    if (o != null && o != widget.character.asset(widget.pose)) return false;
    return true;
  }

  /// The frame the painter draws right now.
  ui.Image? get _shown {
    if (_moodImg != null) return _moodImg;
    if (_blink && _blinkImg != null) return _blinkImg;
    if (_talk && _talkImg != null) return _talkImg;
    return _img;
  }

  Future<ui.Image?> _tryLoad(String asset) async {
    try {
      return await _loadImage(asset);
    } catch (_) {
      return null;
    }
  }

  /// ZZZ-style idle life: every few seconds the companion plays a short
  /// gesture (hand raised, joyful lean, cheer) by easing into another pose of
  /// the same character and back. Not skeletal animation: the art is flat
  /// poses, so this is a timed pose blend on top of breathing and sway.
  void _scheduleGesture({bool first = false}) {
    _gestureTimer?.cancel();
    if (!mounted) return;
    final ms = first ? 2200 : 5200 + _rnd.nextInt(4200);
    _gestureTimer = Timer(Duration(milliseconds: ms), () async {
      if (!mounted) return;
      if (!_facesAllowed || _moodImg != null || _talk) {
        _scheduleGesture();
        return;
      }
      const poses = ['greeting', 'joyful', 'celebrate', 'touched'];
      final options = poses.where((p) => p != widget.pose).toList();
      final pose = options[_rnd.nextInt(options.length)];
      final img = await _tryLoad(widget.character.asset(pose));
      if (!mounted || img == null) {
        _scheduleGesture();
        return;
      }
      setState(() => _gestureImg = img);
      await _gesture.forward(from: 0);
      if (!mounted) return;
      setState(() => _gestureImg = null);
      _scheduleGesture();
    });
  }

  void _scheduleBlink() {
    _blinkTimer?.cancel();
    if (!mounted || !_facesAllowed) return;
    final ms = 2400 + _rnd.nextInt(3800);
    _blinkTimer = Timer(Duration(milliseconds: ms), () {
      if (!mounted) return;
      if (_blinkImg == null || _moodImg != null) {
        _scheduleBlink();
        return;
      }
      setState(() => _blink = true);
      _blinkTimer = Timer(const Duration(milliseconds: 130), () {
        if (!mounted) return;
        setState(() => _blink = false);
        _scheduleBlink();
      });
    });
  }

  void _setTalking(bool on) {
    _talkTimer?.cancel();
    _talkTimer = null;
    if (!on || !_facesAllowed || _talkImg == null) {
      if (_talk) _talk = false;
      return;
    }
    _talkTimer = Timer.periodic(const Duration(milliseconds: 160), (_) {
      if (!mounted) return;
      setState(() => _talk = !_talk);
    });
  }

  void _onExpression() {
    final e = CharacterExpression.instance;
    final mood = e.mood;
    if (mood == null) {
      _moodTimer?.cancel();
      if (_moodImg != null) {
        setState(() {
          _moodImg = null;
          _moodPose = null;
        });
      }
      return;
    }
    if (e.seq == _exprSeq) return;
    _exprSeq = e.seq;
    _showMood(mood);
  }

  Future<void> _showMood(CharacterMood mood) async {
    if (!mounted || _levelAsset() != null) return;
    final owner = _chars?.current?.id;
    if (owner != null && owner != widget.character.id) return;
    try {
      final img = await _loadImage(widget.character.asset(mood.pose));
      if (!mounted) return;
      setState(() {
        _moodImg = img;
        _moodPose = mood;
      });
      _moodTimer?.cancel();
      _moodTimer = Timer(
          const Duration(milliseconds: CharacterExpression.holdMs), () {
        if (!mounted) return;
        setState(() {
          _moodImg = null;
          _moodPose = null;
        });
      });
    } catch (_) {}
  }

  CharacterService? _chars;

  /// Level 5/10 evolution look, for the user's own (current) character only.
  String? _levelAsset() {
    final c = _chars;
    if (c == null || c.current?.id != widget.character.id) return null;
    return c.levelLook(widget.character);
  }

  Future<void> _load() async {
    final asset = _levelAsset() ??
        widget.assetOverride ??
        widget.character.asset(widget.pose);
    _blinkTimer?.cancel();
    _talkTimer?.cancel();
    _talkTimer = null;
    _blink = false;
    _talk = false;
    _blinkImg = null;
    _talkImg = null;
    try {
      final img = await _loadImage(asset);
      if (!mounted) return;
      setState(() {
        _img = img;
        _loadedAsset = asset;
      });
    } catch (_) {}
    if (!mounted || !_facesAllowed) return;
    _blinkImg = await _tryLoad(widget.character.blinkAsset(widget.pose));
    _talkImg = await _tryLoad(widget.character.talkAsset(widget.pose));
    if (!mounted) return;
    _scheduleBlink();
    if (widget.talking) _setTalking(true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final noAnim = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (noAnim != _noAnimations) {
      _noAnimations = noAnim;
      if (noAnim) {
        _blinkTimer?.cancel();
        _talkTimer?.cancel();
        _talkTimer = null;
        _blink = false;
        _talk = false;
      } else {
        _scheduleBlink();
      }
    }
    AccessoryService? a;
    try {
      a = Provider.of<AccessoryService>(context);
    } catch (_) {}
    if (!identical(a, _acc)) _acc = a;
    CharacterService? cs;
    try {
      cs = Provider.of<CharacterService>(context);
    } catch (_) {}
    final before = _levelAsset();
    _chars = cs;
    if (_levelAsset() != before) _load();
    _loadLayers();
  }

  Future<void> _loadLayers() async {
    final a = _acc;
    // Evolution looks already draw their items in: hide duplicate overlays.
    if (a == null || !widget.accessories || _levelAsset() != null) {
      if (_layers.isNotEmpty) setState(() => _layers = const []);
      return;
    }
    final items = a.equippedItems(widget.character.id);
    final out = <_AccLayer>[];
    for (final it in items) {
      try {
        final img = await _loadImage(a.assetFor(widget.character.id, it.id));
        out.add(_AccLayer(img, a.anchor(widget.character.id, it.id), it.behind,
            full: a.isFull(it.id)));
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() => _layers = out);
  }

  @override
  void dispose() {
    CharacterExpression.instance.removeListener(_onExpression);
    _blinkTimer?.cancel();
    _talkTimer?.cancel();
    _moodTimer?.cancel();
    _gestureTimer?.cancel();
    _gesture.dispose();
    _c.dispose();
    super.dispose();
  }

  /// 0..1 blend weight of the gesture pose: ease in, hold, ease out.
  double _gestureMix() {
    if (_gestureImg == null) return 0;
    final v = _gesture.value;
    if (v < 0.16) return Curves.easeOut.transform(v / 0.16);
    if (v < 0.72) return 1;
    return 1 - Curves.easeInOut.transform((v - 0.72) / 0.28);
  }

  @override
  Widget build(BuildContext context) {
    if (_videoAsset != null) {
      return CharacterVideo(asset: _videoAsset!, height: widget.height);
    }
    final img = _shown;
    if (img == null || _loadedAsset == null) {
      return SizedBox(height: widget.height, width: widget.height * 0.68);
    }
    final aspect = img.width / img.height;
    final w = widget.height * aspect;
    return RepaintBoundary(
      // Test/QA handle: which face frame is showing.
      key: ValueKey('char-face-${_moodPose?.name ?? (_blink ? 'blink' : _talk ? 'talk' : 'base')}'),
      child: SizedBox(
        width: w * 1.25,
        height: widget.height,
        child: AnimatedBuilder(
          animation: Listenable.merge([_c, _gesture]),
          builder: (_, __) => CustomPaint(
            painter: _CharPainter(
              img,
              _c.value,
              widget.character,
              widget.glow,
              widget.particles,
              _layers,
              _gestureImg,
              _gestureMix(),
            ),
          ),
        ),
      ),
    );
  }
}

class _AccLayer {
  _AccLayer(this.img, this.a, this.behind, {this.full = false});
  final ui.Image img;
  final AccessoryAnchor a;
  final bool behind;
  final bool full;
}

class _CharPainter extends CustomPainter {
  _CharPainter(this.img, this.t, this.ch, this.glow, this.particles,
      [this.layers = const [], this.img2, this.mix = 0]);
  final ui.Image? img2;
  final double mix;
  final List<_AccLayer> layers;
  final ui.Image img;
  final double t; // 0..1 over 8 seconds
  final HeroCharacter ch;
  final bool glow;
  final bool particles;

  @override
  void paint(Canvas canvas, Size size) {
    final tau = math.pi * 2;
    final aspect = img.width / img.height;
    final h = size.height * 0.94;
    final w = h * aspect;
    final cx = size.width / 2;

    if (glow) {
      final pulse = 0.55 + 0.25 * math.sin(t * tau * 1.0);
      final paint = Paint()
        ..shader = RadialGradient(colors: [
          ch.accent.withValues(alpha: 0.45 * pulse),
          ch.accent2.withValues(alpha: 0.12 * pulse),
          Colors.transparent,
        ], stops: const [
          0,
          0.55,
          1
        ]).createShader(Rect.fromCircle(
            center: Offset(cx, size.height * 0.5), radius: size.height * 0.62));
      canvas.drawCircle(
          Offset(cx, size.height * 0.5), size.height * 0.62, paint);
    }

    // Float + breathing (scale anchored at the feet).
    final float = math.sin(t * tau * 1.0) * size.height * 0.012;
    final breathe = 1 + math.sin(t * tau * 2.0) * 0.016 + mix * 0.012;
    canvas.save();
    final footY = size.height - (size.height - h) / 2 + float;
    canvas.translate(cx, footY);
    canvas.scale(breathe, breathe);
    // Slow weight shift: a faint lean around the feet.
    canvas.rotate(math.sin(t * tau * 1.0 + 0.6) * 0.012 + mix * 0.01);

    void drawLayers(bool behind) {
      for (final l in layers) {
        if (l.behind != behind) continue;
        if (l.full) {
          // Same canvas as the state art: draw over the character rect.
          final fh = h, fw = h * l.img.width / l.img.height;
          canvas.drawImageRect(
              l.img,
              Rect.fromLTWH(
                  0, 0, l.img.width.toDouble(), l.img.height.toDouble()),
              Rect.fromLTWH(-fw / 2, -fh, fw, fh),
              Paint()..filterQuality = FilterQuality.medium);
          continue;
        }
        final ih = l.a.h * h;
        final iw = ih * l.img.width / l.img.height;
        final cxp = -w / 2 + l.a.x * w;
        final cyp = -h + l.a.y * h;
        canvas.drawImageRect(
            l.img,
            Rect.fromLTWH(0, 0, l.img.width.toDouble(), l.img.height.toDouble()),
            Rect.fromCenter(center: Offset(cxp, cyp), width: iw, height: ih),
            Paint()..filterQuality = FilterQuality.medium);
      }
    }

    drawLayers(true);
    const strips = 40;
    final srcH = img.height / strips;
    final dstH = h / strips;
    final paint = Paint()..filterQuality = FilterQuality.medium;
    for (var i = 0; i < strips; i++) {
      final y = i / strips; // 0 top .. 1 bottom
      // Hair/cloth sway: bigger toward the bottom hem and a little at top.
      final amp = (0.15 + 0.85 * y * y) * w * 0.022 + (1 - y) * w * 0.005;
      final dx = math.sin(t * tau * 2 + y * 3.2) * amp;
      final src = Rect.fromLTWH(0, i * srcH, img.width.toDouble(), srcH + 1);
      final dst = Rect.fromLTWH(-w / 2 + dx, -h + i * dstH, w, dstH + 0.8);
      canvas.drawImageRect(img, src, dst, paint);
      final g = img2;
      if (g != null && mix > 0.01) {
        final gs = g.height / strips;
        canvas.drawImageRect(
            g,
            Rect.fromLTWH(0, i * gs, g.width.toDouble(), gs + 1),
            dst,
            Paint()
              ..filterQuality = FilterQuality.medium
              ..color = Color.fromRGBO(255, 255, 255, mix));
      }
    }
    drawLayers(false);
    canvas.restore();

    if (particles) {
      // Per-world particles: embers rise, moon dust drifts, leaves blow across,
      // snow falls, gold flecks twinkle.
      for (var i = 0; i < 14; i++) {
        final seed = i * 0.6180339;
        final p = (t * 1.0 + seed) % 1.0; // loops once per 8 s
        final a = math.sin(p * math.pi).clamp(0.0, 1.0);
        final r = 1.2 + (i % 3) * 0.9;
        final base = (i.isEven ? ch.accent2 : ch.accent);
        double x, y;
        switch (ch.id) {
          case 'frost':
          case 'xuelian': // snow falls
            x = cx + math.sin(seed * 41 + p * tau) * w * 0.5 + (seed * 7 % 1 - 0.5) * w * 0.5;
            y = size.height * p;
            canvas.drawCircle(Offset(x, y), r + 0.6,
                Paint()..color = Colors.white.withValues(alpha: 0.8 * a));
            continue;
          case 'viper':
          case 'fengyu': // leaves blow sideways
            x = cx - w * 0.6 + p * w * 1.2;
            y = size.height * (0.15 + (seed * 5 % 1) * 0.7) + math.sin(p * tau * 2 + seed * 9) * 10;
            canvas.save();
            canvas.translate(x, y);
            canvas.rotate(p * tau * 2 + seed * 6);
            canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: r * 4, height: r * 1.8),
                Paint()..color = base.withValues(alpha: 0.7 * a));
            canvas.restore();
            continue;
          case 'luna':
          case 'shenyue': // slow moon dust
            x = cx + math.sin(seed * 31 + p * tau * 0.5) * w * 0.55;
            y = size.height * (1.0 - p * 0.6) - size.height * 0.2 * (seed % 1);
            canvas.drawCircle(Offset(x, y), r * 0.9,
                Paint()
                  ..color = const Color(0xFFCFE0FF).withValues(alpha: 0.7 * a)
                  ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.2));
            continue;
          case 'thunder':
          case 'jinlei': // gold flecks twinkle in place
            x = cx + (seed * 13 % 1 - 0.5) * w * 1.0;
            y = size.height * (0.1 + (seed * 17 % 1) * 0.8);
            final tw = (math.sin(p * tau * 2) * 0.5 + 0.5);
            canvas.save();
            canvas.translate(x, y);
            canvas.rotate(math.pi / 4);
            canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: r * 2, height: r * 2),
                Paint()..color = const Color(0xFFFFD36B).withValues(alpha: 0.9 * tw * a));
            canvas.restore();
            continue;
          default: // huoling and the rest: embers rise
            x = cx + math.sin(seed * 41 + p * tau) * w * 0.55 + (seed * 7 % 1 - 0.5) * w * 0.4;
            y = size.height * (1.0 - p);
            canvas.drawCircle(
                Offset(x, y),
                r,
                Paint()
                  ..color = base.withValues(alpha: 0.75 * a)
                  ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5));
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CharPainter old) =>
      old.t != t ||
      old.img != img ||
      old.ch.id != ch.id ||
      old.layers != layers;
}

/// Home / episode-page / rewards banner. Renders nothing in Classic mode, so
/// the original app is unchanged there. It only adds a card; no original
/// feature is moved or hidden.

/// `#RRGGBB` from the pack manifest, with the cast colour as the fallback.
Color _packColor(String hex) {
  final h = hex.replaceFirst('#', '');
  final v = int.tryParse(h, radix: 16);
  if (v == null || h.length != 6) return const Color(0xFF3B6FD4);
  return Color(0xFF000000 | v);
}

class CharacterBanner extends StatelessWidget {
  const CharacterBanner({
    super.key,
    required this.pose,
    this.title,
    this.message,
    this.height = 150,
    this.margin,
    this.bubbleSlot = false,
  });

  final String pose;
  final String? title;
  final String? message;
  final double height;
  final EdgeInsetsGeometry? margin;

  /// Reserves the card's art column as a poster-bubble landing slot.
  ///
  /// The name, the level and the tagline sit in the left column, and a bubble
  /// centred on the whole card covered the character's name by 13.2dp at 320.
  /// The art column is the right-hand [height] * 0.88 of the card, which is
  /// exactly what the text column leaves free, so a bubble that lands there
  /// covers art and nothing else.
  final bool bubbleSlot;

  /// The card when there is no companion to draw: same geometry, same
  /// reserved art column, the app's own mark in it instead of a character.
  /// Tapping opens the character chooser, because a card with no character
  /// and no action is a dead card.
  Widget _brandBanner(BuildContext context) {
    final l10n = AppLocalizations.of(context) ??
        lookupAppLocalizations(const Locale('en'));
    // The card carries its own palette, never the world accent: the Home CTA
    // is accent red, and a brand card in the same red made two adjacent blocks
    // of one colour, so neither the card nor the action read as itself.
    const brandTop = Color(0xFF1D3A8F);
    const brandBottom = Color(0xFF0C1730);
    final accent2 = AppTheme.sky;
    return GestureDetector(
      onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const CharacterChoiceScreen())),
      child: Container(
        height: height,
        margin: margin ?? const EdgeInsets.fromLTRB(16, 40, 16, 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [brandTop, brandBottom],
          ),
          border: Border.all(color: accent2.withValues(alpha: 0.45)),
          boxShadow: [
            BoxShadow(
                color: brandTop.withValues(alpha: 0.45),
                blurRadius: 18,
                offset: const Offset(0, 6)),
          ],
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            if (bubbleSlot)
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                width: height * 0.88,
                child: BubbleLandingSlot(child: const SizedBox.expand()),
              ),
            Positioned(
              right: 0,
              top: 0,
              bottom: 0,
              width: height * 0.88,
              child: IgnorePointer(
                child: Center(
                  // The mark stands in the art column where a character
                  // would. hero_logo.png carries a black field, so it is
                  // presented as the app's icon tile, the same way the header
                  // draws it, instead of a bare mark on the red card.
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Image.asset('assets/images/app_icon.png',
                        height: height * 0.46,
                        width: height * 0.46,
                        fit: BoxFit.cover),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 16,
              top: 14,
              bottom: 14,
              right: height * 0.88,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FutureBuilder(
                    future: LevelService().current(),
                    builder: (context, snap) {
                      final lv = snap.data?.level;
                      if (lv == null) return const SizedBox.shrink();
                      return Container(
                        margin: const EdgeInsets.only(bottom: 4),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: accent2)),
                        child: Text(zt('${lv}级', 'Lv $lv'),
                            key: const ValueKey('banner-level'),
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w800)),
                      );
                    },
                  ),
                  Text(l10n.appTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final svc = context.watch<CharacterService>();
    final ch = svc.current;
    // The card renders in every state. Three of them used to render nothing
    // (Classic, nothing chosen yet, companion switched off), which meant no
    // reserved art column and so no coin surface on the default Home.
    if (ch == null || svc.isClassic || !HomePrefs.instance.showCompanion.value) {
      return _brandBanner(context);
    }
    // The pack draws the character, so the pack names it. The cast entry is
    // the old roster: its name ("Huo Ling / Phoenix flame") belongs to a
    // drawing the pack replaced, and a label that names a different character
    // from the one on screen is worse than a plain one. With the pack off the
    // cast entry is both the name and the art again, so nothing changes.
    final pack = PackCharacters.active;
    final packAccent = pack == null ? null : _packColor(pack.accent);
    final name = title ?? pack?.name ?? ch.name;
    final tagline = message ?? pack?.tagline ?? ch.tagline;
    final accent = packAccent ?? ch.accent;
    final accent2 =
        packAccent == null ? ch.accent2 : Color.lerp(packAccent, Colors.white, 0.45)!;
    return GestureDetector(
        onTap: () => showOutfitSheet(context),
        child: Container(
          height: height,
          margin: margin ?? const EdgeInsets.fromLTRB(16, 40, 16, 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                accent.withValues(alpha: 0.95),
                Color.lerp(accent, Colors.black, 0.55)!,
              ],
            ),
            border: Border.all(color: accent2.withValues(alpha: 0.55)),
            boxShadow: [
              BoxShadow(
                  color: accent.withValues(alpha: 0.35),
                  blurRadius: 18,
                  offset: const Offset(0, 6)),
            ],
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: SceneBackdrop(charId: ch.id),
                ),
              ),
              if (bubbleSlot)
                Positioned(
                  right: 0,
                  top: 0,
                  bottom: 0,
                  width: height * 0.88,
                  child: BubbleLandingSlot(child: const SizedBox.expand()),
                ),
              Positioned(
                left: 16,
                top: 14,
                bottom: 14,
                right: height * 0.88,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FutureBuilder(
                      future: LevelService().current(),
                      builder: (context, snap) {
                        final lvNow = snap.data?.level;
                        if (lvNow != null && lvNow != svc.level) {
                          WidgetsBinding.instance
                              .addPostFrameCallback((_) => svc.setLevel(lvNow));
                        }
                        return snap.data == null
                          ? const SizedBox.shrink()
                          : Container(
                              margin: const EdgeInsets.only(bottom: 4),
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.45),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: accent2)),
                              child: Text(zt('${snap.data!.level}级', 'Lv ${snap.data!.level}'),
                                  key: const ValueKey('banner-level'),
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800)),
                            );
                      },
                    ),
                    Text(name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text(tagline,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.85),
                            fontSize: 12.5,
                            height: 1.3)),
                  ],
                ),
              ),
              // Level aura: the glow behind the companion grows with the level.
              Positioned(
                right: -height * 0.1,
                bottom: -height * 0.1,
                child: IgnorePointer(
                  child: FutureBuilder(
                    future: LevelService().current(),
                    builder: (context, snap) {
                      final lv = snap.data?.level ?? 1;
                      final k = (lv.clamp(1, 12) / 12.0);
                      final d = height * (1.1 + 0.5 * k);
                      return Container(
                        key: const ValueKey('level-aura'),
                        width: d,
                        height: d,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(colors: [
                            accent2.withValues(alpha: 0.15 + 0.35 * k),
                            accent2.withValues(alpha: 0),
                          ]),
                        ),
                      );
                    },
                  ),
                ),
              ),
              Positioned(
                right: 4,
                bottom: 0,
                child: IgnorePointer(
                  // Welcome motion: the companion steps in from the right on arrival.
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0, end: 1),
                    duration: (MediaQuery.maybeOf(context)?.disableAnimations ?? false)
                        ? Duration.zero
                        : const Duration(milliseconds: 800),
                    curve: Curves.easeOutBack,
                    builder: (_, v, child) => Opacity(
                      opacity: v.clamp(0.0, 1.0),
                      child: Transform.translate(offset: Offset((1 - v) * 60, 0), child: child),
                    ),
                    // Muse's animated pack character when it is switched on;
                    // the drawn cast stays for every other case.
                    child: PackCharacters.enabled
                        ? Padding(
                            padding: const EdgeInsets.only(right: 6, bottom: 4),
                            child: PackCharacterView(
                              key: ValueKey('banner-${pack?.id}'),
                              characterId: pack?.id,
                              moment: PackCharacters.momentForPose(pose),
                              // Size ratio 1.22x the card: the head rises a little above the
                              // card (top margin has room), feet stay on the card bottom.
                              height: height * 1.22,
                              // The still is a 3:2 crop drawn in a 2:3 box, so contain left it an
                              // 80px strip at the bottom of the card. Cover fills the card.
                              stillFit: BoxFit.cover,
                            ),
                          )
                        : _GreetingCharacter(
                            character: ch,
                            pose: pose,
                            assetOverride: svc.poseAsset(ch, pose),
                            height: height * 1.3),
                  ),
                ),
              ),
            ],
          ),
        ));
  }
}

/// The banner companion mouths its greeting line when the card appears,
/// then settles into breathing, blinking and sway.
class _GreetingCharacter extends StatefulWidget {
  const _GreetingCharacter({
    required this.character,
    required this.pose,
    required this.height,
    this.assetOverride,
  });

  final HeroCharacter character;
  final String pose;
  final double height;
  final String? assetOverride;

  @override
  State<_GreetingCharacter> createState() => _GreetingCharacterState();
}

class _GreetingCharacterState extends State<_GreetingCharacter> {
  bool _talking = true;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer(const Duration(milliseconds: 2600), () {
      if (mounted) setState(() => _talking = false);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedCharacter(
        character: widget.character,
        pose: widget.pose,
        assetOverride: widget.assetOverride,
        height: widget.height,
        particles: true,
        talking: _talking,
      );
}

/// Accessory store + equip sheet. Coins are a local stub, no real payment.
Future<void> showOutfitSheet(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) {
      final svc = ctx.watch<CharacterService>();
      final acc = ctx.watch<AccessoryService>();
      final ch = svc.current;
      if (ch == null) return const SizedBox.shrink();
      Widget tile(AccessoryItem it) {
        final owned = acc.owns(ch.id, it.id);
        final on = acc.isEquipped(ch.id, it.id);
        return GestureDetector(
          onTap: () async {
            AudioService.instance?.sfx(on ? 'tap' : 'equip');
            if (on) {
              await acc.unequip(ch.id, it.slot);
            } else if (owned) {
              await acc.equipOwned(ch.id, it);
            } else {
              final ok = await acc.buyAndEquip(ch.id, it);
              if (ok) {
                // A gift for the companion: she reacts.
                CharacterExpression.instance.trigger(CharacterMood.joyful);
              } else if (ctx.mounted) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                    SnackBar(content: Text(zt('金币不足', 'Not enough coins'))));
              }
            }
          },
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              color: Colors.white.withValues(alpha: 0.06),
              border: Border.all(
                  color: on ? ch.accent2 : Colors.white24, width: on ? 2 : 1),
            ),
            child: Column(children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Image.asset(acc.iconFor(ch.id, it.id),
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const SizedBox()),
                ),
              ),
              Text(it.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 11.5)),
              Padding(
                padding: const EdgeInsets.only(bottom: 6, top: 2),
                child: Text(on ? zt('已装备', 'Equipped') : owned ? zt('已拥有', 'Owned') : zt('${it.coins} 金币', '${it.coins} coins'),
                    style: TextStyle(
                        color: on ? ch.accent2 : Colors.white70, fontSize: 11)),
              ),
            ]),
          ),
        );
      }

      return Container(
        height: MediaQuery.of(ctx).size.height * 0.72,
        padding: const EdgeInsets.fromLTRB(12, 16, 12, 24),
        decoration: BoxDecoration(
          color: Color.lerp(ch.accent, Colors.black, 0.88),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(children: [
          Text(zt('${ch.name}的饰品', '${ch.name}\'s accessories'),
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(zt('${acc.coins} 金币', 'Your balance: ${acc.coins} coins'),
              style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.7), fontSize: 12)),
          const SizedBox(height: 10),
          SizedBox(
              height: MediaQuery.of(ctx).size.height * 0.22,
              child: Center(
                  child: AnimatedCharacter(
                      character: ch,
                      height: MediaQuery.of(ctx).size.height * 0.24,
                      particles: false))),
          const SizedBox(height: 8),
          Expanded(
            child: GridView.count(
              crossAxisCount: 3,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 0.85,
              children: [for (final it in acc.catalog) tile(it)],
            ),
          ),
        ]),
      );
    },
  );
}
