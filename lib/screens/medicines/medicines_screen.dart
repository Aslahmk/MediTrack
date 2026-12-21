import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../models/medication_schedule.dart';
import '../../models/medicine.dart';
import '../../providers/app_providers.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/medicine_avatar.dart';
import '../../widgets/refill_dialog.dart';
import '../../widgets/status_chip.dart';

class MedicinesScreen extends ConsumerStatefulWidget {
  const MedicinesScreen({super.key});

  @override
  ConsumerState<MedicinesScreen> createState() => _MedicinesScreenState();
}

class _MedicinesScreenState extends ConsumerState<MedicinesScreen> {
  final TextEditingController _searchController = TextEditingController();
  bool _showArchived = false;
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dataAsync = ref.watch(appDataProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Medicines'),
        actions: [
          IconButton(
            tooltip: 'Add Medicine',
            onPressed: () => context.push('/medicine/add'),
            icon: const Icon(Icons.add_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'medicines_add_fab',
        onPressed: () => context.push('/medicine/add'),
        child: const Icon(Icons.add_rounded),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  onChanged: (value) =>
                      setState(() => _query = value.trim().toLowerCase()),
                  decoration: InputDecoration(
                    hintText: 'Search medicines by name, type or dosage',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                            icon: const Icon(Icons.close_rounded),
                          ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    ChoiceChip(
                      label: const Text('Active'),
                      selected: !_showArchived,
                      onSelected: (_) => setState(() => _showArchived = false),
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: const Text('Inactive / Archived'),
                      selected: _showArchived,
                      onSelected: (_) => setState(() => _showArchived = true),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: dataAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('Error: $err')),
              data: (data) {
                final source = _showArchived
                    ? data.archivedMedicines
                    : data.activeMedicines;
                final filtered = source.where((m) {
                  if (_query.isEmpty) return true;
                  return m.name.toLowerCase().contains(_query) ||
                      m.dosage.toLowerCase().contains(_query) ||
                      m.type.toLowerCase().contains(_query);
                }).toList();

                if (filtered.isEmpty) {
                  return EmptyStateView(
                    icon: _showArchived
                        ? Icons.archive_outlined
                        : Icons.medication_outlined,
                    title: _query.isNotEmpty
                        ? 'No matching medicines'
                        : (_showArchived
                            ? 'No archived medicines'
                            : 'No active medicines'),
                    message: _query.isNotEmpty
                        ? 'Try a different search term.'
                        : (_showArchived
                            ? 'Archived medicines keep their intake history here.'
                            : 'Add a medicine to manage schedules, stock, and reminders.'),
                    actionLabel: (!_showArchived && _query.isEmpty)
                        ? 'Add Medicine'
                        : null,
                    onAction: (!_showArchived && _query.isEmpty)
                        ? () => context.push('/medicine/add')
                        : null,
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 92),
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final med = filtered[index];
                    final schedules = med.id == null
                        ? const <MedicationSchedule>[]
                        : data.schedulesForMedicine(med.id!);
                    return _MedicineCard(
                      medicine: med,
                      schedules: schedules,
                      onTap: () => context.push('/medicine/${med.id}'),
                      onRefill: () => showRefillDialog(context, ref, med),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _MedicineCard extends StatelessWidget {
  final Medicine medicine;
  final List<MedicationSchedule> schedules;
  final VoidCallback onTap;
  final VoidCallback onRefill;

  const _MedicineCard({
    required this.medicine,
    required this.schedules,
    required this.onTap,
    required this.onRefill,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final activeSched = schedules.where((s) => s.isActive).toList();
    final scheduleSummary = activeSched.isEmpty
        ? (medicine.isArchived ? 'Archived' : 'No active schedule')
        : '${activeSched.first.frequencySummary} • ${activeSched.first.timesSummary}';

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              MedicineAvatar(
                type: medicine.type,
                colorValue: medicine.colorValue,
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
                            medicine.name,
                            style: textTheme.titleMedium,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (medicine.isDemo) ...[
                          const SizedBox(width: 6),
                          const DemoBadge(),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${medicine.dosage} • ${medicine.type}',
                      style: textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      scheduleSummary,
                      style: textTheme.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(
                          Icons.inventory_2_outlined,
                          size: 14,
                          color: medicine.isLowStock
                              ? AppColors.skipped
                              : scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${AppDateUtils.formatStock(medicine.availableStock)} in stock',
                          style: textTheme.bodySmall?.copyWith(
                            color: medicine.isLowStock
                                ? AppColors.skipped
                                : scheme.onSurfaceVariant,
                            fontWeight: medicine.isLowStock
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                        if (medicine.isLowStock) ...[
                          const SizedBox(width: 8),
                          InkWell(
                            onTap: onRefill,
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.skippedBg,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Text(
                                'Low • Refill',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF92400E),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
