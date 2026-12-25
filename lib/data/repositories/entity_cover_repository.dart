import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:reumenka/data/datasources/local/app_database.dart';
import 'package:sqflite/sqflite.dart';

enum EntityCoverType {
  artist('artist'),
  album('album'),
  playlist('playlist');

  final String dbName;
  const EntityCoverType(this.dbName);
}

class EntityCoverRepository {
  EntityCoverRepository._internal();
  static final EntityCoverRepository instance =
      EntityCoverRepository._internal();

  /// Incremented whenever any Artist/Album/Playlist cover changes so UI updates immediately.
  final ValueNotifier<int> coverRevision = ValueNotifier<int>(0);

  final Map<String, String?> _memoryCache = {};

  static String artistKey(String artistName) => artistName.trim().toLowerCase();

  static String albumKey(String albumName, [String? artistName]) {
    final a = albumName.trim().toLowerCase();
    final ar = artistName?.trim().toLowerCase() ?? '';
    return ar.isEmpty ? a : '$a||$ar';
  }

  static String playlistKey(int playlistId) => 'playlist_$playlistId';

  String _cacheKey(EntityCoverType type, String key) => '${type.dbName}::$key';

  String? getCachedCoverPathSync(EntityCoverType type, String key) {
    final path = _memoryCache[_cacheKey(type, key)];
    if (path != null && File(path).existsSync()) return path;
    return null;
  }

  Future<String?> getCoverPath(EntityCoverType type, String key) async {
    final cKey = _cacheKey(type, key);
    if (_memoryCache.containsKey(cKey)) {
      final cached = _memoryCache[cKey];
      if (cached == null) return null;
      if (await File(cached).exists()) return cached;
      _memoryCache.remove(cKey);
    }

    final db = await AppDatabase.instance.database;
    if (type == EntityCoverType.playlist && key.startsWith('playlist_')) {
      final id = int.tryParse(key.substring('playlist_'.length));
      if (id != null) {
        final pRows = await db.query(
          'playlists',
          columns: ['artwork_path'],
          where: 'id = ?',
          whereArgs: [id],
          limit: 1,
        );
        if (pRows.isNotEmpty) {
          final pPath = pRows.first['artwork_path'] as String?;
          if (pPath != null && pPath.isNotEmpty && await File(pPath).exists()) {
            _memoryCache[cKey] = pPath;
            return pPath;
          }
        }
      }
    }

    final rows = await db.query(
      'entity_covers',
      columns: ['image_path'],
      where: 'entity_type = ? AND entity_key = ?',
      whereArgs: [type.dbName, key],
      limit: 1,
    );

    if (rows.isEmpty) {
      _memoryCache[cKey] = null;
      return null;
    }

    final path = rows.first['image_path'] as String?;
    if (path != null && path.isNotEmpty && await File(path).exists()) {
      _memoryCache[cKey] = path;
      return path;
    }

    _memoryCache[cKey] = null;
    return null;
  }

  Future<String?> saveCustomCover({
    required EntityCoverType type,
    required String key,
    required String sourceFilePath,
  }) async {
    final srcFile = File(sourceFilePath);
    if (!await srcFile.exists()) return null;

    final docsDir = await getApplicationDocumentsDirectory();
    final coversDir = Directory(p.join(docsDir.path, 'entity_covers'));
    if (!await coversDir.exists()) {
      await coversDir.create(recursive: true);
    }

    final ext = p.extension(sourceFilePath).isNotEmpty
        ? p.extension(sourceFilePath)
        : '.jpg';
    final safeHash = key.hashCode.abs();
    final ts = DateTime.now().millisecondsSinceEpoch;
    final destPath = p.join(coversDir.path, '${type.dbName}_${safeHash}_$ts$ext');

    // Clean previous stored file if any
    final oldPath = await getCoverPath(type, key);
    if (oldPath != null && oldPath != destPath) {
      final oldFile = File(oldPath);
      if (await oldFile.exists()) {
        try {
          await oldFile.delete();
        } catch (_) {}
      }
    }

    await srcFile.copy(destPath);

    final db = await AppDatabase.instance.database;
    await db.insert(
      'entity_covers',
      {
        'entity_type': type.dbName,
        'entity_key': key,
        'image_path': destPath,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );

    if (type == EntityCoverType.playlist && key.startsWith('playlist_')) {
      final id = int.tryParse(key.substring('playlist_'.length));
      if (id != null) {
        final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
        await db.update(
          'playlists',
          {'artwork_path': destPath, 'updated_at': now},
          where: 'id = ?',
          whereArgs: [id],
        );
      }
    }

    _memoryCache[_cacheKey(type, key)] = destPath;
    coverRevision.value++;
    return destPath;
  }

  Future<void> clearCustomCover({
    required EntityCoverType type,
    required String key,
  }) async {
    final oldPath = await getCoverPath(type, key);
    if (oldPath != null) {
      final f = File(oldPath);
      if (await f.exists()) {
        try {
          await f.delete();
        } catch (_) {}
      }
    }

    final db = await AppDatabase.instance.database;
    await db.delete(
      'entity_covers',
      where: 'entity_type = ? AND entity_key = ?',
      whereArgs: [type.dbName, key],
    );

    if (type == EntityCoverType.playlist && key.startsWith('playlist_')) {
      final id = int.tryParse(key.substring('playlist_'.length));
      if (id != null) {
        final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
        await db.update(
          'playlists',
          {'artwork_path': null, 'updated_at': now},
          where: 'id = ?',
          whereArgs: [id],
        );
      }
    }

    _memoryCache[_cacheKey(type, key)] = null;
    coverRevision.value++;
  }
}
