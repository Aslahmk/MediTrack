import '../core/constants/app_constants.dart';
import '../core/utils/date_utils.dart';
import '../core/utils/id_utils.dart';
import '../models/adherence_stats.dart';
import '../models/dose_record.dart';
import '../models/medication_schedule.dart';
import '../models/medicine.dart';

/// Pure Dart scheduling & adherence calculation engine.
/// Keeping this free of Flutter/SQLite dependencies makes it fully unit-testable.
class DoseSchedulerService {
  const DoseSchedulerService();

  /// Generates sorted [DoseSlot] occurrences for [date] by merging active
  /// schedules with persisted [DoseRecord] entries.
  ///
  /// Also preserves historical [DoseRecord] rows on [date] whose schedule or
  /// medicine was later edited or archived.
  List<DoseSlot> buildSlotsForDate({
    required DateTime date,
    required List<Medicine> medicines,
    required List<MedicationSchedule> schedules,
    required List<DoseRecord> records,
    required DateTime now,
  }) {
    final day = AppDateUtils.dateOnly(date);
    final dateKey = AppDateUtils.toDateKey(day);

    final medById = <int, Medicine>{
      for (final m in medicines)
        if (m.id != null) m.id!: m,
    };

    final recordByKey = <String, DoseRecord>{};
    for (final r in records) {
      if (r.scheduledDateKey == dateKey) {
        recordByKey[r.doseKey] = r;
      }
    }

    final slots = <DoseSlot>[];
    final includedKeys = <String>{};

    for (final schedule in schedules) {
      if (schedule.id == null) continue;
      final med = medById[schedule.medicineId];
      if (med == null || med.id == null) continue;
      if (!med.isActiveOn(day)) continue;
      if (!schedule.appliesToDate(day)) continue;

      final uniqueTimes = schedule.times.toSet().toList()..sort();
      for (final timeStr in uniqueTimes) {
        final (hour, minute) = AppDateUtils.parseTimeHHmm(timeStr);
        final scheduledAt =
            DateTime(day.year, day.month, day.day, hour, minute);
        final doseKey = IdUtils.buildDoseKey(
          scheduleId: schedule.id!,
          dateKey: dateKey,
          timeHHmm: timeStr,
        );
        final record = recordByKey[doseKey];
        final status = record != null
            ? record.effectiveStatusAt(now)
            : (now.isAfter(scheduledAt.add(AppConstants.missedWindow))
                ? DoseStatus.missed
                : DoseStatus.pending);

        slots.add(
          DoseSlot(
            doseKey: doseKey,
            medicineId: med.id!,
            scheduleId: schedule.id!,
            medicineName: med.name,
            dosage: med.dosage,
            medicineType: med.type,
            instructions: med.instructions,
            colorValue: med.colorValue,
            isDemo: med.isDemo,
            unitsPerDose: med.unitsPerDose,
            availableStock: med.availableStock,
            refillThreshold: med.refillThreshold,
            scheduledDateKey: dateKey,
            scheduledTimeHHmm: timeStr,
            scheduledAt: scheduledAt,
            record: record,
            status: status,
          ),
        );
        includedKeys.add(doseKey);
      }
    }

    // Include persisted records on this date that no longer match an active schedule
    // (e.g., archived medicine or updated schedule time) so history is preserved.
    for (final r in recordByKey.values) {
      if (includedKeys.contains(r.doseKey)) continue;
      final med = medById[r.medicineId];
      slots.add(
        DoseSlot(
          doseKey: r.doseKey,
          medicineId: r.medicineId,
          scheduleId: r.scheduleId ?? -1,
          medicineName: r.medicineName,
          dosage: r.dosage,
          medicineType: r.medicineType,
          instructions: med?.instructions ?? '',
          colorValue: r.colorValue,
          isDemo: r.isDemo,
          unitsPerDose: med?.unitsPerDose ?? 1,
          availableStock: med?.availableStock ?? 0,
          refillThreshold: med?.refillThreshold ?? 0,
          scheduledDateKey: r.scheduledDateKey,
          scheduledTimeHHmm: r.scheduledTimeHHmm,
          scheduledAt: r.scheduledAt,
          record: r,
          status: r.effectiveStatusAt(now),
        ),
      );
    }

    slots.sort((a, b) {
      final timeCmp = a.scheduledAt.compareTo(b.scheduledAt);
      if (timeCmp != 0) return timeCmp;
      return a.medicineName
          .toLowerCase()
          .compareTo(b.medicineName.toLowerCase());
    });
    return slots;
  }

