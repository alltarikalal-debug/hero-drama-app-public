import 'package:flutter/material.dart';

import '../services/pack_characters.dart';

/// One pack character on screen, animated.
///
/// Only one clip animates at a time: the first view mounted claims the
/// animation, and any other view mounted while it lives draws the static
/// portrait instead. That keeps a low-end phone (Redmi 10C class) decoding a
/// single 240x360 WebP animation rather than several, which is what makes the
/// difference between smooth and stuttering.
class PackCharacterView extends StatefulWidget {
  const PackCharacterView({
    super.key,
    required this.moment,
    this.characterId,
    this.height = 180,
    this.showCaption = false,
    this.alignment = Alignment.bottomCenter,
  });

  final PackMoment moment;
  final String? characterId;
  final double height;
  final bool showCaption;
  final Alignment alignment;

  @override
  State<PackCharacterView> createState() => _PackCharacterViewState();
}

class _PackCharacterViewState extends State<PackCharacterView> {
  static String? _animatingClip;

  String? _clip;
  bool _animating = false;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    final character = PackCharacters.enabled
        ? PackCharacters.byId(widget.characterId ?? PackCharacters.activeId)
        : null;
    if (character == null || !PackCharacters.momentEnabled(widget.moment)) {
      return;
    }
    final clip = character.clip(widget.moment);
    _clip = clip;
    if (_animatingClip == null) {
      _animatingClip = clip;
      _animating = true;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final clip = _clip;
    if (clip == null || _ready) return;
    // Warm the decoder before the first paint so the character never pops in
    // half a second late on a slow device.
    precacheImage(AssetImage(clip), context).then((_) {
      if (mounted) setState(() => _ready = true);
    }).catchError((Object _) {
      if (mounted) setState(() => _ready = true);
    });
  }

  @override
  void dispose() {
    if (_animating && _animatingClip == _clip) _animatingClip = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final clip = _clip;
    if (clip == null) return const SizedBox.shrink();

    final character =
        PackCharacters.byId(widget.characterId ?? PackCharacters.activeId);
    // A second view while another clip is playing draws the still instead of
    // a second animation: same character, no extra decoder.
    final asset = _animating ? clip : character.portrait;
    final height = widget.height;
    // The clips are 240x360, so the box keeps that ratio and the character is
    // never stretched or cropped by whatever space the screen gives it.
    final width = height * 240 / 360;

    final image = Image.asset(
      asset,
      height: height,
      width: width,
      fit: BoxFit.contain,
      alignment: widget.alignment,
      gaplessPlayback: true,
      filterQuality: FilterQuality.low,
      excludeFromSemantics: true,
      errorBuilder: (_, __, ___) => SizedBox(height: height, width: width),
    );

    return Semantics(
      label: character.name,
      image: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedOpacity(
            opacity: _ready ? 1 : 0,
            duration: const Duration(milliseconds: 220),
            child: image,
          ),
          if (widget.showCaption) ...[
            const SizedBox(height: 6),
            Text(
              character.name,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
