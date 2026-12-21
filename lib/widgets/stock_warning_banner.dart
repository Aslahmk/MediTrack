import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/date_utils.dart';
import '../models/medicine.dart';

class StockWarningBanner extends StatelessWidget {
  final List<Medicine> lowStockMedicines;
  final void Function(Medicine medicine)? onRefillTap;

  const StockWarningBanner({
    super.key,
    required this.lowStockMedicines,
    this.onRefillTap,
  });

  @override
  Widget build(BuildContext context) {
    if (lowStockMedicines.isEmpty) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF451A03) : const Color(0xFFFFFBEB);
    final border = isDark ? const Color(0xFF92400E) : const Color(0xFFFCD34D);
    final fg = isDark ? const Color(0xFFFDE68A) : const Color(0xFF92400E);

    final first = lowStockMedicines.first;
    final extraCount = lowStockMedicines.length - 1;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          Icon(Icons.inventory_2_rounded, color: fg, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  extraCount == 0
                      ? 'Low stock: ${first.name}'
                      : '${lowStockMedicines.length} medicines running low',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                    color: fg,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  extraCount == 0
                      ? '${AppDateUtils.formatStock(first.availableStock)} left (threshold: ${AppDateUtils.formatStock(first.refillThreshold)})'
                      : '${first.name} (${AppDateUtils.formatStock(first.availableStock)} left) and $extraCount more',
                  style: TextStyle(fontSize: 12, color: fg.withOpacity(0.9)),
                ),
              ],
            ),
          ),
          if (onRefillTap != null)
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor:
                    isDark ? const Color(0xFFFCD34D) : AppColors.skipped,
              ),
              onPressed: () => onRefillTap!(first),
              child: const Text('Refill'),
            ),
        ],
      ),
    );
  }
}
