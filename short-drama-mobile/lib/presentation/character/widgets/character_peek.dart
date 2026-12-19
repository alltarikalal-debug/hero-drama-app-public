import 'dart:async';
import '../../../l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../services/media/audio_service.dart';
import '../../../services/character/character_service.dart';
import '../character_choice_screen.dart';
import '../../../widgets/bubble_keepout.dart';
import 'character_companion.dart';
import '../../../services/character/pack_characters.dart';
import 'pack_character.dart';

/// The companion walks in from the edge with a spring, says one short line,
/// then walks out again. Never shown over a playing video, and nothing in
/// Classic. [lineKey] changes (new tab, new page) replay the entrance.
class CharacterPeek extends StatefulWidget {
  const CharacterPeek({
    super.key,
    required this.line,
    this.pose = 'greeting',
    this.height = 130,
    this.stay = const Duration(seconds: 4),
    this.fromRight = false,
  });

  final String line;
  final String pose;
  final double height;
  final Duration stay;
  final bool fromRight;

  /// True while a peek is on screen. The tabs reserve this much bottom space
  /// so the toast never covers the sponsor row or a quest line.
  static final ValueNotifier<bool> visible = ValueNotifier<bool>(false);

  /// Space the feed keeps clear while a peek is up: the toast plus the figure.
  static const double reservedHeight = 108;

  /// Screens that need a clean surface (the Arena rooms) hold the peek off
  /// while they are up. A count, not a flag, so stacked Arena screens work.
  static final ValueNotifier<int> held = ValueNotifier<int>(0);
  static void hold() => held.value = held.value + 1;
  static void release() => held.value = held.value > 0 ? held.value - 1 : 0;

  @override
  State<CharacterPeek> createState() => _CharacterPeekState();
}

