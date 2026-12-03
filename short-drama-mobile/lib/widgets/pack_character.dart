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

  /// Where the view is in its fallback chain: the moment's clip, then the
  /// greeting clip, then the still portrait. A missing clip file must never
  /// leave a hole on screen - only thunder_greeting is accepted so far, so the
  /// other moments have to degrade instead of vanishing.
  int _fallback = 0;
  late final List<String> _chain = _buildChain();

  List<String> _buildChain() {
    final character = PackCharacters.enabled
        ? PackCharacters.byId(widget.characterId ?? PackCharacters.activeId)
        : null;
    if (character == null) return const [];
    return character.fallbackChain(widget.moment);
  }

  int _retries = 0;

  void _advanceFallback() {
    if (!mounted || _fallback >= _chain.length - 1) return;
    // Log which clip failed so a QA run on a real phone can name it.
    debugPrint('PackCharacterView: clip failed id='
        '${widget.characterId ?? PackCharacters.activeId} '
        'clip=${_chain[_fallback]}');
    // Show the fallback straight away: _ready is only re-armed by
    // didChangeDependencies, which does not run again here, so resetting it
    // to false left the figure invisible for good (opacity 0) whenever a clip
    // failed to decode. The card must never sit empty.
    setState(() {
      _fallback++;
      _ready = true;
    });
    _scheduleRetry();
  }

  /// A transient decode failure (memory pressure on a low-end phone) should
  /// still end with the real animation: retry the moment's clip a couple of
  /// times in the background and swap it in when it decodes.
  void _scheduleRetry() {
    final clip = _clip;
    if (clip == null || _retries >= 2) return;
    _retries++;
    Future<void>.delayed(Duration(seconds: 2 * _retries), () async {
      if (!mounted || _fallback == 0) return;
      try {
        await AssetImage(clip).evict();
        await precacheImage(AssetImage(clip), context);
        if (mounted) setState(() => _fallback = 0);
      } catch (_) {
        if (mounted) _scheduleRetry();
      }
    });
  }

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
      // Missing art falls back rather than leaving the slot empty.
      if (mounted) _advanceFallback();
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
    final asset = _fallback > 0
        ? _chain[_fallback]
        : (_animating ? clip : character.portrait);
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
      errorBuilder: (_, __, ___) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _advanceFallback());
        return SizedBox(height: height, width: width);
      },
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
