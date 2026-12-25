import 'package:reumenka/data/datasources/local/app_database.dart';
import 'package:reumenka/data/models/song_model.dart';

class PlaylistEntity {
  final int id;
  final String name;
  final String? description;
  final String? artworkPath;
  final int songCount;
  final int createdAt;
  final int updatedAt;

  const PlaylistEntity({
    required this.id,
    required this.name,
    this.description,
    this.artworkPath,
    required this.songCount,
    required this.createdAt,
    required this.updatedAt,
  });

  factory PlaylistEntity.fromMap(Map<String, dynamic> map) {
    return PlaylistEntity(
      id: map['id'] as int,
      name: map['name'] as String,
      description: map['description'] as String?,
      artworkPath: map['artwork_path'] as String?,
      songCount: (map['song_count'] as num?)?.toInt() ?? 0,
      createdAt: map['created_at'] as int,
      updatedAt: map['updated_at'] as int,
    );
  }
}

class PlaylistRepository {
  PlaylistRepository._internal();
  static final PlaylistRepository instance = PlaylistRepository._internal();

  /// Mengambil semua playlist beserta jumlah lagunya
  Future<List<PlaylistEntity>> getAllPlaylists() async {
    final db = await AppDatabase.instance.database;
    final result = await db.rawQuery('''
      SELECT p.*, COUNT(ps.id) AS song_count
      FROM playlists p
      LEFT JOIN playlist_songs ps ON p.id = ps.playlist_id
      GROUP BY p.id
      ORDER BY p.updated_at DESC
    ''');

    return result.map((row) => PlaylistEntity.fromMap(row)).toList();
  }

  /// Membuat playlist baru
  Future<int> createPlaylist(String name, [String? description]) async {
    final db = await AppDatabase.instance.database;
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    return await db.insert('playlists', {
      'name': name.trim(),
      'description': description?.trim(),
      'created_at': now,
      'updated_at': now,
    });
  }

  /// Mengubah nama playlist
  Future<void> renamePlaylist(int playlistId, String newName) async {
    final db = await AppDatabase.instance.database;
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    await db.update(
      'playlists',
      {'name': newName.trim(), 'updated_at': now},
      where: 'id = ?',
      whereArgs: [playlistId],
    );
  }

  /// Menghapus playlist (relasi playlist_songs otomatis terhapus berkat ON DELETE CASCADE)
  Future<void> deletePlaylist(int playlistId) async {
    final db = await AppDatabase.instance.database;
    await db.delete('playlists', where: 'id = ?', whereArgs: [playlistId]);
  }

  /// Menambahkan lagu ke playlist
  Future<bool> addSongToPlaylist(int playlistId, int songId) async {
    final db = await AppDatabase.instance.database;

    // Periksa apakah lagu sudah ada di playlist ini
    final exists = await db.query(
      'playlist_songs',
      where: 'playlist_id = ? AND song_id = ?',
      whereArgs: [playlistId, songId],
    );
    if (exists.isNotEmpty) return false;

    // Dapatkan posisi urutan terakhir
    final lastOrderResult = await db.rawQuery(
      'SELECT MAX(sort_order) as max_order FROM playlist_songs WHERE playlist_id = ?',
      [playlistId],
    );
    final currentMax = (lastOrderResult.first['max_order'] as num?)?.toInt() ?? -1;
    final newOrder = currentMax + 1;

    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    await db.transaction((txn) async {
      await txn.insert('playlist_songs', {
        'playlist_id': playlistId,
        'song_id': songId,
        'sort_order': newOrder,
      });
      await txn.update(
        'playlists',
        {'updated_at': now},
        where: 'id = ?',
        whereArgs: [playlistId],
      );
    });

    return true;
  }

  /// Menghapus lagu tertentu dari playlist
  Future<void> removeSongFromPlaylist(int playlistId, int songId) async {
    final db = await AppDatabase.instance.database;
    await db.delete(
      'playlist_songs',
      where: 'playlist_id = ? AND song_id = ?',
      whereArgs: [playlistId, songId],
    );
  }

  /// Mengambil seluruh lagu di dalam satu playlist secara terurut (sort_order ASC)
  Future<List<SongModel>> getSongsInPlaylist(int playlistId) async {
    final db = await AppDatabase.instance.database;
    final result = await db.rawQuery('''
      SELECT s.*
      FROM playlist_songs ps
      JOIN songs s ON ps.song_id = s.id
      WHERE ps.playlist_id = ?
      ORDER BY ps.sort_order ASC
    ''', [playlistId]);

    return result.map((row) => SongModel.fromMap(row)).toList();
  }

  /// Reorder lagu secara permanen (Drag & Drop atomic update)
  Future<void> reorderSongs(int playlistId, int oldIndex, int newIndex) async {
    final db = await AppDatabase.instance.database;

    // Ambil semua entri relasi playlist saat ini
    final entries = await db.query(
      'playlist_songs',
      columns: ['id'],
      where: 'playlist_id = ?',
      whereArgs: [playlistId],
      orderBy: 'sort_order ASC',
    );

    final itemIds = entries.map((e) => e['id'] as int).toList();
    if (oldIndex < 0 || oldIndex >= itemIds.length || newIndex < 0 || newIndex > itemIds.length) {
      return;
    }

    if (oldIndex < newIndex) {
      newIndex -= 1;
    }
    final movedItem = itemIds.removeAt(oldIndex);
    itemIds.insert(newIndex, movedItem);

    // Simpan urutan baru ke database dalam satu transaksi batch
    await db.transaction((txn) async {
      for (int i = 0; i < itemIds.length; i++) {
        await txn.update(
          'playlist_songs',
          {'sort_order': i},
          where: 'id = ?',
          whereArgs: [itemIds[i]],
        );
      }
    });
  }
}