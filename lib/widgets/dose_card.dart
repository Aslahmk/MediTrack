import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/date_utils.dart';
import '../models/dose_record.dart';
import 'medicine_avatar.dart';
import 'status_chip.dart';

class DoseCard extends StatelessWidget {
  final DoseSlot slot;
  final VoidCallback onTap;
  final VoidCallback? onTake;
  final VoidCallback? onSkip;
  final bool showQuickActions;

  const DoseCard({
    super.key,
    required this.slot,
    required this.onTap,
    this.onTake,
    this.onSkip,
    this.showQuickActions = true,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isActionable = slot.status == DoseStatus.pending;

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              Row(
                children: [
                  MedicineAvatar(
                    type: slot.medicineType,
                    colorValue: slot.colorValue,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                slot.medicineName,
                                style: textTheme.titleMedium,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (slot.isDemo) ...[
                              const SizedBox(width: 6),
                              const DemoBadge(),
                            ],
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${slot.dosage} • ${AppDateUtils.formatTime(slot.scheduledAt)}',
                          style: textTheme.bodyMedium,
                        ),
                        if (slot.snoozedUntil != null &&
                            slot.status == DoseStatus.pending) ...[
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              const Icon(
                                Icons.snooze_rounded,
                                size: 13,
                                color: AppColors.skipped,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Snoozed until ${AppDateUtils.formatTime(slot.snoozedUntil!)}',
                                style: textTheme.bodySmall?.copyWith(
                                  color: AppColors.skipped,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ] else if (slot.recordedAt != null &&
                            slot.status == DoseStatus.taken) ...[
                          const SizedBox(height: 3),
                          Text(
                            'Taken at ${AppDateUtils.formatTime(slot.recordedAt!)}',
                            style: textTheme.bodySmall,
                          ),
                        ] else if (slot.instructions.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            slot.instructions,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  StatusChip(status: slot.status, compact: true),
                ],
              ),
              if (showQuickActions &&
                  isActionable &&
                  (onTake != null || onSkip != null)) ...[
                const SizedBox(height: 12),
                const Divider(height: 1),
                const SizedBox(height: 10),
                Row(
                  children: [
                    if (onSkip != null)
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 40),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          onPressed: onSkip,
                          icon: const Icon(Icons.close_rounded, size: 18),
                          label: const Text('Skip'),
                        ),
                      ),
                    if (onSkip != null && onTake != null)
                      const SizedBox(width: 10),
                    if (onTake != null)
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 40),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            backgroundColor: AppColors.taken,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: onTake,
                          icon: const Icon(Icons.check_rounded, size: 18),
                          label: const Text('Mark Taken'),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
