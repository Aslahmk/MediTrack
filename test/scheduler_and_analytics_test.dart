import 'package:flutter_test/flutter_test.dart';
import 'package:med_tracker/core/utils/date_utils.dart';
import 'package:med_tracker/core/utils/id_utils.dart';
import 'package:med_tracker/core/utils/validators.dart';
import 'package:med_tracker/models/dose_record.dart';
import 'package:med_tracker/models/medication_schedule.dart';
import 'package:med_tracker/models/medicine.dart';
import 'package:med_tracker/services/dose_scheduler_service.dart';

void main() {
  const scheduler = DoseSchedulerService();

  Medicine makeMed({
    int id = 1,
    String name = 'Test Med',
    DateTime? startDate,
    DateTime? endDate,
    double stock = 10,
    double threshold = 5,
    bool archived = false,
  }) {
    final now = DateTime(2026, 12, 21, 9, 0);
    return Medicine(
      id: id,
      name: name,
      dosage: '1 unit',
      type: 'Tablet',
      startDate: startDate ?? DateTime(2026, 12, 1),
      endDate: endDate,
      availableStock: stock,
      unitsPerDose: 1,
      refillThreshold: threshold,
      isArchived: archived,
      createdAt: now,
      updatedAt: now,
    );
  }

  MedicationSchedule makeSchedule({
    int id = 10,
    int medicineId = 1,
    ScheduleFrequency frequency = ScheduleFrequency.daily,
    List<int> weekdays = const [1, 2, 3, 4, 5, 6, 7],
    List<String> times = const ['08:00', '20:00'],
    DateTime? startDate,
    DateTime? endDate,
    bool remindersEnabled = true,
  }) {
    final now = DateTime(2026, 12, 21, 9, 0);
    return MedicationSchedule(
      id: id,
      medicineId: medicineId,
      frequency: frequency,
      weekdays: weekdays,
      times: times,
      startDate: startDate ?? DateTime(2026, 12, 1),
      endDate: endDate,
      remindersEnabled: remindersEnabled,
      createdAt: now,
      updatedAt: now,
    );
  }

  group('DoseSchedulerService — Scheduling', () {
    test('generates multiple daily doses in chronological order', () {
      final med = makeMed();
      final sched = makeSchedule(times: ['20:00', '08:00', '13:30']);
      final day = DateTime(2026, 12, 21);
      final now = DateTime(2026, 12, 21, 7, 0);

      final slots = scheduler.buildSlotsForDate(
        date: day,
        medicines: [med],
        schedules: [sched],
        records: const [],
        now: now,
      );

      expect(slots.length, 3);
      expect(slots.map((s) => s.scheduledTimeHHmm).toList(),
          ['08:00', '13:30', '20:00']);
      expect(slots.every((s) => s.status == DoseStatus.pending), isTrue);
    });

    test('deduplicates duplicate reminder times in same schedule', () {
      final med = makeMed();
      final sched = makeSchedule(times: ['08:00', '08:00', '20:00']);
      final slots = scheduler.buildSlotsForDate(
        date: DateTime(2026, 12, 21),
        medicines: [med],
        schedules: [sched],
        records: const [],
        now: DateTime(2026, 12, 21, 7, 0),
      );
      expect(slots.length, 2);
    });

    test('respects selected weekdays schedule', () {
      final med = makeMed();
      // 2026-12-21 is Monday (weekday 1)
      final sched = makeSchedule(
        frequency: ScheduleFrequency.weekdays,
        weekdays: [DateTime.tuesday, DateTime.thursday],
        times: ['09:00'],
      );

      final mondaySlots = scheduler.buildSlotsForDate(
        date: DateTime(2026, 12, 21),
        medicines: [med],
        schedules: [sched],
        records: const [],
        now: DateTime(2026, 12, 21, 7, 0),
      );
      final tuesdaySlots = scheduler.buildSlotsForDate(
        date: DateTime(2026, 12, 22),
        medicines: [med],
        schedules: [sched],
        records: const [],
        now: DateTime(2026, 12, 22, 7, 0),
      );

      expect(mondaySlots, isEmpty);
      expect(tuesdaySlots.length, 1);
    });

    test('respects end date and excludes archived medicines from future slots',
        () {
      final med = makeMed(endDate: DateTime(2026, 12, 20));
      final sched = makeSchedule(endDate: DateTime(2026, 12, 20));
      final afterEnd = scheduler.buildSlotsForDate(
        date: DateTime(2026, 12, 21),
        medicines: [med],
        schedules: [sched],
        records: const [],
        now: DateTime(2026, 12, 21, 9, 0),
      );
      expect(afterEnd, isEmpty);

      final archivedMed = makeMed(archived: true);
      final archivedSlots = scheduler.buildSlotsForDate(
        date: DateTime(2026, 12, 21),
        medicines: [archivedMed],
        schedules: [makeSchedule()],
        records: const [],
        now: DateTime(2026, 12, 21, 9, 0),
      );
      expect(archivedSlots, isEmpty);
    });

    test('preserves historical records even when medicine is archived', () {
      final archivedMed = makeMed(id: 5, archived: true);
      final date = DateTime(2026, 12, 18);
      final record = DoseRecord(
        doseKey: 's10_2026-12-18_08:00',
        medicineId: 5,
        scheduleId: 10,
        medicineName: 'Archived Med',
        dosage: '1 unit',
        medicineType: 'Tablet',
        colorValue: 0xFF0D9488,
        scheduledDateKey: '2026-12-18',
        scheduledTimeHHmm: '08:00',
        scheduledAt: DateTime(2026, 12, 18, 8, 0),
        recordedAt: DateTime(2026, 12, 18, 8, 5),
        status: DoseStatus.taken,
        updatedAt: DateTime(2026, 12, 18, 8, 5),
      );

      final slots = scheduler.buildSlotsForDate(
        date: date,
        medicines: [archivedMed],
        schedules: const [],
        records: [record],
        now: DateTime(2026, 12, 21, 9, 0),
      );

      expect(slots.length, 1);
      expect(slots.first.status, DoseStatus.taken);
      expect(slots.first.medicineName, 'Archived Med');
    });

    test(
        'excludes demo reminders with remindersEnabled=false from notifications',
        () {
      final med = makeMed();
      final schedOff = makeSchedule(remindersEnabled: false);
      final occ = scheduler.buildUpcomingOccurrences(
        medicines: [med],
        schedules: [schedOff],
        now: DateTime(2026, 12, 21, 7, 0),
      );
      expect(occ, isEmpty);
    });
  });

  group('DoseSchedulerService — Adherence & Missed Window', () {
    test('marks unrecorded dose as missed only after 2-hour window elapses',
        () {
      final med = makeMed();
      final sched = makeSchedule(times: ['08:00']);
      final day = DateTime(2026, 12, 21);

      final withinWindow = scheduler.buildSlotsForDate(
        date: day,
        medicines: [med],
        schedules: [sched],
        records: const [],
        now: DateTime(2026, 12, 21, 9, 59),
      );
      expect(withinWindow.first.status, DoseStatus.pending);

      final afterWindow = scheduler.buildSlotsForDate(
        date: day,
        medicines: [med],
        schedules: [sched],
        records: const [],
        now: DateTime(2026, 12, 21, 10, 1),
      );
      expect(afterWindow.first.status, DoseStatus.missed);
    });

    test('excludes future pending doses from adherence calculation', () {
      final med = makeMed();
      final sched = makeSchedule(times: ['08:00', '20:00']);
      final day = DateTime(2026, 12, 21);
      final takenRecord = DoseRecord(
        doseKey: IdUtils.buildDoseKey(
          scheduleId: 10,
          dateKey: '2026-12-21',
          timeHHmm: '08:00',
        ),
        medicineId: 1,
        scheduleId: 10,
        medicineName: 'Test Med',
        dosage: '1 unit',
        medicineType: 'Tablet',
        colorValue: 0xFF0D9488,
        scheduledDateKey: '2026-12-21',
        scheduledTimeHHmm: '08:00',
        scheduledAt: DateTime(2026, 12, 21, 8, 0),
        recordedAt: DateTime(2026, 12, 21, 8, 10),
        status: DoseStatus.taken,
        updatedAt: DateTime(2026, 12, 21, 8, 10),
      );

      final slots = scheduler.buildSlotsForDate(
        date: day,
        medicines: [med],
        schedules: [sched],
        records: [takenRecord],
        now: DateTime(2026, 12, 21, 12, 0),
      );
      final breakdown = scheduler.breakdownFromSlots(slots);

      expect(breakdown.scheduled, 2);
      expect(breakdown.taken, 1);
      expect(breakdown.pending, 1);
      expect(breakdown.eligibleCount, 1);
      expect(breakdown.adherencePercent, 100.0);
    });

    test('handles empty analytics dataset without errors', () {
      final summary = scheduler.buildAnalytics(
        medicines: const [],
        schedules: const [],
        records: const [],
        now: DateTime(2026, 12, 21, 12, 0),
      );
      expect(summary.today.scheduled, 0);
      expect(summary.today.adherencePercent, isNull);
      expect(summary.weekly.adherenceRatio, 0);
      expect(summary.last7Days.length, 7);
      expect(summary.last30Days.length, 30);
      expect(summary.perMedicine, isEmpty);
    });
  });

  group('ID, Stock & Validator helpers', () {
    test('builds deterministic unique dose keys and notification IDs', () {
      final k1 = IdUtils.buildDoseKey(
        scheduleId: 10,
        dateKey: '2026-12-21',
        timeHHmm: '08:00',
      );
      final k2 = IdUtils.buildDoseKey(
        scheduleId: 10,
        dateKey: '2026-12-21',
        timeHHmm: '20:00',
      );
      expect(k1, isNot(equals(k2)));
      expect(IdUtils.notificationIdFromKey(k1),
          equals(IdUtils.notificationIdFromKey(k1)));
      expect(IdUtils.notificationIdFromKey(k1),
          isNot(equals(IdUtils.snoozeNotificationId(k1))));
      expect(IdUtils.notificationIdFromKey(k1), greaterThan(0));
    });

    test('detects low stock properly', () {
      expect(makeMed(stock: 5, threshold: 5).isLowStock, isTrue);
      expect(makeMed(stock: 3, threshold: 5).isLowStock, isTrue);
      expect(makeMed(stock: 6, threshold: 5).isLowStock, isFalse);
      expect(
          makeMed(stock: 2, threshold: 5, archived: true).isLowStock, isFalse);
    });

    test('validates required and numeric inputs', () {
      expect(AppValidators.requiredText('', field: 'Name'), isNotNull);
      expect(AppValidators.requiredText('Alpha', field: 'Name'), isNull);
      expect(AppValidators.nonNegativeNumber('-1'), isNotNull);
      expect(AppValidators.nonNegativeNumber('0'), isNull);
      expect(AppValidators.positiveNumber('0'), isNotNull);
      expect(AppValidators.positiveNumber('1.5'), isNull);
      expect(AppDateUtils.formatStock(10.0), '10');
      expect(AppDateUtils.formatStock(10.5), '10.5');
    });
  });
}
