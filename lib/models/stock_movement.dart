enum StockMovementType {
  initial,
  refill,
  intakeDeduction,
  intakeReversal,
  adjustment
}

extension StockMovementTypeX on StockMovementType {
  String get label {
    switch (this) {
      case StockMovementType.initial:
        return 'Initial stock';
      case StockMovementType.refill:
        return 'Refill';
      case StockMovementType.intakeDeduction:
        return 'Dose taken';
      case StockMovementType.intakeReversal:
        return 'Intake correction';
      case StockMovementType.adjustment:
        return 'Adjustment';
    }
  }

  static StockMovementType fromString(String value) {
    switch (value) {
      case 'initial':
        return StockMovementType.initial;
      case 'refill':
        return StockMovementType.refill;
      case 'intakeDeduction':
        return StockMovementType.intakeDeduction;
      case 'intakeReversal':
        return StockMovementType.intakeReversal;
      default:
        return StockMovementType.adjustment;
    }
  }
}

class StockMovement {
  final int? id;
  final int medicineId;
  final int? doseRecordId;
  final StockMovementType type;

  /// Positive for additions/reversals, negative for deductions.
  final double delta;
  final double balanceAfter;
  final String note;
  final DateTime createdAt;

  const StockMovement({
    this.id,
    required this.medicineId,
    this.doseRecordId,
    required this.type,
    required this.delta,
    required this.balanceAfter,
    this.note = '',
    required this.createdAt,
  });

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'medicine_id': medicineId,
        'dose_record_id': doseRecordId,
        'type': type.name,
        'delta': delta,
        'balance_after': balanceAfter,
        'note': note,
        'created_at': createdAt.toUtc().toIso8601String(),
      };

  factory StockMovement.fromMap(Map<String, Object?> map) => StockMovement(
        id: map['id'] as int?,
        medicineId: map['medicine_id'] as int,
        doseRecordId: map['dose_record_id'] as int?,
        type: StockMovementTypeX.fromString(map['type'] as String),
        delta: (map['delta'] as num).toDouble(),
        balanceAfter: (map['balance_after'] as num).toDouble(),
        note: (map['note'] as String?) ?? '',
        createdAt: DateTime.parse(map['created_at'] as String).toLocal(),
      );
}
