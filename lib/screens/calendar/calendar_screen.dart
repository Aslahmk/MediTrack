import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../models/dose_record.dart';
import '../../providers/app_providers.dart';
import '../../widgets/dose_action_sheet.dart';
import '../../widgets/dose_card.dart';
import '../../widgets/empty_state.dart';

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  DateTime _focusedDay = AppDateUtils.dateOnly(DateTime.now());
  DateTime _selectedDay = AppDateUtils.dateOnly(DateTime.now());

  @override
  Widget build(BuildContext context) {
    final dataAsync = ref.watch(appDataProvider);
    final scheduler = ref.watch(doseSchedulerServiceProvider);
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Calendar'),
        actions: [
          TextButton(
            onPressed: () {
              final today = AppDateUtils.dateOnly(DateTime.now());
              setState(() {
                _focusedDay = today;
                _selectedDay = today;
              });
            },
            child: const Text('Today'),
          ),
        ],
      ),
      body: dataAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error: $err')),
        data: (data) {
          final now = DateTime.now();

          List<DoseSlot> slotsFor(DateTime day) => scheduler.buildSlotsForDate(
                date: day,
                medicines: data.medicines,
                schedules: data.schedules,
                records: data.doseRecords,
                now: now,
              );

          final selectedSlots = slotsFor(_selectedDay);

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  child: TableCalendar<DoseSlot>(
                    firstDay: DateTime(2020, 1, 1),
                    lastDay: DateTime(2035, 12, 31),
                    focusedDay: _focusedDay,
                    selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
                    eventLoader: slotsFor,
                    startingDayOfWeek: StartingDayOfWeek.monday,
                    availableCalendarFormats: const {
                      CalendarFormat.month: 'Month',
                    },
                    onDaySelected: (selectedDay, focusedDay) {
                      setState(() {
                        _selectedDay = AppDateUtils.dateOnly(selectedDay);
                        _focusedDay = AppDateUtils.dateOnly(focusedDay);
                      });
                    },
                    onPageChanged: (focusedDay) {
                      setState(() {
                        _focusedDay = AppDateUtils.dateOnly(focusedDay);
                      });
                    },
                    headerStyle: HeaderStyle(
                      titleCentered: true,
                      formatButtonVisible: false,
                      titleTextStyle: textTheme.titleMedium!,
                    ),
                    calendarStyle: CalendarStyle(
                      todayDecoration: BoxDecoration(
                        color: scheme.primary.withOpacity(0.18),
                        shape: BoxShape.circle,
                      ),
                      todayTextStyle: TextStyle(
                        color: scheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                      selectedDecoration: BoxDecoration(
                        color: scheme.primary,
                        shape: BoxShape.circle,
                      ),
                      selectedTextStyle: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                      outsideDaysVisible: false,
                    ),
                    calendarBuilders: CalendarBuilders(
                      markerBuilder: (context, day, events) {
                        if (events.isEmpty) return null;
                        final hasTaken =
                            events.any((e) => e.status == DoseStatus.taken);
                        final hasMissed =
                            events.any((e) => e.status == DoseStatus.missed);
                        final hasSkipped =
                            events.any((e) => e.status == DoseStatus.skipped);
                        final hasPending =
                            events.any((e) => e.status == DoseStatus.pending);

                        final dots = <Color>[
                          if (hasTaken) AppColors.taken,
                          if (hasMissed) AppColors.missed,
                          if (hasSkipped) AppColors.skipped,
                          if (hasPending) AppColors.pending,
                        ];

                        return Positioned(
                          bottom: 5,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: dots
                                .take(4)
                                .map(
                                  (color) => Container(
                                    width: 5.5,
                                    height: 5.5,
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: 1.2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: color,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Wrap(
                spacing: 14,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                children: [
                  _LegendDot(color: AppColors.taken, label: 'Taken'),
                  _LegendDot(color: AppColors.pending, label: 'Pending'),
                  _LegendDot(color: AppColors.skipped, label: 'Skipped'),
                  _LegendDot(color: AppColors.missed, label: 'Missed'),
                ],
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Text(
                    AppDateUtils.formatDisplayDate(_selectedDay),
                    style: textTheme.titleLarge,
                  ),
                  const Spacer(),
                  Text(
                    '${selectedSlots.length} ${selectedSlots.length == 1 ? 'dose' : 'doses'}',
                    style: textTheme.bodySmall,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (selectedSlots.isEmpty)
                const Card(
                  child: EmptyStateView(
                    icon: Icons.event_available_outlined,
                    title: 'No medications scheduled',
                    message:
                        'There are no scheduled doses or history records for this date.',
                  ),
                )
              else
                ...selectedSlots.map(
                  (slot) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: DoseCard(
                      slot: slot,
                      onTap: () => showDoseActionSheet(context, ref, slot),
                      onTake: () =>
                          ref.read(appActionsProvider).recordDoseStatus(
                                slot: slot,
                                status: DoseStatus.taken,
                                recordedAt: DateTime.now(),
                              ),
                      onSkip: () =>
                          ref.read(appActionsProvider).recordDoseStatus(
                                slot: slot,
                                status: DoseStatus.skipped,
                                recordedAt: DateTime.now(),
                              ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
