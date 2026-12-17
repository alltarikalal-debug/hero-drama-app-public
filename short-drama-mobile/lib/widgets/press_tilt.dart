import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Light 3D tilt with a gold sheen while a finger is on the child. Uses a
/// pointer listener so taps and long presses on the child still work. No
/// effect when [enabled] is false. Cheap: one Transform, no layers.
class PressTilt extends StatefulWidget {
  const PressTilt({super.key, required this.child, this.enabled = true, this.maxAngle = 0.12});
  final Widget child;
  final bool enabled;
  final double maxAngle;
  @override
  State<PressTilt> createState() => _PressTiltState();
}

class _PressTiltState extends State<PressTilt> {
  Offset? _p; // -1..1 from the centre

  void _set(PointerEvent e, Size s) {
    if (!widget.enabled || s.isEmpty) return;
    setState(() => _p = Offset((e.localPosition.dx / s.width) * 2 - 1, (e.localPosition.dy / s.height) * 2 - 1));
  }

  @override
  Widget build(BuildContext context) {
    final p = _p;
    return LayoutBuilder(builder: (context, c) {
      final size = Size(c.maxWidth, c.maxHeight);
      Widget child = widget.child;
      if (p != null) {
        child = Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0012)
            ..rotateX(-p.dy * widget.maxAngle)
            ..rotateY(p.dx * widget.maxAngle),
          child: Stack(fit: StackFit.passthrough, children: [
            child,
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment(-1 + (p.dx + 1) * 1.0, -1),
                      end: Alignment(1 + (p.dx + 1) * 1.0, 1),
                      colors: [
                        Colors.transparent,
                        const Color(0xFFE8C65A).withValues(alpha: 0.18 * (1 - math.min(1, p.distance / 1.5))),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ]),
        );
      }
      return Listener(
        onPointerDown: (e) => _set(e, size),
        onPointerMove: (e) => _set(e, size),
        onPointerUp: (_) => setState(() => _p = null),
        onPointerCancel: (_) => setState(() => _p = null),
        child: child,
      );
    });
  }
}
