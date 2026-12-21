import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../core/constants/app_constants.dart';
import '../core/utils/id_utils.dart';
import '../models/dose_record.dart';
import '../models/medication_schedule.dart';
import '../models/medicine.dart';
import '../repositories/dose_repository.dart';
import 'dose_scheduler_service.dart';

/// Top-level background entry point invoked by Android when the user taps
/// Taken, Skip, or Snooze while the app is backgrounded or terminated.
@pragma('vm:entry-point')
Future<void> notificationTapBackground(NotificationResponse response) async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.handleActionResponse(
    response,
    isBackground: true,
  );
}

class NotificationPermissionStatus {
  final bool notificationsGranted;
  final bool exactAlarmGranted;
  final String timezoneName;

  const NotificationPermissionStatus({
    required this.notificationsGranted,
    required this.exactAlarmGranted,
    required this.timezoneName,
  });
}

class NotificationPayload {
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
  final String scheduledAtIso;

  const NotificationPayload({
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
    required this.scheduledAtIso,
  });

  String encode() => jsonEncode({
        'doseKey': doseKey,
        'medicineId': medicineId,
        'scheduleId': scheduleId,
        'medicineName': medicineName,
        'dosage': dosage,
        'medicineType': medicineType,
        'colorValue': colorValue,
        'isDemo': isDemo,
        'scheduledDateKey': scheduledDateKey,
        'scheduledTimeHHmm': scheduledTimeHHmm,
        'scheduledAtIso': scheduledAtIso,
      });

