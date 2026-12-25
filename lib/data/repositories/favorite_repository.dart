import 'package:reumenka/data/datasources/local/app_database.dart';
import 'package:reumenka/data/models/song_model.dart';

class FavoriteRepository {
  FavoriteRepository._internal();
  static final FavoriteRepository instance = FavoriteRepository._internal();

  /// Memeriksa apakah sebuah lagu ditandai favorit
  Future<bool> isFavorite(int songId) async {
    final db = await AppDatabase.instance.database;
    final result = await db.query(
      'favorites',
      where: 'song_id = ?',
      whereArgs: [songId],
    );
    return result.isNotEmpty;
  }

  /// Menambah atau menghapus lagu dari favorit
  Future<bool> toggleFavorite(int songId) async {
    final db = await AppDatabase.instance.database;
    final isFav = await isFavorite(songId);

    if (isFav) {
      await db.delete(
        'favorites',
        where: 'song_id = ?',
        whereArgs: [songId],
      );
      return false;
    } else {
      await db.insert('favorites', {
        'song_id': songId,
        'created_at': DateTime.now().millisecondsSinceEpoch ~/ 1000,
      });
      return true;
    }
  }
  /// Mengambil semua data lagu favorit terurut dari yang paling baru ditambahkan
  Future<List<SongModel>> getAllFavoriteSongs() async {
    final db = await AppDatabase.instance.database;
    final result = await db.rawQuery('''
      SELECT s.*
      FROM favorites f
      JOIN songs s ON f.song_id = s.id
      ORDER BY f.created_at DESC
    ''');

    return result.map((row) => SongModel.fromMap(row)).toList();
  }

  /// Menghitung total lagu favorit
  Future<int> getFavoriteCount() async {
    final db = await AppDatabase.instance.database;
    final result = await db.rawQuery('SELECT COUNT(*) as count FROM favorites');
    return (result.first['count'] as num?)?.toInt() ?? 0;
  }  
}