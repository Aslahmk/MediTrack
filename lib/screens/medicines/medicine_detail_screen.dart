import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../models/medicine.dart';
import '../../models/stock_movement.dart';
import '../../providers/app_providers.dart';
import '../../widgets/medicine_avatar.dart';
import '../../widgets/refill_dialog.dart';
import '../../widgets/status_chip.dart';

class MedicineDetailScreen extends ConsumerWidget {
  final int medicineId;

  const MedicineDetailScreen({super.key, required this.medicineId});

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    Medicine med,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Medicine?'),
        content: Text(
          'Permanently delete "${med.name}" along with its schedules and history? '
          'To preserve medication history, consider archiving instead.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(appActionsProvider).deleteMedicine(medicineId);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${med.name} deleted.')),
        );
        context.pop();
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dataAsync = ref.watch(appDataProvider);
    final movementsAsync = ref.watch(stockMovementsProvider(medicineId));

    return dataAsync.when(
      loading: () => Scaffold(
        appBar: AppBar(title: const Text('Medicine Details')),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (err, _) => Scaffold(
        appBar: AppBar(title: const Text('Medicine Details')),
        body: Center(child: Text('Error: $err')),
      ),
      data: (data) {
        final med = data.medicines
            .where((m) => m.id == medicineId)
            .cast<Medicine?>()
            .firstOrNull;
        if (med == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Medicine Details')),
            body: const Center(child: Text('Medicine not found.')),
          );
        }

        final schedules = data.schedulesForMedicine(medicineId);
        final history = data.doseRecords
            .where((r) => r.medicineId == medicineId)
            .take(10)
            .toList();
        final textTheme = Theme.of(context).textTheme;
        final scheme = Theme.of(context).colorScheme;

        return Scaffold(
          appBar: AppBar(
            title: Text(med.name),
            actions: [
              IconButton(
                tooltip: 'Edit',
                onPressed: () => context.push('/medicine/$medicineId/edit'),
                icon: const Icon(Icons.edit_outlined),
              ),
              PopupMenuButton<String>(
                onSelected: (value) async {
                  if (value == 'archive') {
                    await ref
                        .read(appActionsProvider)
                        .setMedicineArchived(medicineId, !med.isArchived);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            med.isArchived
                                ? '${med.name} restored.'
                                : '${med.name} archived (history preserved).',
                          ),
                        ),
                      );
                    }
                  } else if (value == 'delete') {
                    await _confirmDelete(context, ref, med);
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'archive',
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        med.isArchived
                            ? Icons.unarchive_outlined
                            : Icons.archive_outlined,
                      ),
                      title: Text(med.isArchived ? 'Restore' : 'Archive'),
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'delete',
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.delete_outline_rounded,
                          color: AppColors.missed),
                      title: Text(
                        'Delete permanently',
                        style: TextStyle(color: AppColors.missed),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
            children: [
              // Header card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          MedicineAvatar(
                            type: med.type,
                            colorValue: med.colorValue,
                            size: 56,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        med.name,
                                        style: textTheme.headlineMedium,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    if (med.isDemo) ...[
                                      const SizedBox(width: 8),
                                      const DemoBadge(),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${med.dosage} • ${med.type}',
                                  style: textTheme.bodyMedium,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (med.isArchived) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.surfaceVariant,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Text(
                            'Archived — reminders are inactive; history is preserved.',
                            style: TextStyle(fontSize: 12.5),
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      const Divider(height: 1),
                      const SizedBox(height: 12),
                      _DetailRow(
                        label: 'Start date',
                        value: AppDateUtils.formatShortDate(med.startDate),
                      ),
                      _DetailRow(
                        label: 'End date',
                        value: med.endDate == null
                            ? 'Ongoing'
                            : AppDateUtils.formatShortDate(med.endDate!),
                      ),
                      if (med.instructions.isNotEmpty)
                        _DetailRow(
                          label: 'Instructions',
                          value: med.instructions,
                        ),
                      if (med.notes.isNotEmpty)
                        _DetailRow(label: 'Notes', value: med.notes),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Stock & refill card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text('Stock & Refill', style: textTheme.titleMedium),
                          const Spacer(),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 38),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                            ),
                            onPressed: () =>
                                showRefillDialog(context, ref, med),
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: const Text('Record Refill'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _MetricTile(
                              label: 'Available',
                              value:
                                  AppDateUtils.formatStock(med.availableStock),
                              highlight: med.isLowStock,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _MetricTile(
                              label: 'Per dose',
                              value: AppDateUtils.formatStock(med.unitsPerDose),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _MetricTile(
                              label: 'Threshold',
                              value:
                                  AppDateUtils.formatStock(med.refillThreshold),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Schedules card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text('Schedules', style: textTheme.titleMedium),
                          const Spacer(),
                          TextButton(
                            onPressed: () =>
                                context.push('/medicine/$medicineId/edit'),
                            child: const Text('Manage'),
                          ),
                        ],
                      ),
                      if (schedules.isEmpty)
                        Text(
                          'No schedule configured.',
                          style: textTheme.bodyMedium,
                        )
                      else
                        ...schedules.map(
                          (s) => Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Row(
                              children: [
                                Icon(
                                  s.remindersEnabled && s.isActive
                                      ? Icons.notifications_active_outlined
                                      : Icons.notifications_off_outlined,
                                  size: 20,
                                  color: scheme.primary,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        s.frequencySummary,
                                        style: textTheme.titleMedium,
                                      ),
                                      Text(
                                        '${s.timesSummary} • ${s.remindersEnabled ? "Reminders on" : "Reminders off"}',
                                        style: textTheme.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Recent dose history
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Recent Dose History', style: textTheme.titleMedium),
                      const SizedBox(height: 10),
                      if (history.isEmpty)
                        Text(
                          'No intake records saved yet.',
                          style: textTheme.bodyMedium,
                        )
                      else
                        ...history.map(
                          (r) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        AppDateUtils.formatDateTime(
                                            r.scheduledAt),
                                        style: textTheme.bodyLarge,
                                      ),
                                      if (r.recordedAt != null)
                                        Text(
                                          'Recorded: ${AppDateUtils.formatDateTime(r.recordedAt!)}',
                                          style: textTheme.bodySmall,
                                        ),
                                    ],
                                  ),
                                ),
                                StatusChip(
                                  status: r.effectiveStatusAt(DateTime.now()),
                                  compact: true,
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Stock movements log
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Stock Movements', style: textTheme.titleMedium),
                      const SizedBox(height: 10),
                      movementsAsync.when(
                        loading: () => const LinearProgressIndicator(),
                        error: (e, _) => Text('Error: $e'),
                        data: (movements) {
                          if (movements.isEmpty) {
                            return Text(
                              'No stock movements recorded yet.',
                              style: textTheme.bodyMedium,
                            );
                          }
                          return Column(
                            children: movements.take(15).map((mv) {
                              final positive = mv.delta >= 0;
                              final sign = positive ? '+' : '';
                              return Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 6),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            mv.type.label,
                                            style: textTheme.bodyLarge,
                                          ),
                                          Text(
                                            '${AppDateUtils.formatDateTime(mv.createdAt)}${mv.note.isNotEmpty ? " • ${mv.note}" : ""}',
                                            style: textTheme.bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      '$sign${AppDateUtils.formatStock(mv.delta)}',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: positive
                                            ? AppColors.taken
                                            : AppColors.missed,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(label, style: textTheme.bodySmall),
          ),
          Expanded(
            child: Text(
              value,
              style: textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurface,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  final String label;
  final String value;
  final bool highlight;

  const _MetricTile({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: highlight ? AppColors.skippedBg : scheme.surfaceVariant,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: highlight ? const Color(0xFF92400E) : scheme.onSurface,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              color:
                  highlight ? const Color(0xFF92400E) : scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
