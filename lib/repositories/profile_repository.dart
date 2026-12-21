import '../database/database_helper.dart';
import '../models/profile.dart';

class ProfileRepository {
  final DatabaseHelper _dbHelper;

  ProfileRepository({DatabaseHelper? dbHelper})
      : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  Future<UserProfile?> getProfile() async {
    final db = await _dbHelper.database;
    final rows = await db.query('profiles', orderBy: 'id ASC', limit: 1);
    if (rows.isEmpty) return null;
    return UserProfile.fromMap(rows.first);
  }

  Future<UserProfile> saveProfile(String name) async {
    final trimmed = name.trim();
    final now = DateTime.now();
    final db = await _dbHelper.database;
    final existing = await getProfile();
    if (existing == null) {
      final profile =
          UserProfile(name: trimmed, createdAt: now, updatedAt: now);
      final id = await db.insert('profiles', profile.toMap());
      return profile.copyWith(id: id);
    } else {
      final updated = existing.copyWith(name: trimmed, updatedAt: now);
      await db.update(
        'profiles',
        updated.toMap(),
        where: 'id = ?',
        whereArgs: [existing.id],
      );
      return updated;
    }
  }
}