  /// Calculates breakdown for a list of slots.
  AdherenceBreakdown breakdownFromSlots(Iterable<DoseSlot> slots) {
    var scheduled = 0;
    var taken = 0;
    var pending = 0;
    var skipped = 0;
    var missed = 0;

    for (final slot in slots) {
      scheduled++;
      switch (slot.status) {
        case DoseStatus.taken:
          taken++;
          break;
        case DoseStatus.pending:
          pending++;
          break;
        case DoseStatus.skipped:
          skipped++;
          break;
        case DoseStatus.missed:
          missed++;
          break;
      }
    }
    return AdherenceBreakdown(
      scheduled: scheduled,
      taken: taken,
      pending: pending,
      skipped: skipped,
      missed: missed,
    );
  }

  /// Returns the next upcoming pending reminder slot from today onwards (up to 7 days).
  DoseSlot? findUpcomingReminder({
    required List<Medicine> medicines,
    required List<MedicationSchedule> schedules,
    required List<DoseRecord> records,
    required DateTime now,
  }) {
    final today = AppDateUtils.dateOnly(now);
    for (var offset = 0; offset < 7; offset++) {
      final date = today.add(Duration(days: offset));
      final slots = buildSlotsForDate(
        date: date,
        medicines: medicines,
        schedules: schedules,
        records: records,
        now: now,
      );
      for (final slot in slots) {
        if (slot.status != DoseStatus.pending) continue;
        final effectiveTime =
            slot.snoozedUntil != null && slot.snoozedUntil!.isAfter(now)
                ? slot.snoozedUntil!
                : slot.scheduledAt;
        if (!effectiveTime.isBefore(now.subtract(AppConstants.missedWindow))) {
          return slot;
        }
      }
    }
    return null;
  }

  /// Computes future scheduled notification occurrences within [horizonDays].
  List<ScheduledNotificationOccurrence> buildUpcomingOccurrences({
    required List<Medicine> medicines,
    required List<MedicationSchedule> schedules,
    required DateTime now,
    int horizonDays = AppConstants.notificationHorizonDays,
  }) {
    final medById = <int, Medicine>{
      for (final m in medicines)
        if (m.id != null && !m.isArchived) m.id!: m,
    };

    final occurrences = <ScheduledNotificationOccurrence>[];
    final today = AppDateUtils.dateOnly(now);

    for (var offset = 0; offset < horizonDays; offset++) {
      final day = today.add(Duration(days: offset));
      final dateKey = AppDateUtils.toDateKey(day);

      for (final schedule in schedules) {
        if (schedule.id == null ||
            !schedule.isActive ||
            !schedule.remindersEnabled) {
          continue;
        }
        final med = medById[schedule.medicineId];
        if (med == null || !med.isActiveOn(day)) continue;
        if (!schedule.appliesToDate(day)) continue;

        final uniqueTimes = schedule.times.toSet().toList()..sort();
        for (final timeStr in uniqueTimes) {
          final (hour, minute) = AppDateUtils.parseTimeHHmm(timeStr);
          final scheduledAt =
              DateTime(day.year, day.month, day.day, hour, minute);
          if (!scheduledAt.isAfter(now)) continue;

          final doseKey = IdUtils.buildDoseKey(
            scheduleId: schedule.id!,
            dateKey: dateKey,
            timeHHmm: timeStr,
          );
          occurrences.add(
            ScheduledNotificationOccurrence(
              notificationId: IdUtils.notificationIdFromKey(doseKey),
              doseKey: doseKey,
              medicineId: med.id!,
              scheduleId: schedule.id!,
              medicineName: med.name,
              dosage: med.dosage,
              medicineType: med.type,
              colorValue: med.colorValue,
              isDemo: med.isDemo,
              scheduledDateKey: dateKey,
              scheduledTimeHHmm: timeStr,
              scheduledAt: scheduledAt,
            ),
          );
        }
      }
    }

    occurrences.sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    return occurrences;
  }

