import 'package:flutter/material.dart';

/// The PIN entry dots: one dot per digit the user has typed.
///
/// The gate accepts 4 to 6 digits, so a fixed row of six showed a finished
/// 4-digit PIN as two digits short - the row read as an unfinished entry while
/// the confirm tick was already green. The row is sized by the entry now, so it
/// can only ever show what has actually been typed.
class PinDots extends StatelessWidget {
  const PinDots({
    super.key,
    required this.count,
    this.dotSize = 13,
    this.spacing = 5,
    this.filledColor = Colors.white,
    this.emptyColor,
    this.minSlots = 0,
    this.optionalSlots = 0,
  });

  /// Digits entered so far.
  final int count;

  final double dotSize;
  final double spacing;
  final Color filledColor;

  /// Colour of the faint slots drawn for [minSlots] before anything is typed.
  final Color? emptyColor;

  /// Faint slots shown while the entry is empty, so the field is visible before
  /// the first key press. 0 draws nothing.
  final int minSlots;

  /// Slots drawn after [minSlots] as outlined rings until typed: the gate
  /// accepts 4 to 6 digits, so these read as "optional", not as missing.
  final int optionalSlots;

  @override
  Widget build(BuildContext context) {
    final slots = count > minSlots + optionalSlots ? count : minSlots + optionalSlots;
    return SizedBox(
      height: dotSize,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < slots; i++)
            Container(
              width: dotSize,
              height: dotSize,
              margin: EdgeInsets.symmetric(horizontal: spacing),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i < count
                    ? filledColor
                    : (i >= minSlots
                        ? Colors.transparent
                        : (emptyColor ?? filledColor.withValues(alpha: 0.22))),
                border: i >= count && i >= minSlots
                    ? Border.all(
                        color: emptyColor ?? filledColor.withValues(alpha: 0.22),
                        width: 1.2)
                    : null,
              ),
            ),
        ],
      ),
      ),
    );
  }
}
