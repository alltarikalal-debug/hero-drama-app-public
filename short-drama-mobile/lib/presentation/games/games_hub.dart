import '../../l10n/app_localizations.dart';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../widgets/bubble_keepout.dart';
import '../character/widgets/character_peek.dart';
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
    // 60 (toggle offset) + 63 (cards) + 8 (gap) + 40 (toggle) + 8 of breathing
    // room: 165 was 6 px short, which is why the Match-3 hint block sat under
    // the cards and the toggle. The toggle stacks at a large text scale to keep
    // its labels at their true size, so the band grows by exactly the height it
    // adds and the stacked control never lands on a board.
    final toggleWidth = MediaQuery.sizeOf(context).width - 48;
    final band = 112.0 +
        MediaQuery.viewPaddingOf(context).bottom +
        (GamesModeToggle.stacksFor(context, toggleWidth)
            ? GamesModeToggle.stackExtra(context)
            : 0.0);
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
          padding: EdgeInsets.only(bottom: band),
          child: SnakeScreen(
              isTabActive: _isActive && _i == 0, onClose: widget.onClose),
        ),
        // Match-3 keeps the same toggle band clear at the bottom, so its title
        // is not hidden behind the toggle (screen pass, 20:09).
        Padding(
          padding: EdgeInsets.only(bottom: band),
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
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: _toggle(),
          ),
        ]),
        ),
      ),
    ]));
  }

  Widget _toggle() => GamesModeToggle(
        value: _i,
        onChanged: (i) => setState(() => _i = i),
      );
}

/// The Snake / Match-3 toggle, on its own so it can be measured.
///
/// SegmentedButton gives every segment the same width - the average of what
/// the two labels ask for - so the longer label is the one that runs out of
/// room. At 320 dp "Match-3" wrapped inside the pill and its "3" was clipped
/// by the bottom edge (run 47950363970, owner report 02:30).
///
/// The label never wraps and is never shrunk. A FittedBox did shrink it, and
/// that pinned it: 12.4 px at 1.0 text scale against 14.0 px at 2.0, so the
/// user who asked for 200% because they cannot read 12 px text got 13% more
/// text. What gives instead is the control's shape: when the two labels do not
/// fit side by side at their true size, the segments stack full width, so each
/// label is painted at the size the setting asked for and the control grows
/// taller to hold it.
class GamesModeToggle extends StatelessWidget {
  const GamesModeToggle(
      {super.key, required this.value, required this.onChanged});

  final int value;
  final ValueChanged<int> onChanged;

  /// Room one segment needs beyond its label: the segment's own horizontal
  /// padding and border, rounded up. An over-estimate only makes the pair
  /// stack a little sooner, which costs height; an under-estimate clips.
  static const double _segmentChrome = 44;

  /// One segment's height at 1.0, the Material default.
  static const double _segmentFloor = 40;

  /// The two segments' words, asked of the tree: this was a static getter
  /// reading the process-wide language, which is the shape the games batch
  /// removed everywhere else.
  static List<String> labelsFor(BuildContext context) {
    final l10n =
        AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'));
    return [l10n.snakeTitle, l10n.match3Title];
  }

  static TextStyle _labelStyle(BuildContext context) => DefaultTextStyle.of(context)
      .style
      .merge(Theme.of(context).textTheme.labelLarge);

  /// Natural width of the widest label at the current text scale, unshrunk.
  static double widestLabel(BuildContext context) {
    final style = _labelStyle(context);
    final scaler = MediaQuery.textScalerOf(context);
    final dir = Directionality.of(context);
    var widest = 0.0;
    for (final l in labelsFor(context)) {
      final tp = TextPainter(
          text: TextSpan(text: l, style: style),
          textDirection: dir,
          textScaler: scaler,
          maxLines: 1)..layout();
      widest = math.max(widest, tp.width);
    }
    return widest;
  }

  /// True when the pair has to stack in [availableWidth]: both labels at their
  /// true size, side by side, do not fit.
  static bool stacksFor(BuildContext context, double availableWidth) =>
      (widestLabel(context) + _segmentChrome) * 2 > availableWidth;

  /// Height the stacked pair adds over the single row, for the band that has to
  /// stay clear of it.
  static double stackExtra(BuildContext context) {
    final style = _labelStyle(context);
    final line = MediaQuery.textScalerOf(context).scale(style.fontSize ?? 14) *
        (style.height ?? 1.25);
    return math.max(_segmentFloor, line + 16);
  }

  /// The label, at whatever size the text scale asks for. One line: "Match-3"
  /// is one name, so it is never broken over two.
  static Widget label(String text) => Text(text, maxLines: 1, softWrap: false);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) {
          final labels = labelsFor(context);
          final stack =
              stacksFor(context, box.maxWidth.isFinite ? box.maxWidth : 320.0);
          return SizedBox(
            width: double.infinity,
            child: SegmentedButton<int>(
              key: const Key('games_toggle'),
              // Stacked, each segment takes the full width, so a label at 200%
              // has the room a label at 100% has.
              direction: stack ? Axis.vertical : Axis.horizontal,
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: 0, label: label(labels[0])),
                ButtonSegment(value: 1, label: label(labels[1])),
              ],
              selected: {value},
              onSelectionChanged: (s) => onChanged(s.first),
            ),
          );
        },
      );
}
