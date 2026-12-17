import 'package:flutter/material.dart';

/// The two gradients that keep white chrome readable over the picture.
///
/// The 200% sweep frame has a bright window in the video directly behind the
/// player's title row, and the title's ellipsis disappeared into it: white on
/// (250,247,249) is not a title, it is a rumour of one. The caption row has the
/// same problem at the bottom, which is why the subtitle background is an option
/// at all.
///
/// Gradients, not bars: the picture stays visible, only the type gets help. Both
/// ignore pointers, so neither steals a tap from the controls underneath.
class PlayerScrims extends StatelessWidget {
  const PlayerScrims({super.key});

  static const double topHeight = 132;
  static const double bottomHeight = 200;

  @override
  Widget build(BuildContext context) {
    return const IgnorePointer(
      child: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: topHeight,
            child: DecoratedBox(
              key: Key('player_scrim_top'),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xB8000000), Color(0x00000000)],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            height: bottomHeight,
            child: DecoratedBox(
              key: Key('player_scrim_bottom'),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [Color(0xA6000000), Color(0x00000000)],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
