import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../services/character_service.dart';

final Map<String, Future<ui.Image>> _imgCache = {};

Future<ui.Image> _loadImage(String asset) {
  return _imgCache.putIfAbsent(asset, () async {
    final data = await rootBundle.load(asset);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    return frame.image;
  });
}

/// Free in-app idle animation for a transparent character PNG:
/// breathing, float, strip-warp hair/cloth sway, glow pulse and embers.
/// Pure Flutter canvas, no paid services. Never place this over the player.
class AnimatedCharacter extends StatefulWidget {
  const AnimatedCharacter({
    super.key,
    required this.character,
    this.pose = 'greeting',
    this.height = 260,
    this.glow = true,
    this.particles = true,
    this.assetOverride,
  });

  final String? assetOverride;
  final HeroCharacter character;
  final String pose;
  final double height;
  final bool glow;
  final bool particles;

  @override
  State<AnimatedCharacter> createState() => _AnimatedCharacterState();
}

class _AnimatedCharacterState extends State<AnimatedCharacter>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  ui.Image? _img;
  String? _loadedAsset;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(seconds: 8))
      ..repeat();
    _load();
  }

  @override
  void didUpdateWidget(covariant AnimatedCharacter old) {
    super.didUpdateWidget(old);
    if (old.character.id != widget.character.id ||
        old.pose != widget.pose ||
        old.assetOverride != widget.assetOverride) {
      _load();
    }
  }

  Future<void> _load() async {
    final asset = widget.assetOverride ?? widget.character.asset(widget.pose);
    try {
      final img = await _loadImage(asset);
      if (!mounted) return;
      setState(() {
        _img = img;
        _loadedAsset = asset;
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final img = _img;
    if (img == null || _loadedAsset == null) {
      return SizedBox(height: widget.height, width: widget.height * 0.68);
    }
    final aspect = img.width / img.height;
    final w = widget.height * aspect;
    return RepaintBoundary(
      child: SizedBox(
        width: w * 1.25,
        height: widget.height,
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, __) => CustomPaint(
            painter: _CharPainter(
              img,
              _c.value,
              widget.character,
              widget.glow,
              widget.particles,
            ),
          ),
        ),
      ),
    );
  }
}

class _CharPainter extends CustomPainter {
  _CharPainter(this.img, this.t, this.ch, this.glow, this.particles);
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
    final breathe = 1 + math.sin(t * tau * 2.0) * 0.012;
    canvas.save();
    final footY = size.height - (size.height - h) / 2 + float;
    canvas.translate(cx, footY);
    canvas.scale(breathe, breathe);

    const strips = 40;
    final srcH = img.height / strips;
    final dstH = h / strips;
    final paint = Paint()..filterQuality = FilterQuality.medium;
    for (var i = 0; i < strips; i++) {
      final y = i / strips; // 0 top .. 1 bottom
      // Hair/cloth sway: bigger toward the bottom hem and a little at top.
      final amp = (0.15 + 0.85 * y * y) * w * 0.012 + (1 - y) * w * 0.003;
      final dx = math.sin(t * tau * 2 + y * 3.2) * amp;
      final src = Rect.fromLTWH(0, i * srcH, img.width.toDouble(), srcH + 1);
      final dst = Rect.fromLTWH(-w / 2 + dx, -h + i * dstH, w, dstH + 0.8);
      canvas.drawImageRect(img, src, dst, paint);
    }
    canvas.restore();

