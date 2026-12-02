import 'package:flutter/material.dart';

import '../match3/match3_screen.dart';
import '../snake/snake_screen.dart';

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
    return Stack(children: [
      IndexedStack(index: _i, children: [
        SnakeScreen(isTabActive: widget.isTabActive && _i == 0, onClose: widget.onClose),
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
              : Container(color: const Color(0xFF2A060B), padding: const EdgeInsets.only(top: 4, bottom: 4), alignment: Alignment.center, child: _toggle()),
        ),
      ),
      if (_i == 0)
        Positioned(
          left: 0,
          right: 0,
          bottom: 56,
          child: Center(child: _toggle()),
        ),
    ]);
  }

  Widget _toggle() => SegmentedButton<int>(
        key: const Key('games_toggle'),
        showSelectedIcon: false,
        segments: const [
          ButtonSegment(value: 0, label: Text('Snake 贪吃蛇')),
          ButtonSegment(value: 1, label: Text('Match-3 消消乐')),
        ],
        selected: {_i},
        onSelectionChanged: (s) => setState(() => _i = s.first),
      );
}
