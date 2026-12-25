import 'package:reumenka/data/datasources/local/app_database.dart';
import 'package:reumenka/data/models/song_model.dart';

enum ArtistSortCriteria {
  name('Nama Artis', 'artist'),
  songCount('Jumlah Lagu', 'song_count'),
  albumCount('Jumlah Album', 'album_count'),
  duration('Total Durasi', 'total_duration_ms');

  final String label;
  final String column;
  const ArtistSortCriteria(this.label, this.column);
}

enum AlbumSortCriteria {
  name('Nama Album', 'album'),
  artist('Artis', 'artist'),
  songCount('Jumlah Lagu', 'song_count'),
  duration('Total Durasi', 'total_duration_ms');

  final String label;
  final String column;
  const AlbumSortCriteria(this.label, this.column);
}

class ArtistEntity {
  final String name;
  final int songCount;
  final int albumCount;
  final int totalDurationMs;
  final int representativeMediaStoreId;
  final String? representativeFilePath;

  const ArtistEntity({
    required this.name,
    required this.songCount,
    required this.albumCount,
    required this.totalDurationMs,
    required this.representativeMediaStoreId,
    this.representativeFilePath,
  });
}

class AlbumEntity {
  final String name;
  final String artist;
  final int songCount;
  final int totalDurationMs;
  final int representativeMediaStoreId;
  final String? representativeFilePath;

  const AlbumEntity({
    required this.name,
    required this.artist,
    required this.songCount,
    required this.totalDurationMs,
    required this.representativeMediaStoreId,
    this.representativeFilePath,
  });
}

class MetadataRepository {
  MetadataRepository._internal();
  static final MetadataRepository instance = MetadataRepository._internal();

  static String formatTotalDuration(int ms) {
    final totalMinutes = ms ~/ 60000;
    if (totalMinutes < 1) return '< 1 mnt';
    if (totalMinutes < 60) return '$totalMinutes mnt';
    final hours = totalMinutes ~/ 60;
    final remMinutes = totalMinutes % 60;
    return remMinutes > 0 ? '$hours j $remMinutes mnt' : '$hours j';
  }

  /// Mengambil daftar seluruh artis beserta jumlah lagu, album, dan total durasi
  Future<List<ArtistEntity>> getAllArtists({
    String searchQuery = '',
    ArtistSortCriteria sortBy = ArtistSortCriteria.name,
    bool ascending = true,
  }) async {
    final db = await AppDatabase.instance.database;
    final trimmed = searchQuery.trim();

    String where = "artist IS NOT NULL AND artist != '' AND artist != '<unknown>'";
    final List<dynamic> args = [];
    if (trimmed.isNotEmpty) {
      where += ' AND artist LIKE ?';
      args.add('%$trimmed%');
    }

    final orderDir = ascending ? 'ASC' : 'DESC';
    final orderBy = sortBy == ArtistSortCriteria.name
        ? '${sortBy.column} COLLATE NOCASE $orderDir'
        : '${sortBy.column} $orderDir, artist COLLATE NOCASE ASC';

    final result = await db.rawQuery('''
      SELECT 
        artist, 
        COUNT(id) AS song_count,
        COUNT(DISTINCT CASE WHEN album IS NOT NULL AND album != '' AND album != '<unknown>' THEN album END) AS album_count,
        COALESCE(SUM(duration_ms), 0) AS total_duration_ms,
        MIN(media_store_id) AS rep_id,
        MIN(file_path) AS rep_path
      FROM songs
      WHERE $where
      GROUP BY artist
      ORDER BY $orderBy
    ''', args);

    return result.map((row) {
      return ArtistEntity(
        name: row['artist'] as String,
        songCount: (row['song_count'] as num).toInt(),
        albumCount: (row['album_count'] as num).toInt(),
        totalDurationMs: (row['total_duration_ms'] as num?)?.toInt() ?? 0,
        representativeMediaStoreId: (row['rep_id'] as num).toInt(),
        representativeFilePath: row['rep_path'] as String?,
      );
    }).toList();
  }

