import 'package:flutter/material.dart';

import '../../../services/character/pack_bust.dart';
import '../../../services/character/pack_characters.dart';
import 'alive_still.dart';
import 'pack_accessories.dart';
import 'smooth_clip_player.dart';

/// Set PACK_CHARACTER_LOG=true (dart-define) to have every PackCharacterView
/// say what it resolved - which asset, clip or still, and whether the image
/// errored into the fallback chain. Off by default; it is the hook a CI
/// scenario reads to prove the companion is animating rather than still.
/// Defaults to the dart-define; tests flip it directly.
bool packCharacterLogEnabled = const bool.fromEnvironment('PACK_CHARACTER_LOG');

/// Where the lines go. Null means debugPrint; a test can point it at a list
/// without touching debugPrint, which the test framework checks is untouched.
void Function(String line)? packCharacterLogSink;

void _packLog(String message) {
  if (!packCharacterLogEnabled) return;
  final line = 'PACKCHAR $message';
  final sink = packCharacterLogSink;
  if (sink != null) {
    sink(line);
  } else {
    debugPrint(line);
  }
}

/// Tells the pack characters inside a tab whether that tab is the one on
/// screen. The shell keeps every tab mounted (IndexedStack), so without this a
/// figure on a tab nobody is looking at can hold the single animation slot and
/// leave the visible one frozen.
class PackTabVisibility extends InheritedWidget {
  const PackTabVisibility(
      {super.key, required this.visible, required super.child});

  final bool visible;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PackTabVisibility>()?.visible ??
      true;

  @override
  bool updateShouldNotify(PackTabVisibility old) => old.visible != visible;
}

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
    this.priority = false,
    this.stillFit,
    this.parallelAnimation = false,
    this.accessories = true,
  });

  /// A view that must be the one animating (the centred card of a chooser).
  /// It takes the single animation slot from whichever view held it.
  final bool priority;

  /// How the still portrait fills the box when this view is not animating.
  /// The portrait is a wide head-and-shoulders crop, so [BoxFit.contain]
  /// leaves it tiny at the bottom of a tall card; a chooser passes
  /// [BoxFit.cover] so the still fills the card.
  final BoxFit? stillFit;

  /// Animate even when another view already holds the single animation slot.
  /// The duel stage shows two fighters that must both play their idle art; the
  /// second one used to fall back to the still portrait, which is a wide
  /// head-and-shoulders crop drawn in a tall box (cropped face, hard fringe).
  final bool parallelAnimation;

  final PackMoment moment;
  final String? characterId;

  /// Draw what the user equipped on this character. False when the caller
  /// wants the body alone.
  final bool accessories;
  final double height;
  final bool showCaption;
  final Alignment alignment;

  @override
  State<PackCharacterView> createState() => _PackCharacterViewState();
}

class _PackCharacterViewState extends State<PackCharacterView> {
  // Everything that can be alive at once, and which of them can hold the slot
  // (enumerated at head 44e6ae8 + the slot fix). Tabs are 0 Discover/Home,
  // 1 Shorts, 2 Rewards, 3 My List, 4 Profile, 5 Games; every tab stays
  // mounted in the shell's IndexedStack, which is why visibility is what
  // decides the slot and not mount order.
  //
  //  - character_companion.dart:99  AnimatedCharacter -> PackCharacterView when
  //    the pack is on. Mounts: world_entry.dart:83 and :219, world_picker.dart:45,
  //    watchparty_lobby_screen.dart:242, weather_layer.dart:570.
  //  - character_companion.dart:838 CharacterBanner's figure. Mounts:
  //    discover_content.dart:137 (tab 0) and rewards_content.dart:118 (tab 2),
  //    so two banners are alive on any screen.
  //  - character_peek.dart:147      the peek (priority: it is only mounted
  //    while it is on screen, and hands the slot back on dispose).
  //  - discover_content.dart:463    the empty-shelf sad moment, tab 0.
  //  - progress_screen.dart:291     progress screen (a route, always visible).
  //  - taste_quiz.dart:95           the quiz figure, priority (a route).
  //  - character_choice_screen.dart:423 the chooser's centred card, priority.
  //  - arena_duel_stage.dart:300    both fighters, parallelAnimation: true.
  //  - weather_layer.dart:570       app-wide while a weather event runs; it now
  //    animates in parallel instead of competing, so it cannot freeze a
  //    companion on the visible tab.
  //  - qa_placements.dart:87 and qa_characters.dart:67 are QA only and never in
  //    a shipping build.
  //
  // The one view allowed to animate. Others draw the still portrait.
  static Object? _owner;

