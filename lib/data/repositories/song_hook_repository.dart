import 'package:reumenka/data/datasources/local/app_database.dart';
import 'package:sqflite/sqflite.dart';

class SongHookRepository {
  SongHookRepository._internal();
  static final SongHookRepository instance = SongHookRepository._internal();

  Future<int?> getManualReffStartMs(int songId) async {
    if (songId <= 0) return null;
    final db = await AppDatabase.instance.database;
    final rows = await db.query(
      'song_hooks',
      columns: ['reff_start_ms'],
      where: 'song_id = ?',
      whereArgs: [songId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return (rows.first['reff_start_ms'] as num?)?.toInt();
  }

  Future<void> setManualReffStartMs(int songId, int reffStartMs) async {
    if (songId <= 0) return;
    final db = await AppDatabase.instance.database;
    await db.insert(
      'song_hooks',
      {
        'song_id': songId,
        'reff_start_ms': reffStartMs.clamp(0, 36000000),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> clearManualReffStartMs(int songId) async {
    if (songId <= 0) return;
    final db = await AppDatabase.instance.database;
    await db.delete(
      'song_hooks',
      where: 'song_id = ?',
      whereArgs: [songId],
    );
  }
}
