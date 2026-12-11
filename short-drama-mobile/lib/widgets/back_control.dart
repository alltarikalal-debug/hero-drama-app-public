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
/// header unconditionally.
///
/// The slot is 48 dp because that is the smallest area a thumb can reliably
/// hit; the arrow keeps its own size, so the control's visual weight is
/// unchanged and it still cannot resize with text scale and squeeze the title
/// beside it. The icon is centred in the larger slot, which moves it 4 dp from
/// where a 40 dp box put it - the alternative was a 40 dp target.
class BackControl extends StatelessWidget {
  const BackControl({super.key, this.color, this.onPressed, this.size = 40});

  final Color? color;
  final VoidCallback? onPressed;

  /// The arrow's size. The tap target is [tapTarget] regardless, so this is a
  /// visual knob and never a hit-area one.
  final double size;

  /// The platform minimum for a touch target, and the size of this control's
  /// slot. A caller that wants a bigger arrow raises [size]; the slot does not
  /// shrink below this.
  static const double tapTarget = 48;

  @override
  Widget build(BuildContext context) {
    if (!(ModalRoute.of(context)?.canPop ?? false)) {
      return const SizedBox.shrink();
    }
    return SizedBox(
      width: tapTarget,
      height: tapTarget,
      child: IconButton(
        key: const Key('back_control'),
        onPressed: onPressed ?? () => Navigator.of(context).maybePop(),
        tooltip: MaterialLocalizations.of(context).backButtonTooltip,
        padding: EdgeInsets.zero,
        constraints:
            const BoxConstraints(minWidth: tapTarget, minHeight: tapTarget),
        icon: Icon(Icons.arrow_back_rounded,
            size: size * 0.6, color: color ?? Colors.white),
      ),
    );
  }
}
