import 'package:flutter/material.dart';
import '../models/shift_type.dart';

/// A colored chip that displays a shift type name.
/// If [shiftType] is null, renders a grey "비번" chip.
class ShiftChip extends StatelessWidget {
  final ShiftType? shiftType;
  final bool isSmall;
  final VoidCallback? onTap;

  const ShiftChip({
    super.key,
    this.shiftType,
    this.isSmall = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = shiftType?.color ?? Colors.grey;
    final label = shiftType?.name ?? '비번';

    final fontSize = isSmall ? 11.0 : 13.0;
    final horizontalPad = isSmall ? 8.0 : 12.0;
    final verticalPad = isSmall ? 4.0 : 6.0;

    final chip = Container(
      padding: EdgeInsets.symmetric(
        horizontal: horizontalPad,
        vertical: verticalPad,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.5), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: isSmall ? 8 : 10,
            height: isSmall ? 8 : 10,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
          SizedBox(width: isSmall ? 4 : 6),
          Text(
            label,
            style: TextStyle(
              fontSize: fontSize,
              color: color.withValues(alpha: 0.9),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );

    if (onTap != null) {
      return GestureDetector(onTap: onTap, child: chip);
    }
    return chip;
  }
}
