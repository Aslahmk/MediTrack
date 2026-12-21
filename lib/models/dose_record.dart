import '../core/constants/app_constants.dart';

enum DoseStatus { pending, taken, skipped, missed }

extension DoseStatusX on DoseStatus {
  String get label {
    switch (this) {
      case DoseStatus.pending:
        return 'Pending';
      case DoseStatus.taken:
        return 'Taken';
      case DoseStatus.skipped:
        return 'Skipped';
      case DoseStatus.missed:
        return 'Missed';
    }
  }

  static DoseStatus fromString(String value) {
    switch (value) {
      case 'taken':
        return DoseStatus.taken;
      case 'skipped':
        return DoseStatus.skipped;
      case 'missed':
        return DoseStatus.missed;
      default:
        return DoseStatus.pending;
    }
  }
}

class DoseRecord {
  final int? id;
  final String doseKey;
  final int medicineId;
  final int? scheduleId;

  /// Snapshot fields so medication history remains intact even if a medicine is
  /// edited, archived, or its schedule changes later.
  final String medicineName;
  final String dosage;
  final String medicineType;
  final int colorValue;
  final bool isDemo;
  final String scheduledDateKey;
  final String scheduledTimeHHmm;

  /// Stored as UTC ISO-8601 in SQLite, represented in local time in memory.
  final DateTime scheduledAt;
  final DateTime? recordedAt;
  final DoseStatus status;
  final bool stockDeducted;
  final double unitsDeducted;
  final String notes;
  final DateTime? snoozedUntil;
  final DateTime updatedAt;

  const DoseRecord({
    this.id,
    required this.doseKey,
    required this.medicineId,
    this.scheduleId,
    required this.medicineName,
    required this.dosage,
    required this.medicineType,
    required this.colorValue,
    this.isDemo = false,
    required this.scheduledDateKey,
    required this.scheduledTimeHHmm,
    required this.scheduledAt,
    this.recordedAt,
    required this.status,
    this.stockDeducted = false,
    this.unitsDeducted = 0,
    this.notes = '',
    this.snoozedUntil,
    required this.updatedAt,
  });

  /// Evaluates effective display status: a pending record whose 2-hour tracking
  /// window has elapsed is considered missed.
  DoseStatus effectiveStatusAt(DateTime now) {
    if (status == DoseStatus.pending &&
        now.isAfter(scheduledAt.add(AppConstants.missedWindow))) {
      return DoseStatus.missed;
    }
    return status;
  }

  /// Whether this dose should be included in adherence calculation.
  /// Excludes future pending doses whose tracking window has not elapsed.
  bool countsForAdherenceAt(DateTime now) {
    final effective = effectiveStatusAt(now);
    return effective == DoseStatus.taken ||
        effective == DoseStatus.missed ||
        effective == DoseStatus.skipped;
  }

