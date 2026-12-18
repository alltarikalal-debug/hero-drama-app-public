import 'package:flutter/material.dart';

/// The Hall of Fame gold frame, assembled from the nine pieces in
/// assets/arena (four corners, two repeating edges) around [child].
class HofFrame extends StatelessWidget {
  const HofFrame({super.key, required this.child, this.corner = 34});
  final Widget child;
  final double corner;

  @override
  Widget build(BuildContext context) {
    const a = 'assets/arena/';
    final edge = corner * 0.25;
    Widget img(String f, {double? w, double? h, ImageRepeat r = ImageRepeat.noRepeat}) =>
        Image.asset('$a$f',
            width: w,
            height: h,
            repeat: r,
            fit: BoxFit.fill,
            errorBuilder: (_, __, ___) => const SizedBox.shrink());
    return Stack(children: [
      Padding(
          padding: EdgeInsets.all(corner * 0.55),
          child: child),
      Positioned(
          left: corner,
          right: corner,
          top: 0,
          height: edge,
          child: img('hof_edge_h.png', r: ImageRepeat.repeatX)),
      Positioned(
          left: corner,
          right: corner,
          bottom: 0,
          height: edge,
          child: img('hof_edge_h.png', r: ImageRepeat.repeatX)),
      Positioned(
          top: corner,
          bottom: corner,
          left: 0,
          width: edge,
          child: img('hof_edge_v.png', r: ImageRepeat.repeatY)),
      Positioned(
          top: corner,
          bottom: corner,
          right: 0,
          width: edge,
          child: img('hof_edge_v.png', r: ImageRepeat.repeatY)),
      Positioned(left: 0, top: 0, child: img('hof_corner_tl.png', w: corner, h: corner)),
      Positioned(right: 0, top: 0, child: img('hof_corner_tr.png', w: corner, h: corner)),
      Positioned(left: 0, bottom: 0, child: img('hof_corner_bl.png', w: corner, h: corner)),
      Positioned(right: 0, bottom: 0, child: img('hof_corner_br.png', w: corner, h: corner)),
    ]);
  }
}
