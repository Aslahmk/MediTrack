import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/utils/date_utils.dart';
import '../database/database_helper.dart';
import '../models/adherence_stats.dart';
import '../models/dose_record.dart';
import '../models/medication_schedule.dart';
import '../models/medicine.dart';
import '../models/profile.dart';
import '../models/stock_movement.dart';
import '../repositories/dose_repository.dart';
import '../repositories/medicine_repository.dart';
import '../repositories/profile_repository.dart';
import '../repositories/schedule_repository.dart';
import '../repositories/settings_repository.dart';
import '../repositories/stock_repository.dart';
import '../services/demo_data_service.dart';
import '../services/dose_scheduler_service.dart';
import '../services/notification_service.dart';

/// Overridden in `main.dart` with the initialized SharedPreferences instance.
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('sharedPreferencesProvider must be overridden');
});

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => ProfileRepository(),
);

final medicineRepositoryProvider = Provider<MedicineRepository>(
  (ref) => MedicineRepository(),
);

final scheduleRepositoryProvider = Provider<ScheduleRepository>(
  (ref) => ScheduleRepository(),
);

final doseRepositoryProvider = Provider<DoseRepository>(
  (ref) => DoseRepository(),
);

final stockRepositoryProvider = Provider<StockRepository>(
  (ref) => StockRepository(),
);

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => SettingsRepository(ref.watch(sharedPreferencesProvider)),
);

final doseSchedulerServiceProvider = Provider<DoseSchedulerService>(
  (ref) => const DoseSchedulerService(),
);

final notificationServiceProvider = Provider<NotificationService>(
  (ref) => NotificationService.instance,
);

final demoDataServiceProvider = Provider<DemoDataService>(
  (ref) => DemoDataService(
    medicineRepo: ref.watch(medicineRepositoryProvider),
    scheduleRepo: ref.watch(scheduleRepositoryProvider),
    doseRepo: ref.watch(doseRepositoryProvider),
  ),
);

/// Settings state notifier persisted via SharedPreferences.
class SettingsNotifier extends StateNotifier<AppSettings> {
  final SettingsRepository _repo;

  SettingsNotifier(this._repo) : super(_repo.load());

  Future<void> completeOnboarding() async {
    await _repo.setOnboardingComplete(true);
    state = state.copyWith(onboardingComplete: true);
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    await _repo.setThemeMode(mode);
    state = state.copyWith(themeMode: mode);
  }

  Future<void> setNotificationsEnabled(bool enabled) async {
    await _repo.setNotificationsEnabled(enabled);
    state = state.copyWith(notificationsEnabled: enabled);
  }

  Future<void> setSnoozeMinutes(int minutes) async {
    await _repo.setSnoozeMinutes(minutes);
    state = state.copyWith(snoozeMinutes: minutes);
  }

  Future<void> setSoundEnabled(bool enabled) async {
    await _repo.setSoundEnabled(enabled);
    state = state.copyWith(soundEnabled: enabled);
  }

  Future<void> setVibrationEnabled(bool enabled) async {
    await _repo.setVibrationEnabled(enabled);
    state = state.copyWith(vibrationEnabled: enabled);
  }

  Future<void> setDemoDataLoaded(bool loaded) async {
    await _repo.setDemoDataLoaded(loaded);
    state = state.copyWith(demoDataLoaded: loaded);
  }

  Future<void> resetAll() async {
    await _repo.resetAll();
    state = const AppSettings();
  }
}

final settingsProvider = StateNotifierProvider<SettingsNotifier, AppSettings>(
  (ref) => SettingsNotifier(ref.watch(settingsRepositoryProvider)),
);

/// User profile provider.
final profileProvider = FutureProvider<UserProfile?>((ref) async {
  return ref.watch(profileRepositoryProvider).getProfile();
});

/// Notification permission status provider.
final notificationPermissionProvider =
    FutureProvider<NotificationPermissionStatus>((ref) async {
  return ref.watch(notificationServiceProvider).getPermissionStatus();
});

/// Single revision counter bumped whenever SQLite data changes so all
/// derived providers (home, calendar, history, reports) stay in sync.
final dataRevisionProvider = StateProvider<int>((ref) => 0);

/// Core loaded dataset snapshot.
class AppDataSnapshot {
  final List<Medicine> medicines;
  final List<MedicationSchedule> schedules;
  final List<DoseRecord> doseRecords;

  const AppDataSnapshot({
    required this.medicines,
    required this.schedules,
    required this.doseRecords,
  });

  List<Medicine> get activeMedicines =>
      medicines.where((m) => !m.isArchived).toList();

  List<Medicine> get archivedMedicines =>
      medicines.where((m) => m.isArchived).toList();

  List<Medicine> get lowStockMedicines =>
      medicines.where((m) => m.isLowStock).toList();

