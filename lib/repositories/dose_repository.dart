import 'package:sqflite/sqflite.dart';

import '../core/utils/date_utils.dart';
import '../database/database_helper.dart';
import '../models/dose_record.dart';
import '../models/stock_movement.dart';

class DoseRepository {
  final DatabaseHelper _dbHelper;

  DoseRepository({DatabaseHelper? dbHelper})
      : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  Future<List<DoseRecord>> getAllDoseRecords() async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'dose_records',
      orderBy: 'scheduled_at DESC',
    );
    return rows.map(DoseRecord.fromMap).toList();
  }

  Future<List<DoseRecord>> getDoseRecordsByDateKey(String dateKey) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'dose_records',
      where: 'scheduled_date_key = ?',
      whereArgs: [dateKey],
      orderBy: 'scheduled_at ASC',
    );
    return rows.map(DoseRecord.fromMap).toList();
  }

  Future<List<DoseRecord>> getDoseRecordsInRange({
    required DateTime startDate,
    required DateTime endDate,
    String? searchQuery,
    DoseStatus? statusFilter,
    int? medicineId,
  }) async {
    final db = await _dbHelper.database;
    final startKey = AppDateUtils.toDateKey(startDate);
    final endKey = AppDateUtils.toDateKey(endDate);

    final whereParts = <String>[
      'scheduled_date_key >= ?',
      'scheduled_date_key <= ?',
    ];
    final args = <Object?>[startKey, endKey];

    if (statusFilter != null) {
      whereParts.add('status = ?');
      args.add(statusFilter.name);
    }
    if (medicineId != null) {
      whereParts.add('medicine_id = ?');
      args.add(medicineId);
    }
    if (searchQuery != null && searchQuery.trim().isNotEmpty) {
      final like = '%${searchQuery.trim()}%';
      whereParts.add('(medicine_name LIKE ? OR dosage LIKE ? OR notes LIKE ?)');
      args.addAll([like, like, like]);
    }

    final rows = await db.query(
      'dose_records',
      where: whereParts.join(' AND '),
      whereArgs: args,
      orderBy: 'scheduled_at DESC',
    );
    return rows.map(DoseRecord.fromMap).toList();
  }

  Future<DoseRecord?> getByDoseKey(String doseKey) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'dose_records',
      where: 'dose_key = ?',
      whereArgs: [doseKey],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return DoseRecord.fromMap(rows.first);
  }

  /// Inserts or updates a dose record and atomically reconciles medicine stock.
  ///
  /// Guarantees:
  /// - Stock is deducted ONLY when transitioning into [DoseStatus.taken] and
  ///   [stockDeducted] is currently false (idempotent).
  /// - Stock never drops below 0.
  /// - Transitioning OUT of [DoseStatus.taken] reverses the exact amount that
  ///   was originally deducted (never inflating beyond what was deducted).
  Future<DoseRecord> recordDoseStatus({
    required String doseKey,
    required int medicineId,
    required int? scheduleId,
    required String medicineName,
    required String dosage,
    required String medicineType,
    required int colorValue,
    required bool isDemo,
    required String scheduledDateKey,
    required String scheduledTimeHHmm,
    required DateTime scheduledAt,
    required DoseStatus status,
    DateTime? recordedAt,
    String notes = '',
  }) async {
    final db = await _dbHelper.database;
    final now = DateTime.now();

    return db.transaction((txn) async {
      final existingRows = await txn.query(
        'dose_records',
        where: 'dose_key = ?',
        whereArgs: [doseKey],
        limit: 1,
      );
      final existing =
          existingRows.isEmpty ? null : DoseRecord.fromMap(existingRows.first);

      final medRows = await txn.query(
        'medicines',
        where: 'id = ?',
        whereArgs: [medicineId],
        limit: 1,
      );

      double currentStock = 0;
      double unitsPerDose = 1;
      final medicineExists = medRows.isNotEmpty;
      if (medicineExists) {
        currentStock = (medRows.first['available_stock'] as num).toDouble();
        unitsPerDose = (medRows.first['units_per_dose'] as num).toDouble();
      }

      var stockDeducted = existing?.stockDeducted ?? false;
      var unitsDeducted = existing?.unitsDeducted ?? 0.0;
      double? pendingStockDelta;
      StockMovementType? movementType;
      String movementNote = '';

      if (status == DoseStatus.taken && !stockDeducted && medicineExists) {
        final deduct =
            currentStock >= unitsPerDose ? unitsPerDose : currentStock;
        if (deduct > 0) {
          currentStock = (currentStock - deduct).clamp(0.0, double.infinity);
          pendingStockDelta = -deduct;
          movementType = StockMovementType.intakeDeduction;
          movementNote =
              'Dose recorded taken ($scheduledDateKey $scheduledTimeHHmm)';
          unitsDeducted = deduct;
        } else {
          unitsDeducted = 0;
        }
        stockDeducted = true;
      } else if (status != DoseStatus.taken && stockDeducted) {
        if (medicineExists && unitsDeducted > 0) {
          currentStock =
              (currentStock + unitsDeducted).clamp(0.0, double.infinity);
          pendingStockDelta = unitsDeducted;
          movementType = StockMovementType.intakeReversal;
          movementNote = 'Intake corrected to ${status.label}';
        }
        stockDeducted = false;
        unitsDeducted = 0;
      }

      final finalRecordedAt = status == DoseStatus.pending
          ? null
          : (recordedAt ?? existing?.recordedAt ?? now);

      final record = DoseRecord(
        id: existing?.id,
        doseKey: doseKey,
        medicineId: medicineId,
        scheduleId: scheduleId ?? existing?.scheduleId,
        medicineName: medicineName,
        dosage: dosage,
        medicineType: medicineType,
        colorValue: colorValue,
        isDemo: isDemo,
        scheduledDateKey: scheduledDateKey,
        scheduledTimeHHmm: scheduledTimeHHmm,
        scheduledAt: scheduledAt,
        recordedAt: finalRecordedAt,
        status: status,
        stockDeducted: stockDeducted,
        unitsDeducted: unitsDeducted,
        notes: notes.isNotEmpty ? notes : (existing?.notes ?? ''),
        snoozedUntil: null,
        updatedAt: now,
      );

      int recordId;
      if (existing == null) {
        recordId = await txn.insert('dose_records', record.toMap());
      } else {
        recordId = existing.id!;
        await txn.update(
          'dose_records',
          record.toMap(),
          where: 'id = ?',
          whereArgs: [recordId],
        );
      }

      if (medicineExists && pendingStockDelta != null && movementType != null) {
        await txn.update(
          'medicines',
          {
            'available_stock': currentStock,
            'updated_at': now.toUtc().toIso8601String(),
          },
          where: 'id = ?',
          whereArgs: [medicineId],
        );
        await txn.insert(
          'stock_movements',
          StockMovement(
            medicineId: medicineId,
            doseRecordId: recordId,
            type: movementType,
            delta: pendingStockDelta,
            balanceAfter: currentStock,
            note: movementNote,
            createdAt: now,
          ).toMap(),
        );
      }

      return record.copyWith(id: recordId);
    });
  }

  /// Snoozes a dose WITHOUT marking it as taken or deducting stock.
  Future<DoseRecord> snoozeDose({
    required String doseKey,
    required int medicineId,
    required int? scheduleId,
    required String medicineName,
    required String dosage,
    required String medicineType,
    required int colorValue,
    required bool isDemo,
    required String scheduledDateKey,
    required String scheduledTimeHHmm,
    required DateTime scheduledAt,
    required DateTime snoozedUntil,
  }) async {
    final db = await _dbHelper.database;
    final now = DateTime.now();

    return db.transaction((txn) async {
      final existingRows = await txn.query(
        'dose_records',
        where: 'dose_key = ?',
        whereArgs: [doseKey],
        limit: 1,
      );
      final existing =
          existingRows.isEmpty ? null : DoseRecord.fromMap(existingRows.first);

      // Do not overwrite an already taken or skipped record.
      if (existing != null &&
          (existing.status == DoseStatus.taken ||
              existing.status == DoseStatus.skipped)) {
        return existing;
      }

      final record = DoseRecord(
        id: existing?.id,
        doseKey: doseKey,
        medicineId: medicineId,
        scheduleId: scheduleId ?? existing?.scheduleId,
        medicineName: medicineName,
        dosage: dosage,
        medicineType: medicineType,
        colorValue: colorValue,
        isDemo: isDemo,
        scheduledDateKey: scheduledDateKey,
        scheduledTimeHHmm: scheduledTimeHHmm,
        scheduledAt: scheduledAt,
        recordedAt: null,
        status: DoseStatus.pending,
        stockDeducted: false,
        unitsDeducted: 0,
        notes: existing?.notes ?? '',
        snoozedUntil: snoozedUntil,
        updatedAt: now,
      );

      if (existing == null) {
        final id = await txn.insert('dose_records', record.toMap());
        return record.copyWith(id: id);
      } else {
        await txn.update(
          'dose_records',
          record.toMap(),
          where: 'id = ?',
          whereArgs: [existing.id],
        );
        return record;
      }
    });
  }

  /// Inserts a historical dose record directly (used by Demo Data loader).
  Future<void> insertRawDoseRecord(DoseRecord record) async {
    final db = await _dbHelper.database;
    await db.insert(
      'dose_records',
      record.toMap(),
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }
}
