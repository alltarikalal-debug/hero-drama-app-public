import '../../l10n/app_localizations.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/character/pack_characters.dart';

import '../../services/character/character_service.dart';
import '../../services/scrapbook_store.dart';
import '../drama/widgets/poster_marks.dart';
import '../character/widgets/character_peek.dart';
import '../../widgets/hero_logo_safe_zone.dart';
import '../../theme/app_theme.dart';
import '../../theme/world_theme.dart';

Color _cw(Color classic, Color world) =>
    WorldTheme.accent == null ? classic : world;

/// Scrapbook: the delivered rice-paper page with its three ink frames, plus
/// the 12-sticker sheet sliced into individual stickers.
///
/// Tap a frame to drop in a memory (a companion pose or a real poster). Pick a
/// sticker in the tray, then tap the page to place it; drag to move, double-tap
/// to remove. Everything is stored on the device.
class ScrapbookScreen extends StatefulWidget {
  const ScrapbookScreen({super.key});

  @override
  State<ScrapbookScreen> createState() => _ScrapbookScreenState();
}

class _ScrapbookScreenState extends State<ScrapbookScreen> {
  /// Frame rectangles as fractions of the page art (measured on
  /// scrapbook_page.webp, 941x1672).
  static const List<Rect> _frames = [
    Rect.fromLTRB(0.128, 0.128, 0.775, 0.345),
    Rect.fromLTRB(0.325, 0.383, 0.895, 0.593),
    Rect.fromLTRB(0.118, 0.638, 0.742, 0.845),
  ];

  static const List<String> _poses = [
    'greeting',
    'celebrate',
    'joyful',
    'surprised',
    'touched',
    'watching',
  ];

  static const List<String> _posters = [
    'p0001.jpg',
    'p0002.jpg',
    'p0003.jpg',
    'p0004.jpg',
    'p0005.jpg',
    'p0006.jpg',
    'p0007.jpg',
    'p0008.jpg',
    'p0009.jpg',
    'p0010.jpg',
    'p0011.jpg',
    'p0012.jpg',
  ];

  final _store = ScrapbookStore();
  final _pageKey = GlobalKey();

