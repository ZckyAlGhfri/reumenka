import 'package:reumenka/data/datasources/local/app_database.dart';
import 'package:reumenka/data/models/song_model.dart';
import 'package:reumenka/services/music_scanner_service.dart';

enum SongSortCriteria {
  title('Judul', 'title'),
  artist('Artis', 'artist'),
  album('Album', 'album'),
  dateAdded('Tanggal Ditambahkan', 'date_added'),
  duration('Durasi', 'duration_ms');

  final String label;
  final String column;
  const SongSortCriteria(this.label, this.column);
}

class SongRepository {
  SongRepository._internal();
  static final SongRepository instance = SongRepository._internal();

  /// Mengambil lagu dengan dukungan pencarian teks dan kriteria urutan dinamis
  Future<List<SongModel>> getSongs({
    String searchQuery = '',
    SongSortCriteria sortBy = SongSortCriteria.title,
    bool ascending = true,
  }) async {
    final db = await AppDatabase.instance.database;

    String? whereClause;
    List<dynamic>? whereArgs;

    final trimmed = searchQuery.trim();
    if (trimmed.isNotEmpty) {
      // Cari di Judul, Artis, Album, atau Nama File
      whereClause = 'title LIKE ? OR artist LIKE ? OR album LIKE ? OR file_name LIKE ?';
      final pattern = '%$trimmed%';
      whereArgs = [pattern, pattern, pattern, pattern];
    }

    final orderDirection = ascending ? 'ASC' : 'DESC';
    final orderBy = '${sortBy.column} COLLATE NOCASE $orderDirection';

    final List<Map<String, dynamic>> maps = await db.query(
      'songs',
      where: whereClause,
      whereArgs: whereArgs,
      orderBy: orderBy,
    );

    final songs = List.generate(maps.length, (i) => SongModel.fromMap(maps[i]));
    MusicScannerService.instance.registerSongPaths(songs);
    return songs;
  }

  Future<List<SongModel>> getAllSongs() => getSongs();

  Future<int> getSongCount() async {
    final db = await AppDatabase.instance.database;
    final result = await db.rawQuery('SELECT COUNT(*) as count FROM songs');
    return (result.first['count'] as int?) ?? 0;
  }
  /// Memperbarui Metadata Musik (Judul, Artis, Album) di SQLite lokal
  Future<void> updateSongMetadata({
    required int songId,
    required String newTitle,
    required String newArtist,
    required String newAlbum,
  }) async {
    final db = await AppDatabase.instance.database;
    await db.update(
      'songs',
      {
        'title': newTitle.trim(),
        'artist': newArtist.trim().isNotEmpty ? newArtist.trim() : 'Unknown Artist',
        'album': newAlbum.trim().isNotEmpty ? newAlbum.trim() : 'Unknown Album',
      },
      where: 'id = ?',
      whereArgs: [songId],
    );
  }
}