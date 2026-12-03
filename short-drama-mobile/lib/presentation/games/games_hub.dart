import 'package:flutter/material.dart';
import '../../core/zt.dart';

import '../../widgets/bubble_keepout.dart';
import '../../widgets/character_peek.dart';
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

  /// True while this hub holds the companion off. The shell keeps every tab
  /// mounted in an IndexedStack, so a hold taken at app start would hide the
  /// companion on every tab; the hold follows the tab's visibility instead.
  bool _holding = false;

  void _syncHold() {
    final want = widget.isTabActive;
    if (want && !_holding) {
      // Both games are played with taps and swipes, and the companion's bubble
      // landed on the joystick, the mode toggle and the Match-3 hint (screen
      // pass, 20:09).
      CharacterPeek.hold();
      _holding = true;
    } else if (!want && _holding) {
      CharacterPeek.release();
      _holding = false;
    }
  }

  @override
  void initState() {
    super.initState();
    _syncHold();
  }

  @override
  void didUpdateWidget(covariant GamesHub old) {
    super.didUpdateWidget(old);
    _syncHold();
  }

  @override
  void dispose() {
    if (_holding) {
      CharacterPeek.release();
      _holding = false;
    }
    super.dispose();
  }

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
          // The toggle now sits above the system nav bar, so the band the games
          // must keep clear grows by the same inset.
          padding: EdgeInsets.only(
              bottom: 94 + MediaQuery.viewPaddingOf(context).bottom),
          child: SnakeScreen(
              isTabActive: widget.isTabActive && _i == 0, onClose: widget.onClose),
        ),
        // Match-3 keeps the same toggle band clear at the bottom, so its title
        // is not hidden behind the toggle (screen pass, 20:09).
        Padding(
          padding: EdgeInsets.only(
              bottom: 94 + MediaQuery.viewPaddingOf(context).bottom),
          child: Match3Screen(isTabActive: widget.isTabActive && _i == 1),
        ),
      ]),
      // One toggle position for both games: the bottom band. It used to move
      // to the top for Match-3, where it covered that screen's title and the
      // music button covered the toggle (screen pass, 20:09).
      // Above the system nav bar, which is drawn over the app edge to edge.
      Positioned(
        left: 0,
        right: 0,
        bottom: 60 + MediaQuery.viewPaddingOf(context).bottom,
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
