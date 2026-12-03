import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../core/zt.dart';

import '../../widgets/bubble_keepout.dart';
import '../../widgets/character_peek.dart';
import '../match3/match3_screen.dart';
import '../snake/snake_screen.dart';
import 'game_result.dart';

/// Bottom-nav "Games" tab: Snake 贪吃蛇 and Match-3 消消乐 behind one toggle.
class GamesHub extends StatefulWidget {
  const GamesHub({super.key, this.isTabActive = true, this.onClose, this.activeTab});
  final bool isTabActive;
  final VoidCallback? onClose;

  /// The shell's live tab index (see ShortsContent.activeTab). When given it
  /// wins over [isTabActive], so the shell can rebuild without rebuilding the
  /// boards.
  final ValueListenable<int>? activeTab;

  /// Index of this tab in MainTabs' IndexedStack order.
  static const int tabIndex = 5;
  @override
  State<GamesHub> createState() => _GamesHubState();
}

class _GamesHubState extends State<GamesHub> {
  int _i = 0;

  /// True while this hub holds the companion off. The shell keeps every tab
  /// mounted in an IndexedStack, so a hold taken at app start would hide the
  /// companion on every tab; the hold follows the tab's visibility instead.
  bool _holding = false;

  bool get _isActive =>
      widget.activeTab == null ? widget.isTabActive : widget.activeTab!.value == GamesHub.tabIndex;

  void _syncHold() {
    final want = _isActive;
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
    widget.activeTab?.addListener(_syncHold);
    _syncHold();
  }

  @override
  void didUpdateWidget(covariant GamesHub old) {
    super.didUpdateWidget(old);
    _syncHold();
  }

  @override
  void dispose() {
    widget.activeTab?.removeListener(_syncHold);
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
              // 60 (toggle offset) + 63 (cards) + 8 (gap) + 40 (toggle) + 8
              // of breathing room: 165 was 6 px short, which is why the
              // Match-3 hint block sat under the cards and the toggle.
              bottom: 182 + MediaQuery.viewPaddingOf(context).bottom),
          child: SnakeScreen(
              isTabActive: _isActive && _i == 0, onClose: widget.onClose),
        ),
        // Match-3 keeps the same toggle band clear at the bottom, so its title
        // is not hidden behind the toggle (screen pass, 20:09).
        Padding(
          padding: EdgeInsets.only(
              // 60 (toggle offset) + 63 (cards) + 8 (gap) + 40 (toggle) + 8
              // of breathing room: 165 was 6 px short, which is why the
              // Match-3 hint block sat under the cards and the toggle.
              bottom: 182 + MediaQuery.viewPaddingOf(context).bottom),
          child: Match3Screen(isTabActive: _isActive && _i == 1),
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
        child: ValueListenableBuilder<bool>(
          valueListenable: _i == 0 ? GameResult.snakeOver : GameResult.match3Over,
          // Under a result card the cards and the toggle are dimmed and
          // inert: a lit, tappable row behind it reads as a bug.
          builder: (context, up, child) => IgnorePointer(
            ignoring: up,
            child: AnimatedOpacity(
                duration: const Duration(milliseconds: 200),
                opacity: up ? 0.3 : 1,
                child: child),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
          // The two game cards: the art that has been sitting unbundled in the
          // repo. Tapping one is the same as the toggle below it.
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            _gameCard('assets/games/snake_card.webp', 'Snake', 0),
            const SizedBox(width: 10),
            _gameCard('assets/games/match3_card.webp', 'Match-3', 1),
          ]),
          const SizedBox(height: 8),
          Center(child: _toggle()),
        ]),
        ),
      ),
    ]));
  }

  Widget _gameCard(String asset, String label, int index) {
    final selected = _i == index;
    return GestureDetector(
      key: ValueKey('games-card-$index'),
      onTap: () => setState(() => _i = index),
      child: Container(
        width: 112,
        height: 63,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
              color: selected ? const Color(0xFFF5C451) : Colors.white24,
              width: selected ? 2 : 1),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(9),
          child: Stack(fit: StackFit.expand, children: [
            Image.asset(asset,
                fit: BoxFit.cover,
                filterQuality: FilterQuality.medium,
                errorBuilder: (_, __, ___) => const SizedBox.shrink()),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 2),
                color: Colors.black.withValues(alpha: 0.55),
                child: Text(label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700)),
              ),
            ),
          ]),
        ),
      ),
    );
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
