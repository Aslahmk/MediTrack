class AdherenceBreakdown {
  final int scheduled;
  final int taken;
  final int pending;
  final int skipped;
  final int missed;

  const AdherenceBreakdown({
    this.scheduled = 0,
    this.taken = 0,
    this.pending = 0,
    this.skipped = 0,
    this.missed = 0,
  });

  /// Denominator includes only finalized or elapsed doses (excludes future pending).
  int get eligibleCount => taken + skipped + missed;

  /// Adherence percentage in [0, 100], or null when no eligible doses exist.
  double? get adherencePercent {
    if (eligibleCount == 0) return null;
    return (taken / eligibleCount) * 100.0;
  }

  /// Ratio in [0, 1] for progress indicators.
  double get adherenceRatio {
    final pct = adherencePercent;
    if (pct == null) return 0;
    return (pct / 100.0).clamp(0.0, 1.0);
  }
}

class DailyAdherencePoint {
  final DateTime date;
  final AdherenceBreakdown breakdown;

  const DailyAdherencePoint({
    required this.date,
    required this.breakdown,
  });
}

class MedicineAdherenceStat {
  final int medicineId;
  final String medicineName;
  final String dosage;
  final int colorValue;
  final bool isDemo;
  final bool isArchived;
  final AdherenceBreakdown breakdown;

  const MedicineAdherenceStat({
    required this.medicineId,
    required this.medicineName,
    required this.dosage,
    required this.colorValue,
    required this.isDemo,
    required this.isArchived,
    required this.breakdown,
  });
}

class AnalyticsSummary {
  final AdherenceBreakdown today;
  final AdherenceBreakdown weekly;
  final AdherenceBreakdown monthly;
  final List<DailyAdherencePoint> last7Days;
  final List<DailyAdherencePoint> last30Days;
  final List<MedicineAdherenceStat> perMedicine;

  const AnalyticsSummary({
    required this.today,
    required this.weekly,
    required this.monthly,
    required this.last7Days,
    required this.last30Days,
    required this.perMedicine,
  });

  const AnalyticsSummary.empty()
      : today = const AdherenceBreakdown(),
        weekly = const AdherenceBreakdown(),
        monthly = const AdherenceBreakdown(),
        last7Days = const [],
        last30Days = const [],
        perMedicine = const [];
}