  ScrapbookState _state = const ScrapbookState();
  int? _selected;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final s = await _store.load();
    if (!mounted) return;
    setState(() => _state = s);
  }

  Future<void> _save() => _store.save(_state);

  Offset? _fraction(Offset global) {
    final box = _pageKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return null;
    final local = box.globalToLocal(global);
    return Offset(
      (local.dx / box.size.width).clamp(0.02, 0.98),
      (local.dy / box.size.height).clamp(0.02, 0.98),
    );
  }

  void _placeAt(Offset global) {
    final f = _fraction(global);
    final sticker = _selected;
    if (f == null || sticker == null) return;
    setState(() {
      _state = _state.copyWith(stickers: [
        ..._state.stickers,
        StickerPlacement(sticker: sticker, x: f.dx, y: f.dy),
      ]);
    });
    _save();
  }

  Future<void> _pickMemory(int index) async {
    final svc = context.read<CharacterService>();
    final ch = svc.current;
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: _cw(const Color(0xFF1A1206), AppTheme.backgroundDarkBlue),
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text((AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))).scrapbookChooseMemory,
                style: const TextStyle(
                    color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            if (ch != null) ...[
              Align(
                alignment: Alignment.centerLeft,
                child: Text((AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))).scrapbookCompanionPoses,
                    style: const TextStyle(color: Colors.white54, fontSize: 11.5)),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  for (final pose in _poses)
                    Expanded(
                      child: GestureDetector(
                        key: ValueKey('memory-char-$pose'),
                        onTap: () => Navigator.pop(ctx, 'char:$pose'),
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.white24),
                          ),
                          child: Image.asset(ch.asset(pose),
                              height: 52,
                              fit: BoxFit.contain,
                              errorBuilder: (_, __, ___) => const SizedBox(height: 52)),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
            ],
            Align(
              alignment: Alignment.centerLeft,
              child: Text((AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))).scrapbookPosters,
                  style: const TextStyle(color: Colors.white54, fontSize: 11.5)),
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 78,
              child: GridView.count(
                crossAxisCount: 6,
                mainAxisSpacing: 4,
                crossAxisSpacing: 4,
                childAspectRatio: 0.66,
                children: [
                  for (final p in _posters)
                    GestureDetector(
                      key: ValueKey('memory-poster-$p'),
                      onTap: () => Navigator.pop(ctx, 'poster:$p'),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(5),
                        child: Stack(fit: StackFit.expand, children: [
                          Image.asset('assets/posters/$p',
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) =>
                                  const ColoredBox(color: Colors.white12)),
                          const Positioned(
                              left: 3, top: 3, child: PosterLogo(size: 14)),
                        ]),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'none'),
              child: Text((AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))).scrapbookLeaveEmpty),
            ),
          ]),
        ),
      ),
    );
    if (choice == null || !mounted) return;
    final frames = [..._state.frames];
    frames[index] = choice == 'none' ? null : choice;
    setState(() => _state = _state.copyWith(frames: frames));
    _save();
  }

  Widget _frameContent(String? key, double w, double h) {
    if (key == null) {
      // The frame is art: its box is a fixed fraction of the page and cannot
      // grow with the text. At 200% on a 320x568 phone the icon plus a
      // two-line "Tap to add" came to 73.2 dp inside a 60.1 dp frame, and a
      // RenderFlex cut 13 and 14 px off two of the three frames. scaleDown
      // paints the placeholder at the reader's scale whenever it fits - 100%,
      // and zh at 200%, both unchanged - and shrinks it just enough when the
      // frame is smaller than the words, so nothing is clipped and no word is
      // broken mid-word.
      return Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.add_photo_alternate_outlined,
                size: h * 0.22, color: const Color(0xFF6B4B22).withValues(alpha: 0.65)),
            const SizedBox(height: 2),
            Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).scrapbookTapToAdd,
                style: TextStyle(
                    color: const Color(0xFF6B4B22).withValues(alpha: 0.7), fontSize: 10)),
          ]),
        ),
      );
    }
    if (key.startsWith('poster:')) {
      // A poster on the page is still a poster: it carries the HERO DRAMA mark
      // in the corner, the same bare overlay the poster cards use. Size scales
      // with the frame so a small frame gets a small mark, not a 34dp one.
      final logo = (w * 0.2).clamp(16.0, 34.0);
      return Stack(fit: StackFit.expand, children: [
        Image.asset('assets/posters/${key.substring(7)}',
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const SizedBox.shrink()),
        Positioned(left: w * 0.06, top: w * 0.06, child: PosterLogo(size: logo)),
      ]);
    }
    final pose = key.startsWith('char:') ? key.substring(5) : 'greeting';
    final ch = context.watch<CharacterService>().current;
    if (ch == null) return const SizedBox.shrink();
    // A frame is a photo: crop the figure to its head and torso so it fills
    // the wide ink frame instead of shrinking to a sliver.
    return Image.asset(
      PackCharacters.byIdOrNull(ch.id) != null ? ch.avatarAsset : ch.asset(pose),
      key: ValueKey('frame-memory-$pose'),
      fit: BoxFit.cover,
      alignment: Alignment.topCenter,
      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    return Scaffold(
      key: const ValueKey('scrapbook-screen'),
      backgroundColor: _cw(const Color(0xFF20160B), AppTheme.surfaceDarkBlue),
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: EdgeInsets.fromLTRB(width * 0.03, 2, width * 0.04, 0),
            child: Row(children: [
              const SmartBackButton(color: Colors.white),
              const SizedBox(width: 2),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).profileScrapbook,
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w900)),
                  Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).scrapbookTitle,
                      style: TextStyle(color: Colors.white54, fontSize: 11)),
                ]),
              ),
              const HeroLogoSafeZone(height: 32),
            ]),
          ),
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: 941 / 1672,
                child: LayoutBuilder(builder: (context, c) {
                  final w = c.maxWidth, h = c.maxHeight;
                  return GestureDetector(
                    key: _pageKey,
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (d) => _placeAt(d.globalPosition),
                    child: Semantics(
                      // What the tap does, not what the box is.
                      label: (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).a11yScrapbookPage,
                      container: true,
                      child: Stack(children: [
                      Positioned.fill(
                        child: Image.asset('assets/art/scrapbook_page.webp',
                            key: const ValueKey('scrapbook-page'),
                            fit: BoxFit.fill,
                            errorBuilder: (_, __, ___) =>
                                const ColoredBox(color: Color(0xFFE8D7B4))),
                      ),
                      for (var i = 0; i < _frames.length; i++)
                        Positioned(
                          left: _frames[i].left * w,
                          top: _frames[i].top * h,
                          width: _frames[i].width * w,
                          height: _frames[i].height * h,
                          child: GestureDetector(
                            key: ValueKey('scrapbook-frame-$i'),
                            onTapUp: (d) {
                              if (_selected != null) {
                                _placeAt(d.globalPosition);
                              } else {
                                _pickMemory(i);
                              }
                            },
                            child: ClipRect(
                              child: _frameContent(_state.frames[i],
                                  _frames[i].width * w, _frames[i].height * h),
                            ),
                          ),
                        ),
                      for (var i = 0; i < _state.stickers.length; i++)
                        _placed(i, w, h),
                    ])),
                  );
                }),
              ),
            ),
          ),
          _tray(width),
        ]),
      ),
    );
  }

  Widget _placed(int index, double w, double h) {
    final p = _state.stickers[index];
    final size = w * 0.17 * p.scale;
    return Positioned(
      left: p.x * w - size / 2,
      top: p.y * h - size / 2,
      width: size,
      height: size,
      child: Semantics(
        button: true,
        label: (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).a11yPlacedSticker(index + 1),
        child: GestureDetector(
        key: ValueKey('placed-sticker-$index'),
        onTap: () => setState(() => _selected = p.sticker),
        onDoubleTap: () {
          final list = [..._state.stickers]..removeAt(index);
          setState(() => _state = _state.copyWith(stickers: list));
          _save();
        },
        onPanUpdate: (d) {
          final dx = d.delta.dx / w, dy = d.delta.dy / h;
          final list = [..._state.stickers];
          list[index] = p.copyWith(
            x: (p.x + dx).clamp(0.02, 0.98),
            y: (p.y + dy).clamp(0.02, 0.98),
          );
          setState(() => _state = _state.copyWith(stickers: list));
        },
        onPanEnd: (_) => _save(),
        // A placement lands with a 150 ms scale-in, so the tap has a visible
        // result at the point of the tap rather than a sticker appearing
        // between frames. Keyed by index so an existing sticker does not
        // re-animate when another is added or moved.
        child: TweenAnimationBuilder<double>(
          key: ValueKey('placed-in-$index'),
          tween: Tween<double>(begin: 0.55, end: 1.0),
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOut,
          builder: (context, scale, child) =>
              Transform.scale(scale: scale, child: child),
          child: Image.asset(ScrapbookStore.stickerAsset(p.sticker),
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const SizedBox.shrink()),
        ),
        ),
      ),
    );
  }

  Widget _tray(double width) {
    return Container(
      height: 104,
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
      decoration: BoxDecoration(
        color: _cw(const Color(0xFF171008), AppTheme.backgroundDarkBlue),
        border: Border(top: BorderSide(color: Color(0x33FFFFFF))),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(
            child: Text(
              _selected == null ? (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).scrapbookPickSticker : (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).scrapbookTapToPlace,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              // Body size at normal contrast. It already changed its words on
              // selection; at 10.5 px grey nobody saw it change.
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w600),
            ),
          ),
          if (_state.stickers.isNotEmpty)
            GestureDetector(
              onTap: () {
                setState(() => _state = _state.copyWith(stickers: const []));
                _save();
              },
              child: Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).scrapbookClearStickers,
                  style: TextStyle(color: Color(0xFFE8C65A), fontSize: 10.5)),
            ),
        ]),
        const SizedBox(height: 4),
        Expanded(
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: ScrapbookStore.stickerCount,
            separatorBuilder: (_, __) => const SizedBox(width: 6),
            itemBuilder: (context, i) {
              final on = _selected == i;
              return Semantics(
                button: true,
                selected: on,
                label: (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).a11yAddSticker(i + 1),
                child: GestureDetector(
                key: ValueKey('sticker-tray-$i'),
                onTap: () => setState(() => _selected = on ? null : i),
                child: Container(
                  width: 52,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    color: on ? const Color(0x33E8C65A) : Colors.white.withValues(alpha: 0.04),
                    // 3 dp and a scaled sticker, not a 1 dp border difference:
                    // the owner tapped these and read the screen as dead, so
                    // the selection is a shape change a person who is not
                    // looking for it still sees, with a check badge on top.
                    border: Border.all(
                        color: on ? const Color(0xFFE8C65A) : Colors.white12,
                        width: on ? 3 : 1),
                  ),
                  child: Stack(children: [
                    Positioned.fill(
                      child: Transform.scale(
                        scale: on ? 1.06 : 1.0,
                        child: Image.asset(ScrapbookStore.stickerAsset(i),
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) =>
                                const SizedBox.shrink()),
                      ),
                    ),
                    if (on)
                      Positioned(
                        top: 0,
                        right: 0,
                        child: Container(
                          width: 15,
                          height: 15,
                          decoration: const BoxDecoration(
                              color: Color(0xFFE8C65A), shape: BoxShape.circle),
                          child: const Icon(Icons.check_rounded,
                              size: 11, color: Color(0xFF20160B)),
                        ),
                      ),
                  ]),
                ),
                ),
              );
            },
          ),
        ),
      ]),
    );
  }
}
