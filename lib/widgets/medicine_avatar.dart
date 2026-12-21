import 'package:flutter/material.dart';

import '../core/constants/app_constants.dart';

class MedicineAvatar extends StatelessWidget {
  final String type;
  final int colorValue;
  final double size;

  const MedicineAvatar({
    super.key,
    required this.type,
    required this.colorValue,
    this.size = 46,
  });

  @override
  Widget build(BuildContext context) {
    final color = Color(colorValue);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withOpacity(isDark ? 0.24 : 0.14),
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Icon(
        AppConstants.medicineTypeIcon(type),
        color: isDark ? Color.lerp(color, Colors.white, 0.25) : color,
        size: size * 0.52,
      ),
    );
  }
}
