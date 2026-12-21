import 'package:flutter/material.dart';

class AppConstants {
  AppConstants._();

  static const String appName = 'MediTrack';
  static const String appTagline =
      'Smart Medicine Reminder & Medication Tracker';
  static const String appVersion = '1.0.0';

  /// Doses remain pending until this duration after scheduled time.
  /// After this window elapses with no intake recorded, they are classified as missed.
  static const Duration missedWindow = Duration(hours: 2);

  /// Default reminder snooze interval in minutes.
  static const int defaultSnoozeMinutes = 15;
  static const List<int> snoozeOptionsMinutes = [5, 10, 15, 30, 60];

  /// How many days ahead to materialize local notifications.
  static const int notificationHorizonDays = 14;

  /// How many days back to check for missed doses on refresh.
  static const int historyLookbackDays = 90;

  /// Notification channel identifiers.
  static const String reminderChannelId = 'meditrack_reminders';
  static const String reminderChannelName = 'Medication Reminders';
  static const String reminderChannelDescription =
      'Scheduled reminders to help you track your existing medications.';
  static const String testChannelId = 'meditrack_test';
  static const String testChannelName = 'Test Notifications';
  static const String testChannelDescription =
      'Test notifications to verify reminder delivery on your device.';

  /// Notification action IDs.
  static const String actionTaken = 'ACTION_TAKEN';
  static const String actionSkip = 'ACTION_SKIP';
  static const String actionSnooze = 'ACTION_SNOOZE';

  /// SharedPreferences keys.
  static const String prefOnboardingComplete = 'onboarding_complete';
  static const String prefThemeMode = 'theme_mode';
  static const String prefNotificationsEnabled = 'notifications_enabled';
  static const String prefSnoozeMinutes = 'snooze_minutes';
  static const String prefSoundEnabled = 'sound_enabled';
  static const String prefVibrationEnabled = 'vibration_enabled';
  static const String prefDemoLoaded = 'demo_data_loaded';

  /// Medicine types.
  static const List<String> medicineTypes = [
    'Tablet',
    'Capsule',
    'Syrup',
    'Injection',
    'Drops',
    'Other',
  ];

  /// Curated accessible color palette for medicine tags.
  static const List<int> medicineColors = [
    0xFF0D9488, // Teal (Primary)
    0xFF0284C7, // Sky Blue
    0xFF4F46E5, // Indigo
    0xFF7C3AED, // Violet
    0xFFDB2777, // Rose
    0xFFD97706, // Amber
    0xFF059669, // Emerald
    0xFF475569, // Slate
  ];

  static const String medicalDisclaimer =
      'MediTrack is a personal medication tracking and reminder tool only. '
      'It does not diagnose conditions, prescribe medicines, recommend dosages, '
      'or replace advice from a qualified healthcare professional. Always follow '
      'your prescribed instructions and consult your doctor or pharmacist with '
      'any questions about missed doses or treatment.';

  static const String notificationLimitationNote =
      'Android battery optimization, Doze mode, force-stopping the app, or '
      'disabled exact-alarm permissions may delay or prevent scheduled reminders. '
      'MediTrack cannot guarantee exact notification delivery.';

  static const String missedWindowExplanation =
      'A scheduled dose is counted as Missed if no Taken or Skipped record is '
      'saved within 2 hours after its scheduled time.';

  static const String adherenceCalculationExplanation =
      'Adherence % = Taken ÷ (Taken + Missed + Skipped) × 100. '
      'Only doses whose 2-hour tracking window has elapsed or whose status has '
      'been finalized are included. Future pending doses are excluded.';

  static IconData medicineTypeIcon(String type) {
    switch (type) {
      case 'Tablet':
        return Icons.medication_rounded;
      case 'Capsule':
        return Icons.medication_liquid_outlined;
      case 'Syrup':
        return Icons.local_drink_rounded;
      case 'Injection':
        return Icons.vaccines_rounded;
      case 'Drops':
        return Icons.water_drop_rounded;
      default:
        return Icons.medical_services_rounded;
    }
  }
}