  /// Mengambil daftar seluruh album beserta artis, jumlah lagu, dan total durasi
  Future<List<AlbumEntity>> getAllAlbums({
    String searchQuery = '',
    AlbumSortCriteria sortBy = AlbumSortCriteria.name,
    bool ascending = true,
  }) async {
    final db = await AppDatabase.instance.database;
    final trimmed = searchQuery.trim();

    String where = "album IS NOT NULL AND album != '' AND album != '<unknown>'";
    final List<dynamic> args = [];
    if (trimmed.isNotEmpty) {
      where += ' AND (album LIKE ? OR artist LIKE ?)';
      args.add('%$trimmed%');
      args.add('%$trimmed%');
    }

    final orderDir = ascending ? 'ASC' : 'DESC';
    final orderBy = (sortBy == AlbumSortCriteria.name || sortBy == AlbumSortCriteria.artist)
        ? '${sortBy.column} COLLATE NOCASE $orderDir, album COLLATE NOCASE ASC'
        : '${sortBy.column} $orderDir, album COLLATE NOCASE ASC';

    final result = await db.rawQuery('''
      SELECT 
        album, 
        artist, 
        COUNT(id) AS song_count,
        COALESCE(SUM(duration_ms), 0) AS total_duration_ms,
        MIN(media_store_id) AS rep_id,
        MIN(file_path) AS rep_path
      FROM songs
      WHERE $where
      GROUP BY album, artist
      ORDER BY $orderBy
    ''', args);

    return result.map((row) {
      return AlbumEntity(
        name: row['album'] as String,
        artist: row['artist'] as String,
        songCount: (row['song_count'] as num).toInt(),
        totalDurationMs: (row['total_duration_ms'] as num?)?.toInt() ?? 0,
        representativeMediaStoreId: (row['rep_id'] as num).toInt(),
        representativeFilePath: row['rep_path'] as String?,
      );
    }).toList();
  }

  /// Mengambil daftar album milik satu artis tertentu
  Future<List<AlbumEntity>> getAlbumsByArtist(String artistName) async {
    final db = await AppDatabase.instance.database;
    final result = await db.rawQuery('''
      SELECT 
        album, 
        artist, 
        COUNT(id) AS song_count,
        COALESCE(SUM(duration_ms), 0) AS total_duration_ms,
        MIN(media_store_id) AS rep_id,
        MIN(file_path) AS rep_path
      FROM songs
      WHERE artist = ? AND album IS NOT NULL AND album != '' AND album != '<unknown>'
      GROUP BY album, artist
      ORDER BY album COLLATE NOCASE ASC
    ''', [artistName]);

    return result.map((row) {
      return AlbumEntity(
        name: row['album'] as String,
        artist: row['artist'] as String,
        songCount: (row['song_count'] as num).toInt(),
        totalDurationMs: (row['total_duration_ms'] as num?)?.toInt() ?? 0,
        representativeMediaStoreId: (row['rep_id'] as num).toInt(),
        representativeFilePath: row['rep_path'] as String?,
      );
    }).toList();
  }

  /// Mengambil seluruh lagu milik satu artis tertentu
  Future<List<SongModel>> getSongsByArtist(String artistName) async {
    final db = await AppDatabase.instance.database;
    final result = await db.query(
      'songs',
      where: 'artist = ?',
      whereArgs: [artistName],
      orderBy: 'title COLLATE NOCASE ASC',
    );
    return result.map((row) => SongModel.fromMap(row)).toList();
  }

  /// Mengambil seluruh lagu dalam satu album tertentu
  Future<List<SongModel>> getSongsByAlbum(String albumName, String artistName) async {
    final db = await AppDatabase.instance.database;
    final result = await db.query(
      'songs',
      where: 'album = ? AND artist = ?',
      whereArgs: [albumName, artistName],
      orderBy: 'track_number ASC, title COLLATE NOCASE ASC',
    );
    return result.map((row) => SongModel.fromMap(row)).toList();
  }
}
