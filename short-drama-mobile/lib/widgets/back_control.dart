import 'package:flutter/material.dart';

/// A visible way back, on screens that were pushed.
///
/// The owner's rule: every screen that can be navigated into has a visible back
/// control. The five root tabs do not, and neither does a screen that is the
/// first of first-run, because a back affordance with nothing behind it is a
/// dead control.
///
/// That rule is expressed here once, by asking the route whether there is
/// anywhere to go: [ModalRoute.canPop] is false on a root route and on the
/// first screen of a flow, and true on anything pushed. One implementation
/// instead of a per-screen judgement about which screen is which.
///
/// It draws nothing at all when it cannot pop, so a caller can put it in a
/// header unconditionally. The box is a fixed 40 dp square so the control
/// cannot resize with text scale and squeeze the title beside it.
class BackControl extends StatelessWidget {
  const BackControl({super.key, this.color, this.onPressed, this.size = 40});

  final Color? color;
  final VoidCallback? onPressed;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (!(ModalRoute.of(context)?.canPop ?? false)) {
      return const SizedBox.shrink();
    }
    return SizedBox(
      width: size,
      height: size,
      child: IconButton(
        key: const Key('back_control'),
        onPressed: onPressed ?? () => Navigator.of(context).maybePop(),
        tooltip: MaterialLocalizations.of(context).backButtonTooltip,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(),
        icon: Icon(Icons.arrow_back_rounded,
            size: size * 0.6, color: color ?? Colors.white),
      ),
    );
  }
}
