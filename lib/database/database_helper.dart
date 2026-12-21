import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class DatabaseHelper {
  DatabaseHelper._();

  static final DatabaseHelper instance = DatabaseHelper._();

  static const String _dbName = 'meditrack.db';
  static const int _dbVersion = 1;

  Database? _database;

  Future<Database> get database async {
    if (_database != null && _database!.isOpen) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = p.join(dbPath, _dbName);
    return openDatabase(
      path,
      version: _dbVersion,
      onConfigure: _onConfigure,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE profiles (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE medicines (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        dosage TEXT NOT NULL,
        type TEXT NOT NULL,
        instructions TEXT NOT NULL DEFAULT '',
        start_date TEXT NOT NULL,
        end_date TEXT,
        available_stock REAL NOT NULL DEFAULT 0 CHECK (available_stock >= 0),
        units_per_dose REAL NOT NULL DEFAULT 1 CHECK (units_per_dose > 0),
        refill_threshold REAL NOT NULL DEFAULT 5 CHECK (refill_threshold >= 0),
        notes TEXT NOT NULL DEFAULT '',
        color_value INTEGER NOT NULL DEFAULT 4279080072,
        is_archived INTEGER NOT NULL DEFAULT 0,
        is_demo INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE schedules (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        medicine_id INTEGER NOT NULL,
        frequency TEXT NOT NULL CHECK (frequency IN ('daily', 'weekdays')),
        weekdays TEXT NOT NULL DEFAULT '1,2,3,4,5,6,7',
        times TEXT NOT NULL,
        start_date TEXT NOT NULL,
        end_date TEXT,
        reminders_enabled INTEGER NOT NULL DEFAULT 1,
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        FOREIGN KEY (medicine_id) REFERENCES medicines(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE dose_records (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        dose_key TEXT NOT NULL UNIQUE,
        medicine_id INTEGER NOT NULL,
        schedule_id INTEGER,
        medicine_name TEXT NOT NULL,
        dosage TEXT NOT NULL,
        medicine_type TEXT NOT NULL DEFAULT 'Other',
        color_value INTEGER NOT NULL DEFAULT 4279080072,
        is_demo INTEGER NOT NULL DEFAULT 0,
        scheduled_date_key TEXT NOT NULL,
        scheduled_time_hhmm TEXT NOT NULL,
        scheduled_at TEXT NOT NULL,
        recorded_at TEXT,
        status TEXT NOT NULL CHECK (status IN ('pending', 'taken', 'skipped', 'missed')),
        stock_deducted INTEGER NOT NULL DEFAULT 0,
        units_deducted REAL NOT NULL DEFAULT 0,
        notes TEXT NOT NULL DEFAULT '',
        snoozed_until TEXT,
        updated_at TEXT NOT NULL,
        FOREIGN KEY (medicine_id) REFERENCES medicines(id) ON DELETE CASCADE,
        FOREIGN KEY (schedule_id) REFERENCES schedules(id) ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE stock_movements (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        medicine_id INTEGER NOT NULL,
        dose_record_id INTEGER,
        type TEXT NOT NULL,
        delta REAL NOT NULL,
        balance_after REAL NOT NULL CHECK (balance_after >= 0),
        note TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        FOREIGN KEY (medicine_id) REFERENCES medicines(id) ON DELETE CASCADE,
        FOREIGN KEY (dose_record_id) REFERENCES dose_records(id) ON DELETE SET NULL
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_schedules_medicine_id ON schedules(medicine_id)',
    );
    await db.execute(
      'CREATE INDEX idx_dose_records_date_key ON dose_records(scheduled_date_key)',
    );
    await db.execute(
      'CREATE INDEX idx_dose_records_medicine_id ON dose_records(medicine_id)',
    );
    await db.execute(
      'CREATE INDEX idx_dose_records_scheduled_at ON dose_records(scheduled_at)',
    );
    await db.execute(
      'CREATE INDEX idx_stock_movements_medicine_id ON stock_movements(medicine_id)',
    );
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    // Future schema migrations will be added here keyed on oldVersion.
  }

  Future<void> resetAllData() async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('stock_movements');
      await txn.delete('dose_records');
      await txn.delete('schedules');
      await txn.delete('medicines');
      await txn.delete('profiles');
    });
  }

  Future<void> close() async {
    if (_database != null && _database!.isOpen) {
      await _database!.close();
      _database = null;
    }
  }
}
