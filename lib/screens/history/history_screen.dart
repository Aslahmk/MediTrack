import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/date_utils.dart';
import '../../models/dose_record.dart';
import '../../providers/app_providers.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/medicine_avatar.dart';
import '../../widgets/status_chip.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  DoseStatus? _statusFilter;
  DateTimeRange _dateRange = DateTimeRange(
    start: AppDateUtils.dateOnly(
      DateTime.now().subtract(const Duration(days: 30)),
    ),
    end: AppDateUtils.dateOnly(DateTime.now()),
  );

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDateRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      initialDateRange: _dateRange,
    );
    if (picked != null) {
      setState(() => _dateRange = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dataAsync = ref.watch(appDataProvider);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Medication History'),
        actions: [
          IconButton(
            tooltip: 'Filter by date range',
            onPressed: _pickDateRange,
            icon: const Icon(Icons.date_range_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _searchCtrl,
                  onChanged: (v) =>
                      setState(() => _query = v.trim().toLowerCase()),
                  decoration: InputDecoration(
                    hintText: 'Search history by medicine or dosage',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _query = '');
                            },
                            icon: const Icon(Icons.close_rounded),
                          ),
                  ),
                ),
                const SizedBox(height: 10),
                InkWell(
                  onTap: _pickDateRange,
                  borderRadius: BorderRadius.circular(10),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Icon(
                          Icons.calendar_today_outlined,
                          size: 15,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${AppDateUtils.formatShortDate(_dateRange.start)} — ${AppDateUtils.formatShortDate(_dateRange.end)}',
                          style: textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.arrow_drop_down_rounded,
                          size: 18,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      ChoiceChip(
                        label: const Text('All'),
                        selected: _statusFilter == null,
                        onSelected: (_) => setState(() => _statusFilter = null),
                      ),
                      const SizedBox(width: 6),
                      ...DoseStatus.values.map(
                        (s) => Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(s.label),
                            selected: _statusFilter == s,
                            onSelected: (_) =>
                                setState(() => _statusFilter = s),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: dataAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('Error: $err')),
              data: (data) {
                final now = DateTime.now();
                final startKey = AppDateUtils.toDateKey(_dateRange.start);
                final endKey = AppDateUtils.toDateKey(_dateRange.end);

                final records = data.doseRecords.where((r) {
                  if (r.scheduledDateKey.compareTo(startKey) < 0 ||
                      r.scheduledDateKey.compareTo(endKey) > 0) {
                    return false;
                  }
                  final effective = r.effectiveStatusAt(now);
                  if (_statusFilter != null && effective != _statusFilter) {
                    return false;
                  }
                  if (_query.isNotEmpty) {
                    final match =
                        r.medicineName.toLowerCase().contains(_query) ||
                            r.dosage.toLowerCase().contains(_query) ||
                            r.notes.toLowerCase().contains(_query);
                    if (!match) return false;
                  }
                  return true;
                }).toList();

                if (records.isEmpty) {
                  return const EmptyStateView(
                    icon: Icons.history_rounded,
                    title: 'No history records found',
                    message:
                        'Recorded medication intakes will appear here, even after a medicine is archived.',
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                  itemCount: records.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final r = records[index];
                    final status = r.effectiveStatusAt(now);
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            MedicineAvatar(
                              type: r.medicineType,
                              colorValue: r.colorValue,
                              size: 44,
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
                                          r.medicineName,
                                          style: textTheme.titleMedium,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      if (r.isDemo) ...[
                                        const SizedBox(width: 6),
                                        const DemoBadge(),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(r.dosage, style: textTheme.bodyMedium),
                                  const SizedBox(height: 3),
                                  Text(
                                    'Scheduled: ${AppDateUtils.formatDateTime(r.scheduledAt)}',
                                    style: textTheme.bodySmall,
                                  ),
                                  if (r.recordedAt != null)
                                    Text(
                                      'Recorded: ${AppDateUtils.formatDateTime(r.recordedAt!)}',
                                      style: textTheme.bodySmall,
                                    ),
                                  if (r.notes.isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 2),
                                      child: Text(
                                        r.notes,
                                        style: textTheme.bodySmall?.copyWith(
                                          fontStyle: FontStyle.italic,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            StatusChip(status: status, compact: true),
                          ],
                        ),
                      ),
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
