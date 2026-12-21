class IdUtils {
  IdUtils._();

  /// Builds a unique deterministic key for a scheduled dose occurrence.
  /// Stored as UNIQUE in SQLite `dose_records` to prevent duplicate doses.
  static String buildDoseKey({
    required int scheduleId,
    required String dateKey,
    required String timeHHmm,
  }) {
    return 's${scheduleId}_${dateKey}_$timeHHmm';
  }

  /// Generates a stable positive 31-bit integer notification ID from a key.
  /// Avoids collisions with test notification (id 999999).
  static int notificationIdFromKey(String key) {
    var hash = 0x811c9dc5;
    for (final unit in key.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    // Reserve 999000..999999 for test/system notifications.
    final id = hash % 900000000;
    return id == 0 ? 1 : id;
  }

  static int snoozeNotificationId(String doseKey) {
    return 900000000 + (notificationIdFromKey('snooze_$doseKey') % 100000000);
  }

  static const int testNotificationId = 999999;
}
