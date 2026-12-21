import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../models/dose_record.dart';

class StatusChip extends StatelessWidget {
  final DoseStatus status;
  final bool compact;

  const StatusChip({
    super.key,
    required this.status,
    this.compact = false,
  });

  static Color foregroundColor(DoseStatus status, Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    switch (status) {
      case DoseStatus.taken:
        return isDark ? const Color(0xFF6EE7B7) : AppColors.taken;
      case DoseStatus.pending:
        return isDark ? const Color(0xFF7DD3FC) : AppColors.pending;
      case DoseStatus.skipped:
        return isDark ? const Color(0xFFFCD34D) : AppColors.skipped;
      case DoseStatus.missed:
        return isDark ? const Color(0xFFFCA5A5) : AppColors.missed;
    }
  }

  static Color backgroundColor(DoseStatus status, Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    switch (status) {
      case DoseStatus.taken:
        return isDark ? const Color(0xFF064E3B) : AppColors.takenBg;
      case DoseStatus.pending:
        return isDark ? const Color(0xFF0C4A6E) : AppColors.pendingBg;
      case DoseStatus.skipped:
        return isDark ? const Color(0xFF78350F) : AppColors.skippedBg;
      case DoseStatus.missed:
        return isDark ? const Color(0xFF7F1D1D) : AppColors.missedBg;
    }
  }

  static IconData iconFor(DoseStatus status) {
    switch (status) {
      case DoseStatus.taken:
        return Icons.check_circle_rounded;
      case DoseStatus.pending:
        return Icons.schedule_rounded;
      case DoseStatus.skipped:
        return Icons.remove_circle_outline_rounded;
      case DoseStatus.missed:
        return Icons.error_outline_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final fg = foregroundColor(status, brightness);
    final bg = backgroundColor(status, brightness);

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(iconFor(status), size: compact ? 12 : 14, color: fg),
          const SizedBox(width: 4),
          Text(
            status.label,
            style: TextStyle(
              color: fg,
              fontSize: compact ? 11 : 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class DemoBadge extends StatelessWidget {
  const DemoBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.demoBadge.withOpacity(0.28)
            : AppColors.demoBadge.withOpacity(0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        'DEMO',
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
          color: isDark ? const Color(0xFFA5B4FC) : AppColors.demoBadge,
        ),
      ),
    );
  }
}
