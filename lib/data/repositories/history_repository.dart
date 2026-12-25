import 'package:reumenka/data/datasources/local/app_database.dart';
import 'package:reumenka/data/models/song_model.dart';

class RecentlyPlayedItem {
  final SongModel song;
  final int playedAt;

  const RecentlyPlayedItem({required this.song, required this.playedAt});
}

class HistoryRepository {
  HistoryRepository._internal();
  static final HistoryRepository instance = HistoryRepository._internal();

  /// Mencatat pemutaran: Jika lagu sudah ada di riwayat, hapus entri lama
  /// lalu masukkan yang baru agar lagu melonjak ke posisi #1 teratas.
  Future<void> recordPlay(int songId) async {
    final db = await AppDatabase.instance.database;
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;

    await db.transaction((txn) async {
      // Hapus riwayat lama lagu ini jika ada
      await txn.delete('play_history', where: 'song_id = ?', whereArgs: [songId]);

      // Masukkan sebagai entri paling baru
      await txn.insert('play_history', {
        'song_id': songId,
        'played_at': now,
        'duration_played_ms': 0,
        'is_completed': 0,
      });

      // Bersihkan riwayat agar hanya menyimpan maksimal 10 entri terbaru
      await txn.rawDelete('''
        DELETE FROM play_history
        WHERE id NOT IN (
          SELECT id FROM play_history
          ORDER BY played_at DESC
          LIMIT 10
        )
      ''');
    });
  }

  /// Mengambil maksimal 10 lagu terakhir diputar (terbaru ke terlama)
  Future<List<RecentlyPlayedItem>> getRecentlyPlayed() async {
    final db = await AppDatabase.instance.database;
    final result = await db.rawQuery('''
      SELECT s.*, h.played_at
      FROM play_history h
      JOIN songs s ON h.song_id = s.id
      ORDER BY h.played_at DESC
      LIMIT 10
    ''');

    return result.map((row) {
      return RecentlyPlayedItem(
        song: SongModel.fromMap(row),
        playedAt: row['played_at'] as int,
      );
    }).toList();
  }
}