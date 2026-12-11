import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../services/accessory_service.dart';

/// What the user equipped, drawn over a pack character.
///
/// The pack path returned [PackCharacterView] for every character with pack art
/// and stopped there. `equippedItems`, `assetFor` and `isFull` were read only
/// by the legacy canvas painter, so with the shipped default config (pack on)
/// nothing the user bought was ever drawn - not on the companion, not in the
/// shop sheet's preview, which goes through the same widget. This is that layer
/// for the pack path, with the same art and the same anchors:
///
///  - `_full` items are 1024x1536 art aligned to the 240x360 body, so they are
///    drawn over the body's own box and need no anchor.
///  - every other item is a small piece placed by the per-character anchor:
///    x and y are fractions of the body box, h is a fraction of its height.
///    The art's own aspect comes from the asset, so a piece is never stretched.
///
/// Layer order is the catalog's z, with back and hand items behind the body -
/// the same rule the painter uses. With nothing equipped this draws exactly
/// [child] and nothing else.
///
/// The anchors describe the full-body frame. Every asset this view normally
/// draws is that frame (the clip, and the 240x360 still taken from its first
/// frame). The one exception is the bust fallback, a head-and-shoulders crop:
/// on it a piece sits where the body frame would put it, which is high.
class PackAccessoryLayers extends StatefulWidget {
  const PackAccessoryLayers({
    super.key,
    required this.characterId,
    required this.width,
    required this.height,
    required this.child,
    this.enabled = true,
  });

  final String characterId;

  /// False when the caller draws the body alone (the watch-party lobby asks
  /// for exactly that through [AnimatedCharacter.accessories]).
  final bool enabled;

  /// The body box. Accessories are placed against this, not the screen.
  final double width;
  final double height;

  final Widget child;

  @override
  State<PackAccessoryLayers> createState() => _PackAccessoryLayersState();
}

class _PackAccessoryLayersState extends State<PackAccessoryLayers> {
  AccessoryService? _service;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    AccessoryService? service;
    try {
      service = Provider.of<AccessoryService>(context);
    } catch (_) {
      // No service above this view: draw the body and nothing else, which is
      // what this view did before there was a layer at all.
    }
    if (!identical(service, _service)) {
      _service?.removeListener(_onServiceChanged);
      _service = service;
      _service?.addListener(_onServiceChanged);
    }
  }

  void _onServiceChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _service?.removeListener(_onServiceChanged);
    super.dispose();
  }

  Widget _piece(AccessoryService service, AccessoryItem item) {
    final asset = service.assetFor(widget.characterId, item.id);
    if (service.isFull(item.id)) {
      return Positioned.fill(
        child: Image.asset(
          asset,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.medium,
          excludeFromSemantics: true,
          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
        ),
      );
    }
    final anchor = service.anchor(widget.characterId, item.id);
    final pieceHeight = anchor.h * widget.height;
    return Positioned(
      left: 0,
      right: 0,
      top: anchor.y * widget.height - pieceHeight / 2,
      height: pieceHeight,
      child: Transform.translate(
        offset: Offset((anchor.x - 0.5) * widget.width, 0),
        child: Center(
          child: Image.asset(
            asset,
            height: pieceHeight,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
            excludeFromSemantics: true,
            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final service = _service;
    if (!widget.enabled || service == null) return widget.child;
    final items = service.equippedItems(widget.characterId);
    if (items.isEmpty) return widget.child;
    final behind = <Widget>[];
    final front = <Widget>[];
    for (final item in items) {
      (item.behind ? behind : front).add(_piece(service, item));
    }
    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: Stack(
        // A crown can sit above the top of the box while the body fills it.
        clipBehavior: Clip.none,
        alignment: Alignment.bottomCenter,
        children: [...behind, widget.child, ...front],
      ),
    );
  }
}
