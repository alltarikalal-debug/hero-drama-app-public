import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// A settings switch that paints small and taps big.
///
/// The painted switch is 46x28 and does not scale with the text size, which is
/// the reason it is fitted: a switch is a picture of a state, not a label. Its
/// target is the platform minimum, 48x48, because a thumb is a thumb. One
/// handler owns the tap - the painted switch sits behind an IgnorePointer - so
/// a tap anywhere in the square toggles exactly once instead of racing the
/// switch's own gesture recogniser.
class CompactSwitch extends StatelessWidget {
  const CompactSwitch({super.key, required this.value, this.onChanged});

  final bool value;
  final ValueChanged<bool>? onChanged;

  /// The platform minimum for a touch target.
  static const double tapTarget = 48;

  /// What the switch paints at. Unchanged from the fitted 46x28 it replaced.
  static const Size painted = Size(46, 28);

  @override
  Widget build(BuildContext context) {
    return Semantics(
      toggled: value,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onChanged == null ? null : () => onChanged!(!value),
        child: SizedBox(
          width: tapTarget,
          height: tapTarget,
          child: Center(
            child: SizedBox(
              width: painted.width,
              height: painted.height,
              child: FittedBox(
                fit: BoxFit.contain,
                child: IgnorePointer(
                  child: Switch.adaptive(
                    value: value,
                    onChanged: (_) {},
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    // Chic: a signal track with a bone thumb, and a hairline
                    // outline when off - the same treatment as every other
                    // switch in the app.
                    activeTrackColor:
                        AppTheme.signal.withValues(alpha: 0.85),
                    activeThumbColor: AppTheme.bone,
                    inactiveTrackColor: AppTheme.panel,
                    inactiveThumbColor: AppTheme.ash,
                    trackOutlineColor: WidgetStateProperty.resolveWith(
                        (states) => states.contains(WidgetState.selected)
                            ? Colors.transparent
                            : AppTheme.hairlineStrong),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
