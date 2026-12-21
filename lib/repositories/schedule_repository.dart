import '../database/database_helper.dart';
import '../models/medication_schedule.dart';

class ScheduleRepository {
  final DatabaseHelper _dbHelper;

  ScheduleRepository({DatabaseHelper? dbHelper})
      : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  Future<List<MedicationSchedule>> getAllSchedules({
    bool activeOnly = false,
  }) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'schedules',
      where: activeOnly ? 'is_active = 1' : null,
      orderBy: 'id ASC',
    );
    return rows.map(MedicationSchedule.fromMap).toList();
  }

  Future<List<MedicationSchedule>> getSchedulesForMedicine(
    int medicineId,
  ) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'schedules',
      where: 'medicine_id = ?',
      whereArgs: [medicineId],
      orderBy: 'id ASC',
    );
    return rows.map(MedicationSchedule.fromMap).toList();
  }

  Future<MedicationSchedule?> getScheduleById(int id) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'schedules',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return MedicationSchedule.fromMap(rows.first);
  }

  Future<MedicationSchedule> insertSchedule(MedicationSchedule schedule) async {
    final db = await _dbHelper.database;
    final now = DateTime.now();
    final toInsert = schedule.copyWith(createdAt: now, updatedAt: now);
    final id = await db.insert('schedules', toInsert.toMap());
    return toInsert.copyWith(id: id);
  }

  Future<MedicationSchedule> updateSchedule(MedicationSchedule schedule) async {
    if (schedule.id == null) {
      throw ArgumentError('Cannot update a schedule without an id');
    }
    final db = await _dbHelper.database;
    final updated = schedule.copyWith(updatedAt: DateTime.now());
    await db.update(
      'schedules',
      updated.toMap(),
      where: 'id = ?',
      whereArgs: [schedule.id],
    );
    return updated;
  }

  Future<void> deleteSchedule(int scheduleId) async {
    final db = await _dbHelper.database;
    await db.delete(
      'schedules',
      where: 'id = ?',
      whereArgs: [scheduleId],
    );
  }

  Future<void> replaceSchedulesForMedicine({
    required int medicineId,
    required List<MedicationSchedule> schedules,
  }) async {
    final db = await _dbHelper.database;
    final now = DateTime.now();
    await db.transaction((txn) async {
      await txn.delete(
        'schedules',
        where: 'medicine_id = ?',
        whereArgs: [medicineId],
      );
      for (final s in schedules) {
        final toInsert = s.copyWith(
          medicineId: medicineId,
          createdAt: now,
          updatedAt: now,
        );
        await txn.insert('schedules', toInsert.toMap());
      }
    });
  }
}