  /// The view that asked for the slot while someone else held it. When the
  /// holder goes away the slot goes to the resident rather than to whoever
  /// happens to hear about it first, so an always-mounted figure (the Home
  /// companion card) takes its animation back when a transient one (the peek)
  /// has finished.
  static _PackCharacterViewState? _resident;

  static final ValueNotifier<int> _claims = ValueNotifier<int>(0);

  static void _bump() {
    WidgetsBinding.instance.addPostFrameCallback((_) => _claims.value++);
  }

  String? _clip;
  bool _animating = false;
  bool _ready = false;

  /// Where the view is in its fallback chain: the moment's clip, then the
  /// still portrait. A missing clip file must never leave a hole on screen.
  int _fallback = 0;
  late List<String> _chain = _buildChain();

  List<String> _buildChain() {
    final character = PackCharacters.enabled
        ? PackCharacters.byId(widget.characterId ?? PackCharacters.activeId)
        : null;
    if (character == null) return const [];
    // The clip when this moment has one, then the still bust (240x240 PNG with
    // real alpha), then the pack's own portrait. A character with no clip at
    // all lands on the bust, which is the art Muse can actually produce.
    final stills = PackBust.enabled
        ? PackBust.fallbackChain(character.id, widget.moment.name)
        : <String>[character.still];
    return <String>[
      if (PackCharacters.momentEnabled(widget.moment))
        character.clip(widget.moment),
      ...stills,
    ];
  }

  int _retries = 0;

