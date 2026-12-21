import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../models/dose_record.dart';
import '../../providers/app_providers.dart';
import '../../widgets/dose_action_sheet.dart';
import '../../widgets/dose_card.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/refill_dialog.dart';
import '../../widgets/stock_warning_banner.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final profileAsync = ref.watch(profileProvider);
    final dataAsync = ref.watch(appDataProvider);
    final todaySlotsAsync = ref.watch(todaySlotsProvider);
    final upcomingAsync = ref.watch(upcomingReminderProvider);
    final scheduler = ref.watch(doseSchedulerServiceProvider);

    final greeting = AppDateUtils.greetingForHour(now.hour);
    final userName = profileAsync.valueOrNull?.name ?? 'there';

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$greeting, $userName',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text(
              AppDateUtils.formatDisplayDate(now),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Medication History',
            onPressed: () => context.push('/history'),
            icon: const Icon(Icons.history_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'home_add_med',
        onPressed: () => context.push('/medicine/add'),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Medicine'),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.read(appActionsProvider).refreshFromExternalChange();
          ref.invalidate(notificationPermissionProvider);
        },
        child: dataAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('Unable to load dashboard: $err'),
            ),
          ),
          data: (data) {
            final slots = todaySlotsAsync.valueOrNull ?? const <DoseSlot>[];
            final breakdown = scheduler.breakdownFromSlots(slots);
            final upcoming = upcomingAsync.valueOrNull;
            final lowStock = data.lowStockMedicines;
            final pct = breakdown.adherencePercent;

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              children: [
                // Daily adherence summary card
                _DailySummaryCard(
                  scheduled: breakdown.scheduled,
                  taken: breakdown.taken,
                  pending: breakdown.pending,
                  skipped: breakdown.skipped,
                  missed: breakdown.missed,
                  adherencePercent: pct,
                  progressRatio: breakdown.adherenceRatio,
                ),
                const SizedBox(height: 14),

                // Low-stock warning banner
                if (lowStock.isNotEmpty) ...[
                  StockWarningBanner(
                    lowStockMedicines: lowStock,
                    onRefillTap: (med) => showRefillDialog(context, ref, med),
                  ),
                  const SizedBox(height: 14),
                ],

                // Upcoming reminder card
                if (upcoming != null) ...[
                  _UpcomingReminderCard(
                    slot: upcoming,
                    onTap: () => showDoseActionSheet(context, ref, upcoming),
                  ),
                  const SizedBox(height: 18),
                ],

                // Today's schedule header
                Row(
                  children: [
                    Text(
                      "Today's Schedule",
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const Spacer(),
                    if (slots.isNotEmpty)
                      Text(
                        '${slots.length} ${slots.length == 1 ? 'dose' : 'doses'}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                  ],
                ),
                const SizedBox(height: 10),

                if (slots.isEmpty)
                  Card(
                    child: EmptyStateView(
                      icon: Icons.medication_outlined,
                      title: data.activeMedicines.isEmpty
                          ? 'No medicines yet'
                          : 'No doses scheduled today',
                      message: data.activeMedicines.isEmpty
                          ? 'Add your first medicine to set up reminders and start tracking.'
                          : 'Your active schedules have no doses planned for today.',
                      actionLabel:
                          data.activeMedicines.isEmpty ? 'Add Medicine' : null,
                      onAction: data.activeMedicines.isEmpty
                          ? () => context.push('/medicine/add')
                          : null,
                    ),
                  )
                else
                  ...slots.map(
                    (slot) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: DoseCard(
                        slot: slot,
                        onTap: () => showDoseActionSheet(context, ref, slot),
                        onTake: () async {
                          await ref.read(appActionsProvider).recordDoseStatus(
                                slot: slot,
                                status: DoseStatus.taken,
                                recordedAt: DateTime.now(),
                              );
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  '${slot.medicineName} marked as taken.',
                                ),
                              ),
                            );
                          }
                        },
                        onSkip: () async {
                          await ref.read(appActionsProvider).recordDoseStatus(
                                slot: slot,
                                status: DoseStatus.skipped,
                                recordedAt: DateTime.now(),
                              );
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  '${slot.medicineName} marked as skipped.',
                                ),
                              ),
                            );
                          }
                        },
                      ),
                    ),
                  ),

                // Optional Load Demo Data shortcut when database is empty
                if (data.medicines.isEmpty) ...[
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Want to explore first?',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Load clearly marked fictional sample records (reminders stay off) to preview charts, calendar, and refill warnings.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: () async {
                              await ref.read(appActionsProvider).loadDemoData();
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Demo records loaded (reminders disabled).',
                                    ),
                                  ),
                                );
                              }
                            },
                            icon: const Icon(Icons.science_outlined),
                            label: const Text('Load Demo Data'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _DailySummaryCard extends StatelessWidget {
  final int scheduled;
  final int taken;
  final int pending;
  final int skipped;
  final int missed;
  final double? adherencePercent;
  final double progressRatio;

  const _DailySummaryCard({
    required this.scheduled,
    required this.taken,
    required this.pending,
    required this.skipped,
    required this.missed,
    required this.adherencePercent,
    required this.progressRatio,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pctLabel =
        adherencePercent == null ? '—' : '${adherencePercent!.round()}%';

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.primaryDark,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Daily Adherence',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.85),
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      pctLabel,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 32,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      scheduled == 0
                          ? 'No doses scheduled today'
                          : '$taken of $scheduled scheduled doses taken',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.85),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: 68,
                height: 68,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      value: progressRatio,
                      strokeWidth: 7,
                      backgroundColor: Colors.white.withOpacity(0.2),
                      valueColor:
                          const AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                    Center(
                      child: Icon(
                        Icons.verified_outlined,
                        color: Colors.white.withOpacity(0.95),
                        size: 26,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _StatPill(label: 'Scheduled', value: scheduled, scheme: scheme),
              const SizedBox(width: 6),
              _StatPill(label: 'Taken', value: taken, scheme: scheme),
              const SizedBox(width: 6),
              _StatPill(label: 'Pending', value: pending, scheme: scheme),
              const SizedBox(width: 6),
              _StatPill(label: 'Skipped', value: skipped, scheme: scheme),
              const SizedBox(width: 6),
              _StatPill(label: 'Missed', value: missed, scheme: scheme),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  final String label;
  final int value;
  final ColorScheme scheme;

  const _StatPill({
    required this.label,
    required this.value,
    required this.scheme,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.14),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              '$value',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white.withOpacity(0.84),
                fontSize: 10,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UpcomingReminderCard extends StatelessWidget {
  final DoseSlot slot;
  final VoidCallback onTap;

  const _UpcomingReminderCard({required this.slot, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final time =
        slot.snoozedUntil != null && slot.snoozedUntil!.isAfter(DateTime.now())
            ? slot.snoozedUntil!
            : slot.scheduledAt;
    final isToday = AppDateUtils.isSameDay(time, DateTime.now());
    final whenLabel = isToday
        ? AppDateUtils.formatTime(time)
        : '${AppDateUtils.formatMonthDay(time)} • ${AppDateUtils.formatTime(time)}';

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  Icons.notifications_active_rounded,
                  color: scheme.primary,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'UPCOMING REMINDER',
                      style: textTheme.bodySmall?.copyWith(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                        color: scheme.primary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${slot.medicineName} (${slot.dosage})',
                      style: textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(whenLabel, style: textTheme.bodySmall),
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