class _CharacterPeekState extends State<CharacterPeek>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
      reverseDuration: const Duration(milliseconds: 420));
  Timer? _t;

  /// The placement rule runs once per entrance, on the first frame the peek
  /// actually has a size. A peek that would cover a card line, a label or the
  /// tab bar never appears at all.
  bool _checked = false;

  @override
  void initState() {
    super.initState();
    _play();
  }

  @override
  void didUpdateWidget(CharacterPeek old) {
    super.didUpdateWidget(old);
    if (old.line != widget.line) _play();
  }

  void _play() {
    _t?.cancel();
    _checked = false;
    // The tabs listen to this notifier with a ValueListenableBuilder that is
    // built in the same pass as this widget's first build, so writing it here
    // throws "setState() or markNeedsBuild() called during build" on every
    // screen that shows a peek. Publish it at the end of the frame instead;
    // the entrance animation itself still starts now.
    if (!CharacterPeek.visible.value) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) CharacterPeek.visible.value = true;
      });
    }
    _c.forward(from: 0);
    _t = Timer(widget.stay + const Duration(milliseconds: 650), () {
      if (!mounted) return;
      _c.reverse();
      CharacterPeek.visible.value = false;
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    _c.dispose();
    // Same rule as _play(): the tabs' ValueListenableBuilder is an ancestor in
    // the tree being torn down, so writing the notifier while this widget
    // unmounts marks a locked widget dirty ("setState() or markNeedsBuild()
    // called when widget tree was locked", item 171) and in release leaves the
    // reserved band at its old value on the tab you land on. Publish it at the
    // end of the frame that is already running instead.
    if (CharacterPeek.visible.value) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        CharacterPeek.visible.value = false;
      });
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    CharacterService svc;
    try {
      svc = context.watch<CharacterService>();
    } catch (_) {
      return const SizedBox.shrink();
    }
    final ch = svc.current;
    if (ch == null || svc.isClassic) return const SizedBox.shrink();
    // The companion stands only where the page reserved a band for it. A page
    // that has not gets no peek, so it can never sit on a title, a card line,
    // a list row or the tab bar.
    if (CharacterPeek.held.value > 0 || !BubbleKeepOut.hasPeekBand) {
      if (CharacterPeek.visible.value) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          CharacterPeek.visible.value = false;
        });
      }
      return const SizedBox.shrink();
    }
    final dx = widget.fromRight ? 1.0 : -1.0;
    final slide = Tween<Offset>(begin: Offset(dx, 0.15), end: Offset.zero)
        .animate(CurvedAnimation(
            parent: _c,
            curve: Curves.easeOutBack,
            reverseCurve: Curves.easeInCubic));
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        if (_c.value > 0 && !_checked) {
          _checked = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            final ro = context.findRenderObject();
            if (ro is! RenderBox || !ro.hasSize || !ro.attached) return;
            final rect = ro.localToGlobal(Offset.zero) & ro.size;
            if (BubbleKeepOut.clears(rect)) return;
            // It would land on something readable: leave, and do not report
            // the peek as visible, so the tabs do not reserve its band either.
            _t?.cancel();
            _c.value = 0;
            if (CharacterPeek.visible.value) {
              CharacterPeek.visible.value = false;
            }
          });
        }
        return _c.value == 0 && !_c.isAnimating
            ? const SizedBox.shrink()
            : child!;
      },
      child: SlideTransition(
        position: slide,
        // The peek covers what it floats over, so a poster bubble must never
        // land on it either.
        child: FadeTransition(
          opacity: CurvedAnimation(parent: _c, curve: const Interval(0, 0.6)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            textDirection:
                widget.fromRight ? TextDirection.rtl : TextDirection.ltr,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              GestureDetector(
                onTap: () => _c.reverse(),
                // Muse's animated character when the pack is on; the drawn
                // companion otherwise.
                child: PackCharacters.enabled
                    ? PackCharacterView(
                        moment: PackCharacters.momentForPose(widget.pose),
                        height: widget.height,
                        // The peek is only mounted while it is on screen, so it
                        // is the visible figure for its four seconds: it takes
                        // the one animation slot and hands it back on dispose.
                        priority: true,
                      )
                    : AnimatedCharacter(
                        character: ch,
                        pose: widget.pose,
                        height: widget.height,
                        particles: false,
                        talking: true),
              ),
              Flexible(
                child: Material(
                  type: MaterialType.transparency,
                  child: Container(
                  margin: const EdgeInsets.only(bottom: 26),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  constraints: const BoxConstraints(maxWidth: 190),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.78),
                    borderRadius: BorderRadius.circular(14),
                    // One gold system: the toast border is the app gold, not
                    // the character accent.
                    border: Border.all(
                        color: const Color(0xFFE8C65A).withValues(alpha: 0.75)),
                  ),
                  child: Text(widget.line,
                      style: const TextStyle(
                          color: Colors.white, fontSize: 12.5, height: 1.25)),
                ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Smart back control for any page. Tap = back one step. Long-press or the
/// small menu = back to world home, change world, exit world (Classic).
/// It never traps: if there is nothing to pop it goes home.
class SmartBackButton extends StatelessWidget {
  const SmartBackButton({super.key, this.color});
  final Color? color;

  static void goHome(BuildContext context) =>
      Navigator.of(context).pushNamedAndRemoveUntil('/home', (route) => false);

  static Future<void> exitWorld(BuildContext context) async {
    final svc = Provider.of<CharacterService>(context, listen: false);
    await svc.choose(CharacterService.classicId);
    AudioService.instance?.sfx('tap');
    if (context.mounted) goHome(context);
  }

  static void changeWorld(BuildContext context) => Navigator.of(context)
      .push(MaterialPageRoute(builder: (_) => const CharacterChoiceScreen()));

  @override
  Widget build(BuildContext context) {
    bool inWorld = false;
    try {
      inWorld =
          !Provider.of<CharacterService>(context, listen: false).isClassic;
    } catch (_) {}
    return GestureDetector(
      onLongPress: () => _menu(context, inWorld),
      child: IconButton(
        tooltip: (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).backLabel,
        icon: Icon(Icons.arrow_back_rounded, color: color),
        onPressed: () async {
          AudioService.instance?.sfx('tap');
          final nav = Navigator.of(context);
          if (!await nav.maybePop() && context.mounted) goHome(context);
        },
      ),
    );
  }

  void _menu(BuildContext context, bool inWorld) {
    final l10n = AppLocalizations.of(context) ??
        lookupAppLocalizations(const Locale('en'));
    showModalBottomSheet(
      isScrollControlled: true,
      context: context,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
              leading: const Icon(Icons.home_rounded),
              title: Text(l10n.peekBackHome),
              onTap: () {
                Navigator.pop(ctx);
                goHome(context);
              }),
          ListTile(
              leading: const Icon(Icons.public_rounded),
              title: Text(l10n.peekChangeWorld),
              onTap: () {
                Navigator.pop(ctx);
                changeWorld(context);
              }),
          if (inWorld)
            ListTile(
                leading: const Icon(Icons.logout_rounded),
                title: Text(l10n.profileExitWorldClassic),
                onTap: () {
                  Navigator.pop(ctx);
                  exitWorld(context);
                }),
        ])),
      ),
    );
  }
}