  /// Whether this view's tab is the one on screen. A hidden view never holds
  /// the animation slot, however early it mounted.
  bool _visible = true;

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
        if (!mounted) return;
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
    _applySlot(tookOwnership: widget.priority);
    // A view allowed to animate beside the slot holder does so from the start;
    // otherwise it draws the still portrait.
    if (widget.parallelAnimation) _animating = true;
    _claims.addListener(_onClaims);
  }

  /// The slot rule. The visible figure animates; a figure on a hidden tab
  /// never holds the slot and gives it up the moment its tab goes away. A
  /// priority view (the chooser's centred card, the quiz figure, the peek while
  /// it is up) takes the slot outright, and hands it back to the resident when
  /// it disposes.
  void _applySlot({bool tookOwnership = false}) {
    if (_clip == null) return;
    if (!_visible) {
      if (_owner == this) {
        _owner = null;
        _animating = false;
        final next = _resident;
        _resident = null;
        _owner = (next != null && next.mounted && next._visible) ? next : null;
        if (_owner == null) {
          // Nobody is waiting: the next visible mount takes it.
          _animating = false;
        }
        if (mounted) setState(() {});
        _bump();
      } else if (_resident == this) {
        _resident = null;
      }
      return;
    }
    if (_owner == null || widget.priority) {
      _owner = this;
      _animating = true;
      _resident = null;
      if (tookOwnership) _bump();
      if (mounted) setState(() {});
    } else if (_owner != this) {
      // Someone else animates. Ask for the slot for when they are done: this is
      // what makes the rule about who is visible rather than who mounted first.
      _resident = this;
    }
  }

  void _onClaims() {
    if (!mounted || _clip == null) return;
    // The owner left and nobody holds the slot: take it.
    if (_owner == null) {
      _owner = this;
      if (_resident == this) _resident = null;
    }
    final now = widget.parallelAnimation || _owner == this;
    if (now != _animating) setState(() => _animating = now);
  }

  /// Re-derives the clip after the widget is handed a different character or
  /// moment. Both used to be read only in initState, so a view whose moment
  /// changed kept playing the old clip - live in the Arena peek (moment comes
  /// from widget.pose) and in the companion banner.
  void _resetClip() {
    _fallback = 0;
    _retries = 0;
    _ready = false;
    _chain = _buildChain();
    final character = PackCharacters.enabled
        ? PackCharacters.byId(widget.characterId ?? PackCharacters.activeId)
        : null;
    _clip = (character == null || !PackCharacters.momentEnabled(widget.moment))
        ? null
        : character.clip(widget.moment);
    final clip = _clip;
    if (clip == null) return;
    precacheImage(AssetImage(clip), context).then((_) {
      if (mounted) setState(() => _ready = true);
    }).catchError((Object _) {
      if (mounted) _advanceFallback();
    });
  }

  @override
  void didUpdateWidget(PackCharacterView old) {
    super.didUpdateWidget(old);
    if (widget.characterId != old.characterId || widget.moment != old.moment) {
      _resetClip();
    }
    if (widget.priority && !old.priority && _clip != null && _owner != this) {
      _owner = this;
      _animating = true;
      _bump();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = PackTabVisibility.of(context);
    if (visible != _visible) {
      _visible = visible;
      _applySlot();
    }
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
    _claims.removeListener(_onClaims);
    if (_resident == this) _resident = null;
    if (_owner == this) {
      // Hand the slot to the figure that was waiting for it, not to whoever
      // reacts first: a transient view (the peek) must give the animation back
      // to the resident card it took it from.
      final next = _resident;
      _resident = null;
      _owner = (next != null && next.mounted) ? next : null;
      _bump();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final clip = _clip;
    final character = PackCharacters.enabled
        ? PackCharacters.byId(widget.characterId ?? PackCharacters.activeId)
        : null;
    // No pack, no character: the banner draws the app's own mark instead.
    // With a character but no clip for this moment, the still is the honest
    // answer: an empty art column is a hole in the card.
    if (character == null) return const SizedBox.shrink();
    // A second view while another clip is playing draws the still instead of
    // a second animation: same character, no extra decoder.
    final asset = _fallback == 0 && clip != null
        ? (_animating ? clip : character.still)
        : _chain[_fallback < _chain.length ? _fallback : _chain.length - 1];
    final height = widget.height;
    // The clips are 240x360, so the box keeps that ratio and the character is
    // never stretched or cropped by whatever space the screen gives it.
    final width = height * 240 / 360;

    final isStill = asset == character.still;
    // No clip, or a clip that would not decode: the card shows a still. Muse
    // cannot render video in its environment, so this is the normal case for a
    // character that has art but no animation, and a still that never moves
    // reads as a picture of the character rather than the character. The clip
    // path is untouched: a clip that plays is drawn exactly as it was.
    final drawnStill = asset != clip;
    _packLog('resolve id=${character.id} moment=${widget.moment.name} '
        'visible=$_visible '
        'asset=$asset still=$isStill animating=$_animating '
        'fallback=$_fallback owner=${_owner == this}');
    final image = Image.asset(
      asset,
      height: height,
      width: width,
      fit: isStill ? (widget.stillFit ?? BoxFit.contain) : BoxFit.contain,
      alignment: widget.alignment,
      gaplessPlayback: true,
      // low shimmered on the alpha edges at avatar size.
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: true,
      // Until the animated clip has decoded its first frame (slow on a low-end
      // phone or an emulator) draw the still portrait, so the card is never
      // an empty spotlight.
      frameBuilder: (context, child, frame, wasSync) {
        if (frame != null || isStill) return child;
        return Image.asset(
          character.still,
          height: height,
          width: width,
          fit: widget.stillFit ?? BoxFit.contain,
          alignment: widget.alignment,
          filterQuality: FilterQuality.medium,
          excludeFromSemantics: true,
          errorBuilder: (_, __, ___) => SizedBox(height: height, width: width),
        );
      },
      errorBuilder: (_, __, ___) {
        _packLog('image-error id=${character.id} asset=$asset '
            'fallback=$_fallback - advancing the chain');
        WidgetsBinding.instance.addPostFrameCallback((_) => _advanceFallback());
        return SizedBox(height: height, width: width);
      },
    );

    // A clip that plays is drawn by SmoothClipPlayer, which cross-fades
    // between consecutive frames: twelve frames at 8 fps cut together read as
    // stop-motion, and there is no more art coming.
    final Widget figure = (clip != null && _fallback == 0 && _animating)
        ? SmoothClipPlayer(
            asset: clip,
            height: height,
            width: width,
            alignment: widget.alignment,
            placeholder: Image.asset(
              character.still,
              height: height,
              width: width,
              fit: widget.stillFit ?? BoxFit.contain,
              alignment: widget.alignment,
              filterQuality: FilterQuality.medium,
              excludeFromSemantics: true,
            ),
            onFailed: _advanceFallback,
          )
        : image;

    // What the user equipped, over the body. The pack path used to return the
    // figure alone, so with the shipped default (pack on) an owned crown was
    // drawn on no screen at all - see PackAccessoryLayers.
    final Widget dressed = PackAccessoryLayers(
      characterId: character.id,
      width: width,
      height: height,
      enabled: widget.accessories,
      child: figure,
    );

    // A still is drawn alive: three weighted layers on one controller, so a
    // character with art and no clip breathes instead of sitting as a picture.
    // The accessories ride inside that breathing, so a piece stays on the body.
    final Widget drawn = drawnStill
        ? AliveStill(
            accent: _accentOf(character),
            seed: character.id.hashCode & 0xff,
            child: dressed,
          )
        : dressed;

    return Semantics(
      label: character.name,
      image: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          drawn,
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

/// The pack manifest's accent, with the default when it is missing or short.
Color _accentOf(PackCharacter c) {
  final h = c.accent.replaceFirst('#', '');
  final v = int.tryParse(h, radix: 16);
  if (v == null || h.length != 6) return const Color(0xFF9FC4FF);
  return Color(0xFF000000 | v);
}
