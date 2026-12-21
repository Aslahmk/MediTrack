import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/date_utils.dart';
import '../models/dose_record.dart';
import '../providers/app_providers.dart';
import 'medicine_avatar.dart';
import 'status_chip.dart';

Future<void> showDoseActionSheet(
  BuildContext context,
  WidgetRef ref,
  DoseSlot slot,
) async {
  final notesController = TextEditingController(text: slot.notes);
  final snoozeMinutes = ref.read(settingsProvider).snoozeMinutes;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) {
      final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
      return Padding(
        padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + bottomInset),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  MedicineAvatar(
                    type: slot.medicineType,
                    colorValue: slot.colorValue,
                    size: 50,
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
                                style: Theme.of(ctx).textTheme.titleLarge,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (slot.isDemo) ...[
                              const SizedBox(width: 6),
                              const DemoBadge(),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${slot.dosage} • ${slot.medicineType}',
                          style: Theme.of(ctx).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                  StatusChip(status: slot.status),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(ctx).colorScheme.surfaceVariant,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    _InfoRow(
                      icon: Icons.event_rounded,
                      label: 'Scheduled',
                      value: AppDateUtils.formatDateTime(slot.scheduledAt),
                    ),
                    if (slot.recordedAt != null) ...[
                      const SizedBox(height: 6),
                      _InfoRow(
                        icon: Icons.history_rounded,
                        label: 'Recorded',
                        value: AppDateUtils.formatDateTime(slot.recordedAt!),
                      ),
                    ],
                    if (slot.snoozedUntil != null &&
                        slot.status == DoseStatus.pending) ...[
                      const SizedBox(height: 6),
                      _InfoRow(
                        icon: Icons.snooze_rounded,
                        label: 'Snoozed until',
                        value: AppDateUtils.formatTime(slot.snoozedUntil!),
                      ),
                    ],
                    if (slot.instructions.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      _InfoRow(
                        icon: Icons.notes_rounded,
                        label: 'Instructions',
                        value: slot.instructions,
                      ),
                    ],
                    const SizedBox(height: 6),
                    _InfoRow(
                      icon: Icons.inventory_2_outlined,
                      label: 'Stock',
                      value:
                          '${AppDateUtils.formatStock(slot.availableStock)} units (${AppDateUtils.formatStock(slot.unitsPerDose)}/dose)',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: notesController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Note (optional)',
                  hintText: 'Add a personal tracking note',
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.taken,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () async {
                        Navigator.of(ctx).pop();
                        await ref.read(appActionsProvider).recordDoseStatus(
                              slot: slot,
                              status: DoseStatus.taken,
                              recordedAt: DateTime.now(),
                              notes: notesController.text.trim(),
                            );
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content:
                                  Text('${slot.medicineName} marked as taken.'),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.check_rounded),
                      label: const Text('Taken'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        Navigator.of(ctx).pop();
                        await ref.read(appActionsProvider).recordDoseStatus(
                              slot: slot,
                              status: DoseStatus.skipped,
                              recordedAt: DateTime.now(),
                              notes: notesController.text.trim(),
                            );
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                  '${slot.medicineName} marked as skipped.'),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.remove_circle_outline_rounded),
                      label: const Text('Skip'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: slot.status == DoseStatus.taken
                          ? null
                          : () async {
                              Navigator.of(ctx).pop();
                              await ref.read(appActionsProvider).snoozeDose(
                                    slot,
                                    minutes: snoozeMinutes,
                                  );
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Reminder snoozed for $snoozeMinutes minutes.',
                                    ),
                                  ),
                                );
                              }
                            },
                      icon: const Icon(Icons.snooze_rounded),
                      label: Text('Snooze ${snoozeMinutes}m'),
                    ),
                  ),
                  if (slot.status != DoseStatus.pending) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextButton.icon(
                        onPressed: () async {
                          Navigator.of(ctx).pop();
                          await ref.read(appActionsProvider).recordDoseStatus(
                                slot: slot,
                                status: slot.scheduledAt
                                        .add(const Duration(hours: 2))
                                        .isBefore(DateTime.now())
                                    ? DoseStatus.missed
                                    : DoseStatus.pending,
                                notes: notesController.text.trim(),
                              );
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Intake record updated and stock reconciled.',
                                ),
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.undo_rounded),
                        label: const Text('Reset'),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon,
            size: 16, color: Theme.of(context).colorScheme.onSurfaceVariant),
        const SizedBox(width: 8),
        SizedBox(
          width: 92,
          child: Text(label, style: textTheme.bodySmall),
        ),
        Expanded(
          child: Text(
            value,
            style: textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurface,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}