  List<MedicationSchedule> schedulesForMedicine(int medicineId) =>
      schedules.where((s) => s.medicineId == medicineId).toList();
}

final appDataProvider = FutureProvider<AppDataSnapshot>((ref) async {
  ref.watch(dataRevisionProvider);
  final meds = await ref.watch(medicineRepositoryProvider).getAllMedicines();
  final schedules =
      await ref.watch(scheduleRepositoryProvider).getAllSchedules();
  final records = await ref.watch(doseRepositoryProvider).getAllDoseRecords();
  return AppDataSnapshot(
    medicines: meds,
    schedules: schedules,
    doseRecords: records,
  );
});

/// Dose slots for a given date.
final slotsForDateProvider =
    Provider.family<AsyncValue<List<DoseSlot>>, DateTime>((ref, date) {
  final dataAsync = ref.watch(appDataProvider);
  final scheduler = ref.watch(doseSchedulerServiceProvider);
  return dataAsync.whenData(
    (data) => scheduler.buildSlotsForDate(
      date: date,
      medicines: data.medicines,
      schedules: data.schedules,
      records: data.doseRecords,
      now: DateTime.now(),
    ),
  );
});

/// Today's slots.
final todaySlotsProvider = Provider<AsyncValue<List<DoseSlot>>>((ref) {
  final today = AppDateUtils.dateOnly(DateTime.now());
  return ref.watch(slotsForDateProvider(today));
});

/// Next upcoming pending reminder.
final upcomingReminderProvider = Provider<AsyncValue<DoseSlot?>>((ref) {
  final dataAsync = ref.watch(appDataProvider);
  final scheduler = ref.watch(doseSchedulerServiceProvider);
  return dataAsync.whenData(
    (data) => scheduler.findUpcomingReminder(
      medicines: data.medicines,
      schedules: data.schedules,
      records: data.doseRecords,
      now: DateTime.now(),
    ),
  );
});

/// Full analytics summary.
final analyticsSummaryProvider = Provider<AsyncValue<AnalyticsSummary>>((ref) {
  final dataAsync = ref.watch(appDataProvider);
  final scheduler = ref.watch(doseSchedulerServiceProvider);
  return dataAsync.whenData(
    (data) => scheduler.buildAnalytics(
      medicines: data.medicines,
      schedules: data.schedules,
      records: data.doseRecords,
      now: DateTime.now(),
    ),
  );
});

/// Stock movement history for a specific medicine.
final stockMovementsProvider =
    FutureProvider.family<List<StockMovement>, int>((ref, medicineId) async {
  ref.watch(dataRevisionProvider);
  return ref.watch(stockRepositoryProvider).getMovementsForMedicine(medicineId);
});

/// Centralized mutations controller coordinating DB writes + notifications.
class AppActionsController {
  final Ref _ref;

  AppActionsController(this._ref);

  void _bump() {
    _ref.read(dataRevisionProvider.notifier).state++;
  }

  Future<void> syncNotifications() async {
    final settings = _ref.read(settingsProvider);
    final meds = await _ref.read(medicineRepositoryProvider).getAllMedicines();
    final schedules =
        await _ref.read(scheduleRepositoryProvider).getAllSchedules();
    await _ref.read(notificationServiceProvider).rescheduleAll(
          medicines: meds,
          schedules: schedules,
          notificationsEnabled: settings.notificationsEnabled,
          snoozeMinutes: settings.snoozeMinutes,
          soundEnabled: settings.soundEnabled,
          vibrationEnabled: settings.vibrationEnabled,
        );
    _ref.invalidate(notificationPermissionProvider);
  }

  Future<void> saveProfile(String name) async {
    await _ref.read(profileRepositoryProvider).saveProfile(name);
    _ref.invalidate(profileProvider);
  }

  Future<void> completeOnboarding(String name) async {
    await _ref.read(profileRepositoryProvider).saveProfile(name);
    await _ref.read(settingsProvider.notifier).completeOnboarding();
    _ref.invalidate(profileProvider);
  }

  Future<Medicine> saveMedicineWithSchedules({
    required Medicine medicine,
    required List<MedicationSchedule> schedules,
  }) async {
    final medRepo = _ref.read(medicineRepositoryProvider);
    final schedRepo = _ref.read(scheduleRepositoryProvider);

    final Medicine saved;
    if (medicine.id == null) {
      saved = await medRepo.insertMedicine(medicine);
    } else {
      saved = await medRepo.updateMedicine(medicine);
    }

    await schedRepo.replaceSchedulesForMedicine(
      medicineId: saved.id!,
      schedules: schedules,
    );

    _bump();
    await syncNotifications();
    return saved;
  }

  Future<void> setMedicineArchived(int medicineId, bool archived) async {
    await _ref
        .read(medicineRepositoryProvider)
        .setArchived(medicineId, archived);
    _bump();
    await syncNotifications();
  }