  /// Builds full analytics summary for today, last 7 days, last 30 days, and
  /// per-medicine breakdown.
  AnalyticsSummary buildAnalytics({
    required List<Medicine> medicines,
    required List<MedicationSchedule> schedules,
    required List<DoseRecord> records,
    required DateTime now,
  }) {
    final today = AppDateUtils.dateOnly(now);

    final last30Points = <DailyAdherencePoint>[];
    final all30Slots = <DoseSlot>[];

    for (var i = 29; i >= 0; i--) {
      final date = today.subtract(Duration(days: i));
      final slots = buildSlotsForDate(
        date: date,
        medicines: medicines,
        schedules: schedules,
        records: records,
        now: now,
      );
      all30Slots.addAll(slots);
      last30Points.add(
        DailyAdherencePoint(
          date: date,
          breakdown: breakdownFromSlots(slots),
        ),
      );
    }

    final last7Points = last30Points.sublist(last30Points.length - 7);
    final todayBreakdown = last30Points.last.breakdown;

    AdherenceBreakdown sumBreakdowns(Iterable<DailyAdherencePoint> points) {
      var scheduled = 0;
      var taken = 0;
      var pending = 0;
      var skipped = 0;
      var missed = 0;
      for (final p in points) {
        scheduled += p.breakdown.scheduled;
        taken += p.breakdown.taken;
        pending += p.breakdown.pending;
        skipped += p.breakdown.skipped;
        missed += p.breakdown.missed;
      }
      return AdherenceBreakdown(
        scheduled: scheduled,
        taken: taken,
        pending: pending,
        skipped: skipped,
        missed: missed,
      );
    }

    final medMap = <int, Medicine>{
      for (final m in medicines)
        if (m.id != null) m.id!: m,
    };

    final groupedByMed = <int, List<DoseSlot>>{};
    for (final slot in all30Slots) {
      groupedByMed.putIfAbsent(slot.medicineId, () => []).add(slot);
    }

    final perMedicine = <MedicineAdherenceStat>[];
    for (final entry in groupedByMed.entries) {
      final med = medMap[entry.key];
      final sample = entry.value.first;
      perMedicine.add(
        MedicineAdherenceStat(
          medicineId: entry.key,
          medicineName: med?.name ?? sample.medicineName,
          dosage: med?.dosage ?? sample.dosage,
          colorValue: med?.colorValue ?? sample.colorValue,
          isDemo: med?.isDemo ?? sample.isDemo,
          isArchived: med?.isArchived ?? true,
          breakdown: breakdownFromSlots(entry.value),
        ),
      );
    }
    perMedicine.sort((a, b) {
      final aPct = a.breakdown.adherencePercent ?? -1;
      final bPct = b.breakdown.adherencePercent ?? -1;
      return bPct.compareTo(aPct);
    });

    return AnalyticsSummary(
      today: todayBreakdown,
      weekly: sumBreakdowns(last7Points),
      monthly: sumBreakdowns(last30Points),
      last7Days: last7Points,
      last30Days: last30Points,
      perMedicine: perMedicine,
    );
  }
}

class ScheduledNotificationOccurrence {
  final int notificationId;
  final String doseKey;
  final int medicineId;
  final int scheduleId;
  final String medicineName;
  final String dosage;
  final String medicineType;
  final int colorValue;
  final bool isDemo;
  final String scheduledDateKey;
  final String scheduledTimeHHmm;
  final DateTime scheduledAt;

  const ScheduledNotificationOccurrence({
    required this.notificationId,
    required this.doseKey,
    required this.medicineId,
    required this.scheduleId,
    required this.medicineName,
    required this.dosage,
    required this.medicineType,
    required this.colorValue,
    required this.isDemo,
    required this.scheduledDateKey,
    required this.scheduledTimeHHmm,
    required this.scheduledAt,
  });
}
