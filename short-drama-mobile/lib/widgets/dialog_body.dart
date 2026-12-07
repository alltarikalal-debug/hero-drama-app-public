import 'package:flutter/material.dart';

/// The shape every dialog with more than a line of copy uses.
///
/// Three defects in one night had one cause: content inside a dialog with no
/// bounded height and no scroll.
///
/// - the delete-account dialog: at 320x568/200% the confirm field ran
///   344-424 while Cancel started at 378, so the field and the actions were on
///   top of each other;
/// - the same dialog's failure line, which has to be readable without
///   scrolling and can never be scrolled away from the buttons;
/// - the "Unlock in order" dialog, whose paragraph was cut mid-line at
///   "(400 coins)" and whose last sentence was in the tree and never painted.
///
/// The shape is: one bounded height, one scrollable region, and a footer that
/// holds whatever must not move (the failure line) and the actions. Nothing in
/// the scroll can reach past the footer because the scroll is the only
/// flexible child, and the footer is never scrolled because it is not in it.
///
/// The height is bounded against the screen, not against what the caller
/// happens to give: a dialog whose content is taller than the screen has to
/// scroll, and the only honest cap is the screen.
class DialogBody extends StatefulWidget {
  const DialogBody({
    super.key,
    this.icon,
    required this.title,
    required this.content,
    this.footer,
    required this.actions,
    this.maxHeightFactor = 0.86,
    this.insetPadding =
        const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
  });

  /// Sits above the title, as AlertDialog's `icon` did.
  final Widget? icon;
  final Widget title;

  /// The part that scrolls when it does not fit.
  final Widget content;

  /// Sits below the scroll and above the actions: a failure line, a shortfall,
  /// anything the user must be able to read while looking at the buttons.
  final Widget? footer;

  /// Always reachable, never inside the scroll.
  final List<Widget> actions;

  final double maxHeightFactor;
  final EdgeInsets insetPadding;

  @override
  State<DialogBody> createState() => _DialogBodyState();
}

class _DialogBodyState extends State<DialogBody> {
  final ScrollController _scroll = ScrollController();
  bool _more = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_sync);
    // The first frame decides whether there is more below the fold; the
    // notification covers a later resize (a keyboard, a rotation, a language
    // switch) as well as the first layout.
    WidgetsBinding.instance.addPostFrameCallback((_) => _sync());
  }

  @override
  void dispose() {
    _scroll.removeListener(_sync);
    _scroll.dispose();
    super.dispose();
  }

  void _sync() {
    if (!mounted || !_scroll.hasClients) return;
    final p = _scroll.position;
    final more = p.maxScrollExtent - p.pixels > 0.5;
    if (more != _more) setState(() => _more = more);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final maxHeight = MediaQuery.sizeOf(context).height * widget.maxHeightFactor;
    final shell = theme.dialogTheme.backgroundColor ??
        theme.colorScheme.surface;
    return Dialog(
      insetPadding: widget.insetPadding,
      backgroundColor: shell,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (widget.icon != null) ...[widget.icon!, const SizedBox(height: 12)],
                  DefaultTextStyle.merge(
                    style: theme.dialogTheme.titleTextStyle ??
                        theme.textTheme.headlineSmall,
                    child: widget.title,
                  ),
                ],
              ),
            ),
            // The one flexible child: it takes what is left after the header,
            // the footer and the actions, and scrolls inside it.
            Flexible(
              child: Stack(
                children: [
                  NotificationListener<ScrollMetricsNotification>(
                    onNotification: (_) {
                      WidgetsBinding.instance
                          .addPostFrameCallback((_) => _sync());
                      return false;
                    },
                    child: SingleChildScrollView(
                      controller: _scroll,
                      padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
                      child: widget.content,
                    ),
                  ),
                  // D34: a body that overflows used to stop at the scroll edge
                  // with nothing on screen saying there was more - at
                  // 320x568/200% the shortfall dialog cut mid-word at "Daily
                  // check" and the rest of the sentence never painted, which
                  // reads as a bug because it is one. The fade is the smallest
                  // honest signal: it appears only while there is more below
                  // the fold, it is ignored by hit testing, and it disappears
                  // when the user reaches the end.
                  if (_more)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: IgnorePointer(
                        child: Container(
                          height: 28,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                shell.withValues(alpha: 0),
                                shell,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (widget.footer != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 4, 24, 0),
                child: widget.footer,
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: OverflowBar(
                alignment: MainAxisAlignment.end,
                spacing: 8,
                overflowSpacing: 8,
                children: widget.actions,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
