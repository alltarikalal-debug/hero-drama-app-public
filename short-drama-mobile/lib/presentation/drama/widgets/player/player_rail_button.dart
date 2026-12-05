import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

/// One button of the player's right action rail: a dark circle with an icon
/// and a label under it.
///
/// The visible button is deliberately small - it sits over the video and must
/// not eat the picture - but the tap target is not: [minTarget] of transparent
/// padding around it keeps the target at 48 dp even where the circle is 36.
/// The old version was a 36 dp circle inside a 2 dp pad, which is a 40 dp
/// target at 320 and a 45 dp one at 412, both under the 48 dp minimum, and its
/// label was a fixed 9 px that never followed the screen.
class PlayerRailButton extends StatelessWidget {
  const PlayerRailButton({
    super.key,
    required this.icon,
    required this.label,
    this.onTap,
    this.color = Colors.white,
    this.iconSize = 22,
    this.circleFraction = 10,
  });

  /// Minimum width and height of the tap target, in logical pixels. Material's
  /// floor is 48; the rail keeps it at every width the app runs at.
  static const double minTarget = 48;

  final Color color;
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final double iconSize;

  /// Circle diameter as a percentage of screen width: 10.w is 32 dp at 320.
  final double circleFraction;

  @override
  Widget build(BuildContext context) {
    // Opaque and padded: a tap that lands on the label or the gap around the
    // circle must open this button's menu, not fall through to the player's
    // tap-to-hide-controls handler.
    final circle = circleFraction.w;
    // The label never disappears: a large-text user gets three unlabelled
    // circles and has to long-press to find out which is which. Instead the
    // label's own scaler is clamped at 1.3 while the icon keeps scaling with
    // the system, so the name stays legible and the rail keeps its width.
    final scaler = MediaQuery.textScalerOf(context);
    return Semantics(
      label: label,
      button: true,
      child: Tooltip(
        message: label,
        child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: minTarget,
          minHeight: minTarget,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: circle,
              height: circle,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.35),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: iconSize),
            ),
            SizedBox(height: 0.5.h),
            MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler:
                    TextScaler.linear(scaler.scale(1.0).clamp(1.0, 1.3)),
              ),
              child: Text(
                label,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                // 9 px was fixed and unreadable on a 412 phone as well as a
                // 320 one. Two steps, 11 at 320 and 12 from 412 up.
                style: TextStyle(
                  color: color,
                  fontSize:
                      MediaQuery.sizeOf(context).width >= 412 ? 12.0 : 11.0,
                ),
              ),
            ),
          ],
        ),
        ),
      ),
      ),
    );
  }
}