  DoseRecord copyWith({
    int? id,
    String? doseKey,
    int? medicineId,
    int? scheduleId,
    String? medicineName,
    String? dosage,
    String? medicineType,
    int? colorValue,
    bool? isDemo,
    String? scheduledDateKey,
    String? scheduledTimeHHmm,
    DateTime? scheduledAt,
    DateTime? recordedAt,
    bool clearRecordedAt = false,
    DoseStatus? status,
    bool? stockDeducted,
    double? unitsDeducted,
    String? notes,
    DateTime? snoozedUntil,
    bool clearSnoozedUntil = false,
    DateTime? updatedAt,
  }) {
    return DoseRecord(
      id: id ?? this.id,
      doseKey: doseKey ?? this.doseKey,
      medicineId: medicineId ?? this.medicineId,
      scheduleId: scheduleId ?? this.scheduleId,
      medicineName: medicineName ?? this.medicineName,
      dosage: dosage ?? this.dosage,
      medicineType: medicineType ?? this.medicineType,
      colorValue: colorValue ?? this.colorValue,
      isDemo: isDemo ?? this.isDemo,
      scheduledDateKey: scheduledDateKey ?? this.scheduledDateKey,
      scheduledTimeHHmm: scheduledTimeHHmm ?? this.scheduledTimeHHmm,
      scheduledAt: scheduledAt ?? this.scheduledAt,
      recordedAt: clearRecordedAt ? null : (recordedAt ?? this.recordedAt),
      status: status ?? this.status,
      stockDeducted: stockDeducted ?? this.stockDeducted,
      unitsDeducted: unitsDeducted ?? this.unitsDeducted,
      notes: notes ?? this.notes,
      snoozedUntil:
          clearSnoozedUntil ? null : (snoozedUntil ?? this.snoozedUntil),
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'dose_key': doseKey,
        'medicine_id': medicineId,
        'schedule_id': scheduleId,
        'medicine_name': medicineName,
        'dosage': dosage,
        'medicine_type': medicineType,
        'color_value': colorValue,
        'is_demo': isDemo ? 1 : 0,
        'scheduled_date_key': scheduledDateKey,
        'scheduled_time_hhmm': scheduledTimeHHmm,
        'scheduled_at': scheduledAt.toUtc().toIso8601String(),
        'recorded_at': recordedAt?.toUtc().toIso8601String(),
        'status': status.name,
        'stock_deducted': stockDeducted ? 1 : 0,
        'units_deducted': unitsDeducted,
        'notes': notes,
        'snoozed_until': snoozedUntil?.toUtc().toIso8601String(),
        'updated_at': updatedAt.toUtc().toIso8601String(),
      };

  factory DoseRecord.fromMap(Map<String, Object?> map) => DoseRecord(
        id: map['id'] as int?,
        doseKey: map['dose_key'] as String,
        medicineId: map['medicine_id'] as int,
        scheduleId: map['schedule_id'] as int?,
        medicineName: map['medicine_name'] as String,
        dosage: map['dosage'] as String,
        medicineType: (map['medicine_type'] as String?) ?? 'Other',
        colorValue: (map['color_value'] as int?) ?? 0xFF0D9488,
        isDemo: (map['is_demo'] as int? ?? 0) == 1,
        scheduledDateKey: map['scheduled_date_key'] as String,
        scheduledTimeHHmm: map['scheduled_time_hhmm'] as String,
        scheduledAt: DateTime.parse(map['scheduled_at'] as String).toLocal(),
        recordedAt: map['recorded_at'] == null
            ? null
            : DateTime.parse(map['recorded_at'] as String).toLocal(),
        status: DoseStatusX.fromString(map['status'] as String),
        stockDeducted: (map['stock_deducted'] as int? ?? 0) == 1,
        unitsDeducted: (map['units_deducted'] as num? ?? 0).toDouble(),
        notes: (map['notes'] as String?) ?? '',
        snoozedUntil: map['snoozed_until'] == null
            ? null
            : DateTime.parse(map['snoozed_until'] as String).toLocal(),
        updatedAt: DateTime.parse(map['updated_at'] as String).toLocal(),
      );
}

/// View item combining a persisted [DoseRecord] (if any) with live schedule
/// metadata for a specific date/time occurrence.
class DoseSlot {
  final String doseKey;
  final int medicineId;
  final int scheduleId;
  final String medicineName;
  final String dosage;
  final String medicineType;
  final String instructions;
  final int colorValue;
  final bool isDemo;
  final double unitsPerDose;
  final double availableStock;
  final double refillThreshold;
  final String scheduledDateKey;
  final String scheduledTimeHHmm;
  final DateTime scheduledAt;
  final DoseRecord? record;
  final DoseStatus status;

  const DoseSlot({
    required this.doseKey,
    required this.medicineId,
    required this.scheduleId,
    required this.medicineName,
    required this.dosage,
    required this.medicineType,
    required this.instructions,
    required this.colorValue,
    required this.isDemo,
    required this.unitsPerDose,
    required this.availableStock,
    required this.refillThreshold,
    required this.scheduledDateKey,
    required this.scheduledTimeHHmm,
    required this.scheduledAt,
    required this.record,
    required this.status,
  });

  bool get isLowStock => availableStock <= refillThreshold;
  DateTime? get recordedAt => record?.recordedAt;
  DateTime? get snoozedUntil => record?.snoozedUntil;
  String get notes => record?.notes ?? '';
}
