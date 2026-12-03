import 'package:flutter/material.dart';
import '../../core/zt.dart';

import '../../widgets/bubble_keepout.dart';
import '../match3/match3_screen.dart';
import '../snake/snake_screen.dart';
import '../../theme/world_theme.dart';

/// The dark bar behind the game toggle, tinted by the character in Worlds
/// mode. Local on purpose: the game screens own their own tint helper.
Color _hubTint(Color classic, double amount) => WorldTheme.accent == null
    ? classic
    : Color.lerp(classic, WorldTheme.accent!, amount)!;

/// Bottom-nav "Games" tab: Snake 贪吃蛇 and Match-3 消消乐 behind one toggle.
class GamesHub extends StatefulWidget {
  const GamesHub({super.key, this.isTabActive = true, this.onClose});
  final bool isTabActive;
  final VoidCallback? onClose;
  @override
  State<GamesHub> createState() => _GamesHubState();
}

class _GamesHubState extends State<GamesHub> {
  int _i = 0;

  @override
  Widget build(BuildContext context) {
    // The whole Games page is a keep-out: the board is played with taps and
    // swipes, so a poster bubble must never rest on it.
    return BubbleKeepOutZone(
        child: Stack(children: [
      IndexedStack(index: _i, children: [
        // The toggle lives at the bottom of this page, so the Snake screen
        // keeps that band clear: the joystick used to sit on top of it and
        // covered half of the Match-3 label (owner report, 19:53). The
        // joystick's own bottom edge lands 5 px above the toggle's top edge at
        // 360 and at 411.
        Padding(
          padding: const EdgeInsets.only(bottom: 90),
          child: SnakeScreen(
              isTabActive: widget.isTabActive && _i == 0, onClose: widget.onClose),
        ),
        Padding(padding: const EdgeInsets.only(top: 56), child: const Match3Screen()),
      ]),
      Positioned(
        top: 0,
        left: 0,
        right: 0,
        child: SafeArea(
          bottom: false,
          child: _i == 0
              ? const SizedBox.shrink()
              : Container(color: _hubTint(const Color(0xFF2A060B), 0.82), padding: const EdgeInsets.only(top: 4, bottom: 4), alignment: Alignment.center, child: _toggle()),
        ),
      ),
      if (_i == 0)
        Positioned(
          left: 0,
          right: 0,
          bottom: 56,
          child: Center(child: _toggle()),
        ),
    ]));
  }

  Widget _toggle() => SegmentedButton<int>(
        key: const Key('games_toggle'),
        showSelectedIcon: false,
        segments: [
          ButtonSegment(value: 0, label: Text(zt('贪吃蛇', 'Snake'))),
          ButtonSegment(value: 1, label: Text(zt('消消乐', 'Match-3'))),
        ],
        selected: {_i},
        onSelectionChanged: (s) => setState(() => _i = s.first),
      );
}