    if (particles) {
      for (var i = 0; i < 14; i++) {
        final seed = i * 0.6180339;
        final p = (t * 1.0 + seed) % 1.0; // loops once per 8 s
        final x = cx +
            math.sin(seed * 41 + p * tau) * w * 0.55 +
            (seed * 7 % 1 - 0.5) * w * 0.4;
        final y = size.height * (1.0 - p);
        final a = math.sin(p * math.pi).clamp(0.0, 1.0);
        final r = 1.2 + (i % 3) * 0.9;
        canvas.drawCircle(
            Offset(x, y),
            r,
            Paint()
              ..color = (i.isEven ? ch.accent2 : ch.accent)
                  .withValues(alpha: 0.75 * a)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CharPainter old) =>
      old.t != t || old.img != img || old.ch.id != ch.id;
}

/// Home / episode-page / rewards banner. Renders nothing in Classic mode, so
/// the original app is unchanged there. It only adds a card; no original
/// feature is moved or hidden.
class CharacterBanner extends StatelessWidget {
  const CharacterBanner({
    super.key,
    required this.pose,
    this.title,
    this.message,
    this.height = 150,
    this.margin,
  });

  final String pose;
  final String? title;
  final String? message;
  final double height;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    final svc = context.watch<CharacterService>();
    final ch = svc.current;
    if (ch == null || svc.isClassic) return const SizedBox.shrink();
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
                ch.accent.withValues(alpha: 0.95),
                Color.lerp(ch.accent, Colors.black, 0.55)!,
              ],
            ),
            border: Border.all(color: ch.accent2.withValues(alpha: 0.55)),
            boxShadow: [
              BoxShadow(
                  color: ch.accent.withValues(alpha: 0.35),
                  blurRadius: 18,
                  offset: const Offset(0, 6)),
            ],
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 16,
                top: 14,
                bottom: 14,
                right: height * 0.78,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title ?? ch.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text(message ?? ch.tagline,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.85),
                            fontSize: 12.5,
                            height: 1.3)),
                  ],
                ),
              ),
              Positioned(
                right: 4,
                bottom: 0,
                child: IgnorePointer(
                  child: AnimatedCharacter(
                      character: ch,
                      pose: pose,
                      assetOverride: svc.poseAsset(ch, pose),
                      height: height * 1.3,
                      particles: true),
                ),
              ),
            ],
          ),
        ));
  }
}

/// Outfit picker. Outfits unlock by number of days the app was opened
/// (local, free): outfit 1 on day 3, outfit 2 on day 7.
Future<void> showOutfitSheet(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      final svc = ctx.watch<CharacterService>();
      final ch = svc.current;
      if (ch == null) return const SizedBox.shrink();
      final eq = svc.equipped(ch.id);
      Widget tile(int idx, String? key, String label) {
        final unlocked = idx < 0 || svc.outfitUnlocked(idx);
        final selected = eq == key;
        final asset = key == null ? ch.asset('greeting') : ch.outfitAsset(key);
        return Expanded(
          child: GestureDetector(
            onTap: unlocked ? () => svc.equip(ch.id, key) : null,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 5),
              height: 190,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                color: Colors.white.withValues(alpha: 0.06),
                border: Border.all(
                    color: selected ? ch.accent2 : Colors.white24,
                    width: selected ? 2 : 1),
              ),
              child: Column(children: [
                Expanded(
                  child: Stack(alignment: Alignment.center, children: [
                    Padding(
                      padding: const EdgeInsets.all(6),
                      child: Opacity(
                        opacity: unlocked ? 1 : 0.35,
                        child: Image.asset(asset, fit: BoxFit.contain),
                      ),
                    ),
                    if (!unlocked)
                      const Icon(Icons.lock_rounded,
                          color: Colors.white70, size: 28),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                  child: Text(
                      unlocked
                          ? label
                          : 'Day ${CharacterService.unlockDays[idx]}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          color: Colors.white, fontSize: 12, height: 1.2)),
                ),
              ]),
            ),
          ),
        );
      }

      return Container(
        padding: const EdgeInsets.fromLTRB(12, 16, 12, 24),
        decoration: BoxDecoration(
          color: Color.lerp(ch.accent, Colors.black, 0.88),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('${ch.name} outfits',
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(
              'New outfits unlock as you keep coming back (day ${svc.openDays})',
              style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.7), fontSize: 12)),
          const SizedBox(height: 12),
          Row(children: [
            tile(-1, null, 'Classic look'),
            tile(0, ch.outfits[0].$1, ch.outfits[0].$2),
            tile(1, ch.outfits[1].$1, ch.outfits[1].$2),
          ]),
        ]),
      );
    },
  );
}
