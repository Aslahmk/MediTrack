class Medicine {
  final int? id;
  final String name;
  final String dosage;
  final String type;
  final String instructions;
  final DateTime startDate;
  final DateTime? endDate;
  final double availableStock;
  final double unitsPerDose;
  final double refillThreshold;
  final String notes;
  final int colorValue;
  final bool isArchived;
  final bool isDemo;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Medicine({
    this.id,
    required this.name,
    required this.dosage,
    required this.type,
    this.instructions = '',
    required this.startDate,
    this.endDate,
    required this.availableStock,
    this.unitsPerDose = 1,
    this.refillThreshold = 5,
    this.notes = '',
    this.colorValue = 0xFF0D9488,
    this.isArchived = false,
    this.isDemo = false,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isLowStock => !isArchived && availableStock <= refillThreshold;

  bool isActiveOn(DateTime date) {
    if (isArchived) return false;
    final day = DateTime(date.year, date.month, date.day);
    final start = DateTime(startDate.year, startDate.month, startDate.day);
    if (day.isBefore(start)) return false;
    if (endDate != null) {
      final end = DateTime(endDate!.year, endDate!.month, endDate!.day);
      if (day.isAfter(end)) return false;
    }
    return true;
  }

  Medicine copyWith({
    int? id,
    String? name,
    String? dosage,
    String? type,
    String? instructions,
    DateTime? startDate,
    DateTime? endDate,
    bool clearEndDate = false,
    double? availableStock,
    double? unitsPerDose,
    double? refillThreshold,
    String? notes,
    int? colorValue,
    bool? isArchived,
    bool? isDemo,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Medicine(
      id: id ?? this.id,
      name: name ?? this.name,
      dosage: dosage ?? this.dosage,
      type: type ?? this.type,
      instructions: instructions ?? this.instructions,
      startDate: startDate ?? this.startDate,
      endDate: clearEndDate ? null : (endDate ?? this.endDate),
      availableStock: availableStock ?? this.availableStock,
      unitsPerDose: unitsPerDose ?? this.unitsPerDose,
      refillThreshold: refillThreshold ?? this.refillThreshold,
      notes: notes ?? this.notes,
      colorValue: colorValue ?? this.colorValue,
      isArchived: isArchived ?? this.isArchived,
      isDemo: isDemo ?? this.isDemo,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'dosage': dosage,
        'type': type,
        'instructions': instructions,
        'start_date': DateTime(startDate.year, startDate.month, startDate.day)
            .toIso8601String()
            .split('T')
            .first,
        'end_date': endDate == null
            ? null
            : DateTime(endDate!.year, endDate!.month, endDate!.day)
                .toIso8601String()
                .split('T')
                .first,
        'available_stock': availableStock,
        'units_per_dose': unitsPerDose,
        'refill_threshold': refillThreshold,
        'notes': notes,
        'color_value': colorValue,
        'is_archived': isArchived ? 1 : 0,
        'is_demo': isDemo ? 1 : 0,
        'created_at': createdAt.toUtc().toIso8601String(),
        'updated_at': updatedAt.toUtc().toIso8601String(),
      };

  factory Medicine.fromMap(Map<String, Object?> map) => Medicine(
        id: map['id'] as int?,
        name: map['name'] as String,
        dosage: map['dosage'] as String,
        type: map['type'] as String,
        instructions: (map['instructions'] as String?) ?? '',
        startDate: DateTime.parse(map['start_date'] as String),
        endDate: map['end_date'] == null
            ? null
            : DateTime.parse(map['end_date'] as String),
        availableStock: (map['available_stock'] as num).toDouble(),
        unitsPerDose: (map['units_per_dose'] as num).toDouble(),
        refillThreshold: (map['refill_threshold'] as num).toDouble(),
        notes: (map['notes'] as String?) ?? '',
        colorValue: (map['color_value'] as int?) ?? 0xFF0D9488,
        isArchived: (map['is_archived'] as int? ?? 0) == 1,
        isDemo: (map['is_demo'] as int? ?? 0) == 1,
        createdAt: DateTime.parse(map['created_at'] as String).toLocal(),
        updatedAt: DateTime.parse(map['updated_at'] as String).toLocal(),
      );
}
