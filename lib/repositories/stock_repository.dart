import '../database/database_helper.dart';
import '../models/medicine.dart';
import '../models/stock_movement.dart';

class StockRepository {
  final DatabaseHelper _dbHelper;

  StockRepository({DatabaseHelper? dbHelper})
      : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  Future<List<StockMovement>> getMovementsForMedicine(int medicineId) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'stock_movements',
      where: 'medicine_id = ?',
      whereArgs: [medicineId],
      orderBy: 'created_at DESC',
    );
    return rows.map(StockMovement.fromMap).toList();
  }

  Future<Medicine> recordRefill({
    required int medicineId,
    required double quantity,
    String note = '',
  }) async {
    if (quantity <= 0) {
      throw ArgumentError('Refill quantity must be greater than zero');
    }
    final db = await _dbHelper.database;
    final now = DateTime.now();

    return db.transaction((txn) async {
      final rows = await txn.query(
        'medicines',
        where: 'id = ?',
        whereArgs: [medicineId],
        limit: 1,
      );
      if (rows.isEmpty) {
        throw StateError('Medicine not found');
      }
      final current = Medicine.fromMap(rows.first);
      final newStock = current.availableStock + quantity;

      final updated = current.copyWith(
        availableStock: newStock,
        updatedAt: now,
      );
      await txn.update(
        'medicines',
        {
          'available_stock': newStock,
          'updated_at': now.toUtc().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [medicineId],
      );
      await txn.insert(
        'stock_movements',
        StockMovement(
          medicineId: medicineId,
          type: StockMovementType.refill,
          delta: quantity,
          balanceAfter: newStock,
          note: note.trim().isEmpty ? 'Stock refilled' : note.trim(),
          createdAt: now,
        ).toMap(),
      );
      return updated;
    });
  }
}