  Future<void> deleteMedicine(int medicineId) async {
    await _ref.read(medicineRepositoryProvider).deleteMedicine(medicineId);
    _bump();
    await syncNotifications();
  }

  Future<DoseRecord> recordDoseStatus({
    required DoseSlot slot,
    required DoseStatus status,
    DateTime? recordedAt,
    String notes = '',
  }) async {
    final record = await _ref.read(doseRepositoryProvider).recordDoseStatus(
          doseKey: slot.doseKey,
          medicineId: slot.medicineId,
          scheduleId: slot.scheduleId > 0 ? slot.scheduleId : null,
          medicineName: slot.medicineName,
          dosage: slot.dosage,
          medicineType: slot.medicineType,
          colorValue: slot.colorValue,
          isDemo: slot.isDemo,
          scheduledDateKey: slot.scheduledDateKey,
          scheduledTimeHHmm: slot.scheduledTimeHHmm,
          scheduledAt: slot.scheduledAt,
          status: status,
          recordedAt: recordedAt,
          notes: notes,
        );

    if (status == DoseStatus.taken || status == DoseStatus.skipped) {
      await _ref
          .read(notificationServiceProvider)
          .cancelDoseNotification(slot.doseKey);
    }
    _bump();
    return record;
  }

  Future<void> snoozeDose(DoseSlot slot, {int? minutes}) async {
    final settings = _ref.read(settingsProvider);
    final snoozeMins = minutes ?? settings.snoozeMinutes;
    final snoozedUntil = DateTime.now().add(Duration(minutes: snoozeMins));

    await _ref.read(doseRepositoryProvider).snoozeDose(
          doseKey: slot.doseKey,
          medicineId: slot.medicineId,
          scheduleId: slot.scheduleId > 0 ? slot.scheduleId : null,
          medicineName: slot.medicineName,
          dosage: slot.dosage,
          medicineType: slot.medicineType,
          colorValue: slot.colorValue,
          isDemo: slot.isDemo,
          scheduledDateKey: slot.scheduledDateKey,
          scheduledTimeHHmm: slot.scheduledTimeHHmm,
          scheduledAt: slot.scheduledAt,
          snoozedUntil: snoozedUntil,
        );

    final payload = NotificationPayload(
      doseKey: slot.doseKey,
      medicineId: slot.medicineId,
      scheduleId: slot.scheduleId,
      medicineName: slot.medicineName,
      dosage: slot.dosage,
      medicineType: slot.medicineType,
      colorValue: slot.colorValue,
      isDemo: slot.isDemo,
      scheduledDateKey: slot.scheduledDateKey,
      scheduledTimeHHmm: slot.scheduledTimeHHmm,
      scheduledAtIso: slot.scheduledAt.toUtc().toIso8601String(),
    );

    await _ref.read(notificationServiceProvider).scheduleSnoozeNotification(
          payload: payload,
          snoozeMinutes: snoozeMins,
          soundEnabled: settings.soundEnabled,
          vibrationEnabled: settings.vibrationEnabled,
        );
    _bump();
  }

  Future<Medicine> recordRefill({
    required int medicineId,
    required double quantity,
    String note = '',
  }) async {
    final updated = await _ref.read(stockRepositoryProvider).recordRefill(
          medicineId: medicineId,
          quantity: quantity,
          note: note,
        );
    _bump();
    return updated;
  }

  Future<void> loadDemoData() async {
    await _ref.read(demoDataServiceProvider).loadDemoData();
    await _ref.read(settingsProvider.notifier).setDemoDataLoaded(true);
    _bump();
  }

  Future<void> clearDemoData() async {
    await _ref.read(demoDataServiceProvider).clearDemoData();
    await _ref.read(settingsProvider.notifier).setDemoDataLoaded(false);
    _bump();
    await syncNotifications();
  }

  Future<void> sendTestNotification() async {
    final settings = _ref.read(settingsProvider);
    await _ref.read(notificationServiceProvider).requestPermissions();
    await _ref.read(notificationServiceProvider).showTestNotification(
          soundEnabled: settings.soundEnabled,
          vibrationEnabled: settings.vibrationEnabled,
        );
    _ref.invalidate(notificationPermissionProvider);
  }

  Future<void> resetAllData() async {
    await _ref.read(notificationServiceProvider).cancelAllReminders();
    await DatabaseHelper.instance.resetAllData();
    await _ref.read(settingsProvider.notifier).resetAll();
    _ref.invalidate(profileProvider);
    _ref.invalidate(notificationPermissionProvider);
    _bump();
  }

  void refreshFromExternalChange() {
    _bump();
  }
}

final appActionsProvider = Provider<AppActionsController>(
  (ref) => AppActionsController(ref),
);
