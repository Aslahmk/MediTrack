import '../core/utils/date_utils.dart';
import '../core/utils/id_utils.dart';
import '../models/dose_record.dart';
import '../models/medication_schedule.dart';
import '../models/medicine.dart';
import '../repositories/dose_repository.dart';
import '../repositories/medicine_repository.dart';
import '../repositories/schedule_repository.dart';

/// Loads clearly-labeled fictional demo records for previewing dashboard,
/// calendar, history, refill warnings, and analytics.
///
/// Demo reminders are intentionally DISABLED by default so they never trigger
/// unexpected notifications for fictional entries.
class DemoDataService {
  final MedicineRepository _medicineRepo;
  final ScheduleRepository _scheduleRepo;
  final DoseRepository _doseRepo;

  DemoDataService({
    required MedicineRepository medicineRepo,
    required ScheduleRepository scheduleRepo,
    required DoseRepository doseRepo,
  })  : _medicineRepo = medicineRepo,
        _scheduleRepo = scheduleRepo,
        _doseRepo = doseRepo;

  Future<void> loadDemoData() async {
    final existing = await _medicineRepo.getAllMedicines();
    if (existing.any((m) => m.isDemo)) {
      return;
    }

    final now = DateTime.now();
    final today = AppDateUtils.dateOnly(now);
    final start = today.subtract(const Duration(days: 14));

    final sampleSpecs = [
      (
        medicine: Medicine(
          name: 'Sample-A Tablet',
          dosage: 'Illustrative 1 unit',
          type: 'Tablet',
          instructions: 'Fictional demo entry — reminders disabled',
          startDate: start,
          availableStock: 24,
          unitsPerDose: 1,
          refillThreshold: 6,
          notes: 'Demo record for previewing MediTrack features.',
          colorValue: 0xFF0D9488,
          isDemo: true,
          createdAt: now,
          updatedAt: now,
        ),
        frequency: ScheduleFrequency.daily,
        weekdays: const [1, 2, 3, 4, 5, 6, 7],
        times: const ['08:00', '20:00'],
      ),
      (
        medicine: Medicine(
          name: 'Sample-B Capsule',
          dosage: 'Illustrative 1 capsule',
          type: 'Capsule',
          instructions: 'Fictional demo entry — low stock example',
          startDate: start,
          availableStock: 4,
          unitsPerDose: 1,
          refillThreshold: 8,
          notes: 'Demo record demonstrating refill warning banners.',
          colorValue: 0xFF0284C7,
          isDemo: true,
          createdAt: now,
          updatedAt: now,
        ),
        frequency: ScheduleFrequency.daily,
        weekdays: const [1, 2, 3, 4, 5, 6, 7],
        times: const ['13:00'],
      ),
      (
        medicine: Medicine(
          name: 'Sample-C Drops',
          dosage: 'Illustrative 2 drops',
          type: 'Drops',
          instructions: 'Fictional demo entry — weekdays example',
          startDate: start,
          availableStock: 30,
          unitsPerDose: 2,
          refillThreshold: 10,
          notes: 'Demo record scheduled for Mon, Wed, Fri.',
          colorValue: 0xFF7C3AED,
          isDemo: true,
          createdAt: now,
          updatedAt: now,
        ),
        frequency: ScheduleFrequency.weekdays,
        weekdays: const [1, 3, 5],
        times: const ['19:00'],
      ),
    ];

    for (final spec in sampleSpecs) {
      final savedMed = await _medicineRepo.insertMedicine(spec.medicine);
      final savedSchedule = await _scheduleRepo.insertSchedule(
        MedicationSchedule(
          medicineId: savedMed.id!,
          frequency: spec.frequency,
          weekdays: spec.weekdays,
          times: spec.times,
          startDate: start,
          remindersEnabled: false, // Never auto-activate demo reminders!
          isActive: true,
          createdAt: now,
          updatedAt: now,
        ),
      );

      // Seed illustrative historical records for the past 10 days (not today).
      for (var d = 10; d >= 1; d--) {
        final day = today.subtract(Duration(days: d));
        if (!savedSchedule.appliesToDate(day)) continue;
        final dateKey = AppDateUtils.toDateKey(day);

        for (var ti = 0; ti < savedSchedule.times.length; ti++) {
          final timeStr = savedSchedule.times[ti];
          final (h, m) = AppDateUtils.parseTimeHHmm(timeStr);
          final scheduledAt = DateTime(day.year, day.month, day.day, h, m);
          final doseKey = IdUtils.buildDoseKey(
            scheduleId: savedSchedule.id!,
            dateKey: dateKey,
            timeHHmm: timeStr,
          );

          DoseStatus status;
          final pattern = (d + savedMed.id! + ti) % 9;
          if (pattern == 0) {
            status = DoseStatus.missed;
          } else if (pattern == 4) {
            status = DoseStatus.skipped;
          } else {
            status = DoseStatus.taken;
          }

          await _doseRepo.insertRawDoseRecord(
            DoseRecord(
              doseKey: doseKey,
              medicineId: savedMed.id!,
              scheduleId: savedSchedule.id,
              medicineName: savedMed.name,
              dosage: savedMed.dosage,
              medicineType: savedMed.type,
              colorValue: savedMed.colorValue,
              isDemo: true,
              scheduledDateKey: dateKey,
              scheduledTimeHHmm: timeStr,
              scheduledAt: scheduledAt,
              recordedAt: status == DoseStatus.missed
                  ? null
                  : scheduledAt.add(const Duration(minutes: 12)),
              status: status,
              stockDeducted: false,
              unitsDeducted: 0,
              notes: 'Demo historical record',
              updatedAt: now,
            ),
          );
        }
      }
    }
  }

  Future<void> clearDemoData() async {
    await _medicineRepo.deleteDemoMedicines();
  }
}