  static NotificationPayload? tryDecode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return NotificationPayload(
        doseKey: map['doseKey'] as String,
        medicineId: map['medicineId'] as int,
        scheduleId: map['scheduleId'] as int,
        medicineName: map['medicineName'] as String,
        dosage: map['dosage'] as String,
        medicineType: (map['medicineType'] as String?) ?? 'Other',
        colorValue: (map['colorValue'] as int?) ?? 0xFF0D9488,
        isDemo: (map['isDemo'] as bool?) ?? false,
        scheduledDateKey: map['scheduledDateKey'] as String,
        scheduledTimeHHmm: map['scheduledTimeHHmm'] as String,
        scheduledAtIso: map['scheduledAtIso'] as String,
      );
    } catch (_) {
      return null;
    }
  }
}

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  final DoseSchedulerService _scheduler = const DoseSchedulerService();

  bool _initialized = false;
  String _timezoneName = 'UTC';

  /// Emits route/payload events when the user taps a notification body in UI.
  final StreamController<String?> _tapStreamController =
      StreamController<String?>.broadcast();
  Stream<String?> get onNotificationTap => _tapStreamController.stream;

  /// Emits whenever a notification action mutates database state in foreground.
  final StreamController<void> _dataChangedController =
      StreamController<void>.broadcast();
  Stream<void> get onDataChanged => _dataChangedController.stream;

  String? pendingInitialRoute;

  static Future<void> _ensureTimeZoneInitialized() async {
    tz_data.initializeTimeZones();
    try {
      final name = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(name));
      instance._timezoneName = name;
    } catch (_) {
      tz.setLocalLocation(tz.UTC);
      instance._timezoneName = 'UTC';
    }
  }

  Future<void> initialize() async {
    if (_initialized) return;
    await _ensureTimeZoneInitialized();

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidSettings);

    await _plugin.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (response) async {
        await handleActionResponse(response, isBackground: false);
      },
      onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
    );

    if (Platform.isAndroid) {
      await _createChannels();
      final launchDetails = await _plugin.getNotificationAppLaunchDetails();
      if (launchDetails?.didNotificationLaunchApp == true &&
          launchDetails?.notificationResponse != null) {
        final resp = launchDetails!.notificationResponse!;
        if (resp.actionId == null || resp.actionId!.isEmpty) {
          pendingInitialRoute = '/home';
        }
      }
    }

    _initialized = true;
  }

  Future<void> _createChannels() async {
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android == null) return;

    await android.createNotificationChannel(
      const AndroidNotificationChannel(
        AppConstants.reminderChannelId,
        AppConstants.reminderChannelName,
        description: AppConstants.reminderChannelDescription,
        importance: Importance.high,
        playSound: true,
        enableVibration: true,
      ),
    );
    await android.createNotificationChannel(
      const AndroidNotificationChannel(
        AppConstants.testChannelId,
        AppConstants.testChannelName,
        description: AppConstants.testChannelDescription,
        importance: Importance.high,
        playSound: true,
        enableVibration: true,
      ),
    );
  }

  Future<NotificationPermissionStatus> getPermissionStatus() async {
    if (!Platform.isAndroid) {
      return NotificationPermissionStatus(
        notificationsGranted: true,
        exactAlarmGranted: true,
        timezoneName: _timezoneName,
      );
    }
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final notifGranted = await android?.areNotificationsEnabled() ?? false;
    final exactGranted =
        await android?.canScheduleExactNotifications() ?? false;
    return NotificationPermissionStatus(
      notificationsGranted: notifGranted,
      exactAlarmGranted: exactGranted,
      timezoneName: _timezoneName,
    );
  }

  Future<NotificationPermissionStatus> requestPermissions() async {
    if (!Platform.isAndroid) {
      return getPermissionStatus();
    }
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await android?.requestNotificationsPermission();
    try {
      await android?.requestExactAlarmsPermission();
    } catch (e) {
      debugPrint('Exact alarm permission request unavailable: $e');
    }
    return getPermissionStatus();
  }

  AndroidNotificationDetails _reminderDetails({
    required bool soundEnabled,
    required bool vibrationEnabled,
    required int snoozeMinutes,
  }) {
    return AndroidNotificationDetails(
      AppConstants.reminderChannelId,
      AppConstants.reminderChannelName,
      channelDescription: AppConstants.reminderChannelDescription,
      importance: Importance.high,
      priority: Priority.high,
      playSound: soundEnabled,
      enableVibration: vibrationEnabled,
      category: AndroidNotificationCategory.reminder,
      visibility: NotificationVisibility.public,
      actions: <AndroidNotificationAction>[
        const AndroidNotificationAction(
          AppConstants.actionTaken,
          'Taken',
          showsUserInterface: false,
          cancelNotification: true,
        ),
        const AndroidNotificationAction(
          AppConstants.actionSkip,
          'Skip',
          showsUserInterface: false,
          cancelNotification: true,
        ),
        AndroidNotificationAction(
          AppConstants.actionSnooze,
          'Snooze ${snoozeMinutes}m',
          showsUserInterface: false,
          cancelNotification: true,
        ),
      ],
    );
  }

  Future<void> showTestNotification({
    bool soundEnabled = true,
    bool vibrationEnabled = true,
  }) async {
    if (!_initialized) await initialize();
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        AppConstants.testChannelId,
        AppConstants.testChannelName,
        channelDescription: AppConstants.testChannelDescription,
        importance: Importance.high,
        priority: Priority.high,
        playSound: soundEnabled,
        enableVibration: vibrationEnabled,
      ),
    );
    await _plugin.show(
      IdUtils.testNotificationId,
      'MediTrack Test Reminder',
      'Local notifications are configured on this device.',
      details,
    );
  }

  Future<void> cancelAllReminders() async {
    if (!_initialized) await initialize();
    await _plugin.cancelAll();
  }

  Future<void> cancelDoseNotification(String doseKey) async {
    if (!_initialized) await initialize();
    await _plugin.cancel(IdUtils.notificationIdFromKey(doseKey));
    await _plugin.cancel(IdUtils.snoozeNotificationId(doseKey));
  }

  Future<void> scheduleSnoozeNotification({
    required NotificationPayload payload,
    required int snoozeMinutes,
    bool soundEnabled = true,
    bool vibrationEnabled = true,
  }) async {
    if (!_initialized) await initialize();
    final snoozeTime = tz.TZDateTime.now(tz.local).add(
      Duration(minutes: snoozeMinutes),
    );
    final status = await getPermissionStatus();
    final mode = status.exactAlarmGranted
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;

    await _plugin.zonedSchedule(
      IdUtils.snoozeNotificationId(payload.doseKey),
      'Snoozed: ${payload.medicineName}',
      '${payload.dosage} • Reminder postponed by $snoozeMinutes min',
      snoozeTime,
      NotificationDetails(
        android: _reminderDetails(
          soundEnabled: soundEnabled,
          vibrationEnabled: vibrationEnabled,
          snoozeMinutes: snoozeMinutes,
        ),
      ),
      androidScheduleMode: mode,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      payload: payload.encode(),
    );
  }

  /// Cancels all scheduled reminders and recreates valid future reminders
  /// for the next [AppConstants.notificationHorizonDays] days.
  ///
  /// Uses exact scheduling when permitted, otherwise falls back cleanly to
  /// inexactAllowWhileIdle.
  Future<int> rescheduleAll({
    required List<Medicine> medicines,
    required List<MedicationSchedule> schedules,
    required bool notificationsEnabled,
    required int snoozeMinutes,
    required bool soundEnabled,
    required bool vibrationEnabled,
  }) async {
    if (!_initialized) await initialize();
    await _plugin.cancelAll();

    if (!notificationsEnabled) return 0;

    final status = await getPermissionStatus();
    if (!status.notificationsGranted) return 0;

    final mode = status.exactAlarmGranted
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;

    final now = DateTime.now();
    final occurrences = _scheduler.buildUpcomingOccurrences(
      medicines: medicines,
      schedules: schedules,
      now: now,
    );

    // Cap to avoid exceeding Android AlarmManager limits (OEM limits vary around 100-500).
    const maxScheduled = 80;
    final toSchedule = occurrences.take(maxScheduled).toList();

    final details = NotificationDetails(
      android: _reminderDetails(
        soundEnabled: soundEnabled,
        vibrationEnabled: vibrationEnabled,
        snoozeMinutes: snoozeMinutes,
      ),
    );

    var scheduledCount = 0;
    for (final occ in toSchedule) {
      final tzTime = tz.TZDateTime.from(occ.scheduledAt, tz.local);
      if (!tzTime.isAfter(tz.TZDateTime.now(tz.local))) continue;

      final payload = NotificationPayload(
        doseKey: occ.doseKey,
        medicineId: occ.medicineId,
        scheduleId: occ.scheduleId,
        medicineName: occ.medicineName,
        dosage: occ.dosage,
        medicineType: occ.medicineType,
        colorValue: occ.colorValue,
        isDemo: occ.isDemo,
        scheduledDateKey: occ.scheduledDateKey,
        scheduledTimeHHmm: occ.scheduledTimeHHmm,
        scheduledAtIso: occ.scheduledAt.toUtc().toIso8601String(),
      );

      try {
        await _plugin.zonedSchedule(
          occ.notificationId,
          occ.isDemo ? '[DEMO] ${occ.medicineName}' : occ.medicineName,
          '${occ.dosage} • Scheduled for ${occ.scheduledTimeHHmm}',
          tzTime,
          details,
          androidScheduleMode: mode,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
          payload: payload.encode(),
        );
        scheduledCount++;
      } catch (e) {
        debugPrint('Failed to schedule notification ${occ.doseKey}: $e');
      }
    }

    return scheduledCount;
  }

  static Future<void> handleActionResponse(
    NotificationResponse response, {
    required bool isBackground,
  }) async {
    final actionId = response.actionId ?? '';
    final payload = NotificationPayload.tryDecode(response.payload);

    if (actionId.isEmpty) {
      // Body tap: navigate to Home schedule.
      if (!isBackground) {
        instance._tapStreamController.add('/home');
      } else {
        instance.pendingInitialRoute = '/home';
      }
      return;
    }

    if (payload == null) return;

    await _ensureTimeZoneInitialized();
    final doseRepo = DoseRepository();
    final scheduledAt = DateTime.parse(payload.scheduledAtIso).toLocal();

    if (actionId == AppConstants.actionTaken) {
      await doseRepo.recordDoseStatus(
        doseKey: payload.doseKey,
        medicineId: payload.medicineId,
        scheduleId: payload.scheduleId,
        medicineName: payload.medicineName,
        dosage: payload.dosage,
        medicineType: payload.medicineType,
        colorValue: payload.colorValue,
        isDemo: payload.isDemo,
        scheduledDateKey: payload.scheduledDateKey,
        scheduledTimeHHmm: payload.scheduledTimeHHmm,
        scheduledAt: scheduledAt,
        status: DoseStatus.taken,
        recordedAt: DateTime.now(),
        notes: 'Recorded from notification',
      );
      if (!isBackground) {
        await instance.cancelDoseNotification(payload.doseKey);
        instance._dataChangedController.add(null);
      }
    } else if (actionId == AppConstants.actionSkip) {
      await doseRepo.recordDoseStatus(
        doseKey: payload.doseKey,
        medicineId: payload.medicineId,
        scheduleId: payload.scheduleId,
        medicineName: payload.medicineName,
        dosage: payload.dosage,
        medicineType: payload.medicineType,
        colorValue: payload.colorValue,
        isDemo: payload.isDemo,
        scheduledDateKey: payload.scheduledDateKey,
        scheduledTimeHHmm: payload.scheduledTimeHHmm,
        scheduledAt: scheduledAt,
        status: DoseStatus.skipped,
        recordedAt: DateTime.now(),
        notes: 'Skipped from notification',
      );
      if (!isBackground) {
        await instance.cancelDoseNotification(payload.doseKey);
        instance._dataChangedController.add(null);
      }
    } else if (actionId == AppConstants.actionSnooze) {
      final prefs = await SharedPreferences.getInstance();
      final snoozeMinutes = prefs.getInt(AppConstants.prefSnoozeMinutes) ??
          AppConstants.defaultSnoozeMinutes;
      final sound = prefs.getBool(AppConstants.prefSoundEnabled) ?? true;
      final vibration =
          prefs.getBool(AppConstants.prefVibrationEnabled) ?? true;
      final snoozedUntil = DateTime.now().add(Duration(minutes: snoozeMinutes));

      await doseRepo.snoozeDose(
        doseKey: payload.doseKey,
        medicineId: payload.medicineId,
        scheduleId: payload.scheduleId,
        medicineName: payload.medicineName,
        dosage: payload.dosage,
        medicineType: payload.medicineType,
        colorValue: payload.colorValue,
        isDemo: payload.isDemo,
        scheduledDateKey: payload.scheduledDateKey,
        scheduledTimeHHmm: payload.scheduledTimeHHmm,
        scheduledAt: scheduledAt,
        snoozedUntil: snoozedUntil,
      );

      if (!instance._initialized) {
        await instance.initialize();
      }
      await instance.scheduleSnoozeNotification(
        payload: payload,
        snoozeMinutes: snoozeMinutes,
        soundEnabled: sound,
        vibrationEnabled: vibration,
      );
      if (!isBackground) {
        instance._dataChangedController.add(null);
      }
    }
  }
}
