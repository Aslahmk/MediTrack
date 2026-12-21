import '../core/utils/date_utils.dart';

enum ScheduleFrequency { daily, weekdays }

class MedicationSchedule {
  final int? id;
  final int medicineId;
  final ScheduleFrequency frequency;

  /// Weekdays using Dart convention: 1 = Monday ... 7 = Sunday.
  /// Used when [frequency] == [ScheduleFrequency.weekdays].
  final List<int> weekdays;

  /// Times stored as "HH:mm" strings (24-hour local time).
  final List<String> times;
  final DateTime startDate;
  final DateTime? endDate;
  final bool remindersEnabled;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  const MedicationSchedule({
    this.id,
    required this.medicineId,
    this.frequency = ScheduleFrequency.daily,
    this.weekdays = const [1, 2, 3, 4, 5, 6, 7],
    required this.times,
    required this.startDate,
    this.endDate,
    this.remindersEnabled = true,
    this.isActive = true,
    required this.createdAt,
    required this.updatedAt,
  });

  bool appliesToDate(DateTime date) {
    if (!isActive) return false;
    final day = AppDateUtils.dateOnly(date);
    final start = AppDateUtils.dateOnly(startDate);
    if (day.isBefore(start)) return false;
    if (endDate != null) {
      final end = AppDateUtils.dateOnly(endDate!);
      if (day.isAfter(end)) return false;
    }
    if (frequency == ScheduleFrequency.daily) return true;
    return weekdays.contains(day.weekday);
  }

  String get frequencySummary {
    if (frequency == ScheduleFrequency.daily) return 'Daily';
    if (weekdays.length == 7) return 'Every day';
    final sorted = [...weekdays]..sort();
    return sorted.map(AppDateUtils.weekdayLabel).join(', ');
  }

  String get timesSummary {
    final sorted = [...times]..sort();
    return sorted.map((t) {
      final (h, m) = AppDateUtils.parseTimeHHmm(t);
      return AppDateUtils.formatTimeOfDay(h, m);
    }).join(' • ');
  }

  MedicationSchedule copyWith({
    int? id,
    int? medicineId,
    ScheduleFrequency? frequency,
    List<int>? weekdays,
    List<String>? times,
    DateTime? startDate,
    DateTime? endDate,
    bool clearEndDate = false,
    bool? remindersEnabled,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return MedicationSchedule(
      id: id ?? this.id,
      medicineId: medicineId ?? this.medicineId,
      frequency: frequency ?? this.frequency,
      weekdays: weekdays ?? this.weekdays,
      times: times ?? this.times,
      startDate: startDate ?? this.startDate,
      endDate: clearEndDate ? null : (endDate ?? this.endDate),
      remindersEnabled: remindersEnabled ?? this.remindersEnabled,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toMap() {
    final sortedDays = [...weekdays]..sort();
    final sortedTimes = [...times]..sort();
    return {
      if (id != null) 'id': id,
      'medicine_id': medicineId,
      'frequency': frequency.name,
      'weekdays': sortedDays.join(','),
      'times': sortedTimes.join(','),
      'start_date': AppDateUtils.toDateKey(startDate),
      'end_date': endDate == null ? null : AppDateUtils.toDateKey(endDate!),
      'reminders_enabled': remindersEnabled ? 1 : 0,
      'is_active': isActive ? 1 : 0,
      'created_at': createdAt.toUtc().toIso8601String(),
      'updated_at': updatedAt.toUtc().toIso8601String(),
    };
  }

  factory MedicationSchedule.fromMap(Map<String, Object?> map) {
    final freqStr = (map['frequency'] as String?) ?? 'daily';
    final weekdaysStr = (map['weekdays'] as String?) ?? '';
    final timesStr = (map['times'] as String?) ?? '';
    return MedicationSchedule(
      id: map['id'] as int?,
      medicineId: map['medicine_id'] as int,
      frequency: freqStr == 'weekdays'
          ? ScheduleFrequency.weekdays
          : ScheduleFrequency.daily,
      weekdays: weekdaysStr.isEmpty
          ? const [1, 2, 3, 4, 5, 6, 7]
          : weekdaysStr
              .split(',')
              .where((e) => e.trim().isNotEmpty)
              .map((e) => int.parse(e.trim()))
              .toList(),
      times: timesStr
          .split(',')
          .where((e) => e.trim().isNotEmpty)
          .map((e) => e.trim())
          .toList(),
      startDate: DateTime.parse(map['start_date'] as String),
      endDate: map['end_date'] == null
          ? null
          : DateTime.parse(map['end_date'] as String),
      remindersEnabled: (map['reminders_enabled'] as int? ?? 1) == 1,
      isActive: (map['is_active'] as int? ?? 1) == 1,
      createdAt: DateTime.parse(map['created_at'] as String).toLocal(),
      updatedAt: DateTime.parse(map['updated_at'] as String).toLocal(),
    );
  }
}
