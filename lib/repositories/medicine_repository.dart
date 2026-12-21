import '../database/database_helper.dart';
import '../models/medicine.dart';
import '../models/stock_movement.dart';

class MedicineRepository {
  final DatabaseHelper _dbHelper;

  MedicineRepository({DatabaseHelper? dbHelper})
      : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  Future<List<Medicine>> getAllMedicines({bool includeArchived = true}) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'medicines',
      where: includeArchived ? null : 'is_archived = 0',
      orderBy: 'is_archived ASC, name COLLATE NOCASE ASC',
    );
    return rows.map(Medicine.fromMap).toList();
  }

  Future<Medicine?> getMedicineById(int id) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'medicines',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Medicine.fromMap(rows.first);
  }

  Future<Medicine> insertMedicine(Medicine medicine) async {
    final db = await _dbHelper.database;
    final now = DateTime.now();
    final clampedStock =
        medicine.availableStock < 0 ? 0.0 : medicine.availableStock;
    final toInsert = medicine.copyWith(
      availableStock: clampedStock,
      createdAt: now,
      updatedAt: now,
    );
    return db.transaction((txn) async {
      final id = await txn.insert('medicines', toInsert.toMap());
      if (clampedStock > 0) {
        final movement = StockMovement(
          medicineId: id,
          type: StockMovementType.initial,
          delta: clampedStock,
          balanceAfter: clampedStock,
          note: 'Initial stock recorded',
          createdAt: now,
        );
        await txn.insert('stock_movements', movement.toMap());
      }
      return toInsert.copyWith(id: id);
    });
  }

  Future<Medicine> updateMedicine(Medicine medicine) async {
    if (medicine.id == null) {
      throw ArgumentError('Cannot update a medicine without an id');
    }
    final db = await _dbHelper.database;
    final now = DateTime.now();
    final clampedStock =
        medicine.availableStock < 0 ? 0.0 : medicine.availableStock;

    return db.transaction((txn) async {
      final existingRows = await txn.query(
        'medicines',
        where: 'id = ?',
        whereArgs: [medicine.id],
        limit: 1,
      );
      final prevStock = existingRows.isEmpty
          ? clampedStock
          : (existingRows.first['available_stock'] as num).toDouble();

      final updated = medicine.copyWith(
        availableStock: clampedStock,
        updatedAt: now,
      );
      await txn.update(
        'medicines',
        updated.toMap(),
        where: 'id = ?',
        whereArgs: [medicine.id],
      );

      final delta = clampedStock - prevStock;
      if (delta.abs() > 0.0001) {
        final movement = StockMovement(
          medicineId: medicine.id!,
          type: StockMovementType.adjustment,
          delta: delta,
          balanceAfter: clampedStock,
          note: 'Stock updated from medicine editor',
          createdAt: now,
        );
        await txn.insert('stock_movements', movement.toMap());
      }
      return updated;
    });
  }

  Future<void> setArchived(int medicineId, bool archived) async {
    final db = await _dbHelper.database;
    final now = DateTime.now().toUtc().toIso8601String();
    await db.transaction((txn) async {
      await txn.update(
        'medicines',
        {'is_archived': archived ? 1 : 0, 'updated_at': now},
        where: 'id = ?',
        whereArgs: [medicineId],
      );
      if (archived) {
        await txn.update(
          'schedules',
          {'is_active': 0, 'updated_at': now},
          where: 'medicine_id = ?',
          whereArgs: [medicineId],
        );
      } else {
        await txn.update(
          'schedules',
          {'is_active': 1, 'updated_at': now},
          where: 'medicine_id = ?',
          whereArgs: [medicineId],
        );
      }
    });
  }

  Future<void> deleteMedicine(int medicineId) async {
    final db = await _dbHelper.database;
    await db.delete(
      'medicines',
      where: 'id = ?',
      whereArgs: [medicineId],
    );
  }

  Future<int> deleteDemoMedicines() async {
    final db = await _dbHelper.database;
    return db.delete('medicines', where: 'is_demo = 1');
  }
}
