import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:reumenka/data/datasources/local/app_database.dart';
import 'package:reumenka/data/models/song_model.dart';
import 'package:reumenka/services/permission_service.dart';

class ScanResult {
  final int totalFound;
  final int totalImported;
  final int totalIgnored;
  final int totalMovedRelinked;
  final int totalRemoved;

  const ScanResult({
    required this.totalFound,
    required this.totalImported,
    required this.totalIgnored,
    this.totalMovedRelinked = 0,
    this.totalRemoved = 0,
  });
}

class ArtworkUpdateResult {
  final bool isSuccess;
  final String message;
  final int newFileSize;
  final int newDateModified;

  const ArtworkUpdateResult({
    required this.isSuccess,
    required this.message,
    this.newFileSize = 0,
    this.newDateModified = 0,
  });
}

class MusicScannerService {
  MusicScannerService._internal();
  static final MusicScannerService instance = MusicScannerService._internal();

  static const MethodChannel _channel = MethodChannel('com.reumenka.player/media_store');

  static const int _maxThumbCacheEntries = 180;
  static const int _maxArtworkCacheEntries = 30;

  final Map<String, Uint8List?> _artworkMemoryCache = {};
  final Map<String, Uint8List?> _thumbMemoryCache = {};
  final Map<int, String> _mediaStorePathCache = {};

  void _putWithLimit(
    Map<String, Uint8List?> cache,
    String key,
    Uint8List? value,
    int maxEntries,
  ) {
    if (cache.containsKey(key)) {
      cache.remove(key);
    } else if (cache.length >= maxEntries) {
      cache.remove(cache.keys.first);
    }
    cache[key] = value;
  }

  void registerSongPaths(List<SongModel> songs) {
    for (final s in songs) {
      if (s.filePath.isNotEmpty) {
        _mediaStorePathCache[s.mediaStoreId] = s.filePath;
      }
    }
  }

  void clearArtworkCache({int? mediaStoreId, String? filePath}) {
    if (filePath != null && filePath.isNotEmpty) {
      _artworkMemoryCache.remove(filePath);
      _thumbMemoryCache.remove(filePath);
    }
    if (mediaStoreId != null) {
      final cachedPath = _mediaStorePathCache[mediaStoreId];
      if (cachedPath != null) {
        _artworkMemoryCache.remove(cachedPath);
        _thumbMemoryCache.remove(cachedPath);
      }
      _artworkMemoryCache.remove('id_$mediaStoreId');
      _thumbMemoryCache.remove('id_$mediaStoreId');
    }
  }

  String _cacheKeyFor(int songId, String? filePath) {
    final resolved = (filePath != null && filePath.isNotEmpty) ? filePath : _mediaStorePathCache[songId];
    return (resolved != null && resolved.isNotEmpty) ? resolved : 'id_$songId';
  }

  bool isThumbnailCached(int songId, {String? filePath}) {
    return _thumbMemoryCache.containsKey(_cacheKeyFor(songId, filePath));
  }

  Uint8List? getCachedThumbnailSync(int songId, {String? filePath}) {
    return _thumbMemoryCache[_cacheKeyFor(songId, filePath)];
  }

  Future<ScanResult> scanAndSyncMusic() async {
    final hasPermission = await PermissionService.instance.hasAudioPermission();
    if (!hasPermission) {
      final status = await PermissionService.instance.requestAudioPermission();
      if (!status.isGranted) {
        throw Exception("Izin akses file musik (READ_MEDIA_AUDIO) belum diaktifkan.");
      }
    }

    final db = await AppDatabase.instance.database;

    final settingsResult = await db.query(
      'settings',
      where: 'key = ?',
      whereArgs: ['min_duration_ms'],
    );
    int minDurationMs = 30000;
    if (settingsResult.isNotEmpty) {
      minDurationMs = int.tryParse(settingsResult.first['value'] as String) ?? 30000;
    }

    final List<dynamic>? rawSongs = await _channel.invokeMethod<List<dynamic>>('querySongs');
    if (rawSongs == null || rawSongs.isEmpty) {
      return const ScanResult(totalFound: 0, totalImported: 0, totalIgnored: 0);
    }

    final existingRows = await db.query('songs');
    final Map<int, Map<String, dynamic>> byMediaStoreId = {};
    final Map<String, Map<String, dynamic>> byFilePath = {};
    final Map<String, List<Map<String, dynamic>>> byFingerprint = {};

    for (final row in existingRows) {
      final msId = row['media_store_id'] as int;
      final path = row['file_path'] as String;
      final fp = row['fingerprint'] as String?;
      byMediaStoreId[msId] = row;
      byFilePath[path] = row;
      if (fp != null && fp.isNotEmpty) {
        byFingerprint.putIfAbsent(fp, () => []).add(row);
      }
    }

    // Kumpulkan file yang butuh dihitung sidik jarinya (file baru / berpindah / belum punya fingerprint)
    final List<String> pathsNeedingFingerprint = [];
    final List<Map<String, dynamic>> validItems = [];
    int ignoredCount = 0;

    for (final raw in rawSongs) {
      final item = Map<String, dynamic>.from(raw as Map);
      final int msId = item['id'] as int;
      final String titleRaw = (item['title'] as String?)?.trim() ?? '';
      final String displayName = item['displayName'] as String? ?? '';
      final String title = titleRaw.isNotEmpty ? titleRaw : displayName;
      final int duration = (item['duration'] as num?)?.toInt() ?? 0;
      final String dataPath = item['data'] as String? ?? '';

      if (duration < minDurationMs || _isIgnoredAudio(dataPath, title)) {
        ignoredCount++;
        continue;
      }

      if (dataPath.isNotEmpty) {
        _mediaStorePathCache[msId] = dataPath;
      }

      final existingById = byMediaStoreId[msId];
      final existingByPath = byFilePath[dataPath];
      final existing = existingById ?? existingByPath;
      final existingFp = existing?['fingerprint'] as String?;

      if (dataPath.isNotEmpty && (existing == null || existingFp == null || existingFp.isEmpty)) {
        pathsNeedingFingerprint.add(dataPath);
      }

      validItems.add(item);
    }

    // Hitung fingerprint secara batch di native thread agar cepat & tidak memblokir UI
    Map<String, String?> computedFingerprints = {};
    if (pathsNeedingFingerprint.isNotEmpty) {
      try {
        final rawMap = await _channel.invokeMethod<Map<dynamic, dynamic>>(
          'computeFingerprintsBatch',
          {'filePaths': pathsNeedingFingerprint},
        );
        if (rawMap != null) {
          computedFingerprints = rawMap.map((k, v) => MapEntry(k.toString(), v?.toString()));
        }
      } catch (_) {}
    }

    // Baca metadata langsung dari file fisik jika file berubah eksternal atau belum punya genre/year
    final Map<String, Map<String, dynamic>?> externalFileMetadata = {};
    for (final item in validItems) {
      final int msId = item['id'] as int;
      final String dataPath = item['data'] as String? ?? '';
      final int size = (item['size'] as num?)?.toInt() ?? 0;
      final int dateModified = (item['dateModified'] as num?)?.toInt() ?? 0;

      final existing = byMediaStoreId[msId] ?? byFilePath[dataPath];
      final needsBackfill = existing == null ||
          ((existing['genre'] as String?)?.trim().isEmpty ?? true) ||
          (existing['year'] as int?) == null;
      final oldSize = existing?['file_size'] as int? ?? 0;
      final oldMod = existing?['date_modified'] as int? ?? 0;
      final changedExternally = existing != null && (oldSize != size || oldMod != dateModified);

      if (dataPath.isNotEmpty && (changedExternally || needsBackfill)) {
        try {
          final meta = await _channel.invokeMethod<Map<dynamic, dynamic>>(
            'readAudioMetadata',
            {'filePath': dataPath},
          );
          if (meta != null) {
            externalFileMetadata[dataPath] = Map<String, dynamic>.from(meta);
          }
        } catch (_) {}
      }
    }

    int importedCount = 0;
    int relinkedCount = 0;
    int removedCount = 0;
    final Set<int> seenDbIds = {};

    await db.transaction((txn) async {
      for (final item in validItems) {
        final int msId = item['id'] as int;
        final String displayName = item['displayName'] as String? ?? '';
        final String titleRaw = (item['title'] as String?)?.trim() ?? '';
        final String artistRaw = (item['artist'] as String?)?.trim() ?? '';
        final String albumRaw = (item['album'] as String?)?.trim() ?? '';
        final int duration = (item['duration'] as num?)?.toInt() ?? 0;
        final int size = (item['size'] as num?)?.toInt() ?? 0;
        final String dataPath = item['data'] as String? ?? '';
        final String contentUri = item['contentUri'] as String? ?? '';
        final int dateAdded = (item['dateAdded'] as num?)?.toInt() ?? 0;
        final int dateModified = (item['dateModified'] as num?)?.toInt() ?? 0;
        final String folderPath = _extractFolderPath(dataPath);

        final fallbackTitle = titleRaw.isNotEmpty ? titleRaw : p.basenameWithoutExtension(displayName);
        final fallbackArtist = (artistRaw.isNotEmpty && artistRaw != '<unknown>') ? artistRaw : 'Unknown Artist';
        final fallbackAlbum = (albumRaw.isNotEmpty && albumRaw != '<unknown>') ? albumRaw : 'Unknown Album';

        Map<String, dynamic>? matchedRow = byMediaStoreId[msId] ?? byFilePath[dataPath];
        bool isRelinkedFromMove = false;

        final String? newFp = computedFingerprints[dataPath] ?? matchedRow?['fingerprint'] as String?;

        // Jika tidak cocok via ID/path, cari lewat sidik jari (file dipindah/rename di File Manager luar)
        if (matchedRow == null && newFp != null && newFp.isNotEmpty) {
          final candidates = byFingerprint[newFp] ?? [];
          for (final candidate in candidates) {
            final candId = candidate['id'] as int;
            final oldPath = candidate['file_path'] as String;
            if (!seenDbIds.contains(candId) && (oldPath.isEmpty || !File(oldPath).existsSync())) {
              matchedRow = candidate;
              isRelinkedFromMove = true;
              break;
            }
          }
        }

        if (matchedRow != null) {
          final dbId = matchedRow['id'] as int;
          seenDbIds.add(dbId);

          final oldSize = matchedRow['file_size'] as int? ?? 0;
          final oldMod = matchedRow['date_modified'] as int? ?? 0;
          final fileChangedExternally = (oldSize != size || oldMod != dateModified);

          final Map<String, Object?> updateFields = {
            'media_store_id': msId,
            'duration_ms': duration,
            'file_size': size,
            'file_path': dataPath,
            'file_name': displayName,
            'folder_path': folderPath,
            'content_uri': contentUri,
            'date_modified': dateModified,
            if (newFp != null && newFp.isNotEmpty) 'fingerprint': newFp,
          };

          // Jangan timpa metadata yang sudah ada kecuali file fisik memang berubah di luar aplikasi
          final directMeta = externalFileMetadata[dataPath];
          if (fileChangedExternally) {
            clearArtworkCache(mediaStoreId: msId, filePath: dataPath);
            final extTitle = (directMeta?['title'] as String?)?.trim();
            final extArtist = (directMeta?['artist'] as String?)?.trim();
            final extAlbum = (directMeta?['album'] as String?)?.trim();
            final extAlbumArtist = (directMeta?['albumArtist'] as String?)?.trim();

            updateFields['title'] = (extTitle != null && extTitle.isNotEmpty) ? extTitle : fallbackTitle;
            updateFields['artist'] = (extArtist != null && extArtist.isNotEmpty) ? extArtist : fallbackArtist;
            updateFields['album'] = (extAlbum != null && extAlbum.isNotEmpty) ? extAlbum : fallbackAlbum;
            if (extAlbumArtist != null) {
              updateFields['album_artist'] = extAlbumArtist.isNotEmpty ? extAlbumArtist : null;
            }
          } else {
            final existingAlbumArtist = (matchedRow['album_artist'] as String?)?.trim() ?? '';
            final extAlbumArtist = (directMeta?['albumArtist'] as String?)?.trim() ?? '';
            if (existingAlbumArtist.isEmpty && extAlbumArtist.isNotEmpty) {
              updateFields['album_artist'] = extAlbumArtist;
            }
          }

          // Backfill genre & tahun rilis jika di DB masih kosong
          final existingGenre = (matchedRow['genre'] as String?)?.trim() ?? '';
          final extGenre = (directMeta?['genre'] as String?)?.trim() ?? '';
          if ((existingGenre.isEmpty || fileChangedExternally) && extGenre.isNotEmpty) {
            updateFields['genre'] = extGenre;
          }
          final existingYear = matchedRow['year'] as int?;
          final extYear = (directMeta?['year'] as num?)?.toInt() ?? (item['year'] as num?)?.toInt();
          if ((existingYear == null || fileChangedExternally) && extYear != null && extYear > 1900) {
            updateFields['year'] = extYear;
          }

          await txn.update(
            'songs',
            updateFields,
            where: 'id = ?',
            whereArgs: [dbId],
          );

          if (isRelinkedFromMove) {
            relinkedCount++;
          }
        } else {
          final directMeta = externalFileMetadata[dataPath];
          final extGenre = (directMeta?['genre'] as String?)?.trim();
          final extAlbumArtist = (directMeta?['albumArtist'] as String?)?.trim();
          final extYear = (directMeta?['year'] as num?)?.toInt() ?? (item['year'] as num?)?.toInt();

          final songModel = SongModel(
            mediaStoreId: msId,
            title: fallbackTitle,
            artist: fallbackArtist,
            album: fallbackAlbum,
            albumArtist: (extAlbumArtist != null && extAlbumArtist.isNotEmpty) ? extAlbumArtist : null,
            genre: (extGenre != null && extGenre.isNotEmpty) ? extGenre : null,
            year: (extYear != null && extYear > 1900) ? extYear : null,
            durationMs: duration,
            fileSize: size,
            filePath: dataPath,
            fileName: displayName,
            folderPath: folderPath,
            contentUri: contentUri,
            dateAdded: dateAdded,
            dateModified: dateModified,
            fingerprint: newFp,
            hasCustomCover: false,
          );
          final insertedId = await txn.insert('songs', songModel.toMap());
          seenDbIds.add(insertedId);
        }

        importedCount++;
      }

      // Bersihkan lagu yang file fisiknya sudah dihapus dari penyimpanan
      for (final oldRow in existingRows) {
        final oldId = oldRow['id'] as int;
        if (!seenDbIds.contains(oldId)) {
          final oldPath = oldRow['file_path'] as String;
          if (oldPath.isEmpty || !File(oldPath).existsSync()) {
            await txn.delete('songs', where: 'id = ?', whereArgs: [oldId]);
            removedCount++;
          }
        }
      }
    });

    _artworkMemoryCache.clear();
    _thumbMemoryCache.clear();

    return ScanResult(
      totalFound: rawSongs.length,
      totalImported: importedCount,
      totalIgnored: ignoredCount,
      totalMovedRelinked: relinkedCount,
      totalRemoved: removedCount,
    );
  }

  /// Mengambil thumbnail ringan (max 180px) untuk daftar lagu agar scroll tetap sangat mulus.
  Future<Uint8List?> getSongThumbnail(int songId, {String? filePath}) {
    return _loadArtworkInternal(
      songId,
      filePath: filePath,
      maxDim: 180,
      cache: _thumbMemoryCache,
    );
  }

  /// Membaca hanya gambar sampul yang benar-benar tertanam di dalam file audio (HD max 720px).
  /// Mengembalikan null jika file tidak memiliki sampul tertanam (sehingga UI memakai sampul default Reumenka).
  Future<Uint8List?> getSongArtwork(int songId, {String? filePath}) {
    return _loadArtworkInternal(
      songId,
      filePath: filePath,
      maxDim: 720,
      cache: _artworkMemoryCache,
    );
  }

  Future<Uint8List?> _loadArtworkInternal(
    int songId, {
    String? filePath,
    required int maxDim,
    required Map<String, Uint8List?> cache,
  }) async {
    String? resolvedPath = filePath;
    if (resolvedPath == null || resolvedPath.isEmpty) {
      resolvedPath = _mediaStorePathCache[songId];
    }
    if (resolvedPath == null || resolvedPath.isEmpty) {
      final db = await AppDatabase.instance.database;
      final rows = await db.query(
        'songs',
        columns: ['file_path'],
        where: 'media_store_id = ?',
        whereArgs: [songId],
        limit: 1,
      );
      if (rows.isNotEmpty) {
        resolvedPath = rows.first['file_path'] as String?;
        if (resolvedPath != null && resolvedPath.isNotEmpty) {
          _mediaStorePathCache[songId] = resolvedPath;
        }
      }
    }

    final cacheKey = (resolvedPath != null && resolvedPath.isNotEmpty) ? resolvedPath : 'id_$songId';
    if (cache.containsKey(cacheKey)) {
      final hit = cache.remove(cacheKey);
      cache[cacheKey] = hit;
      return hit;
    }

    try {
      final Uint8List? bytes = await _channel.invokeMethod<Uint8List>('getArtwork', {
        'id': songId,
        'filePath': resolvedPath,
        'maxDim': maxDim,
      });
      final limit = maxDim <= 240 ? _maxThumbCacheEntries : _maxArtworkCacheEntries;
      _putWithLimit(cache, cacheKey, bytes, limit);
      return bytes;
    } catch (_) {
      cache[cacheKey] = null;
      return null;
    }
  }

  /// Menanamkan sampul lagu secara permanen ke dalam file fisik .mp3
  Future<ArtworkUpdateResult> setCustomCover(SongModel song, Uint8List imageBytes) async {
    if (p.extension(song.filePath).toLowerCase() != '.mp3') {
      return const ArtworkUpdateResult(
        isSuccess: false,
        message: 'Penulisan sampul permanen ke file fisik saat ini hanya mendukung format .mp3.',
      );
    }

    if (!File(song.filePath).existsSync()) {
      return const ArtworkUpdateResult(
        isSuccess: false,
        message: 'File lagu tidak ditemukan di penyimpanan fisik.',
      );
    }

    try {
      final rawResult = await _channel.invokeMethod<Map<dynamic, dynamic>>('updateMp3Tags', {
        'filePath': song.filePath,
        'artworkBytes': imageBytes,
        'removeArtwork': false,
      });

      final success = rawResult?['success'] == true;
      if (!success) {
        return const ArtworkUpdateResult(
          isSuccess: false,
          message: 'Gagal menanamkan sampul ke file MP3.',
        );
      }

      final newSize = (rawResult?['fileSize'] as num?)?.toInt() ?? song.fileSize;
      final newMod = (rawResult?['dateModified'] as num?)?.toInt() ?? (DateTime.now().millisecondsSinceEpoch ~/ 1000);

      final db = await AppDatabase.instance.database;
      await db.update(
        'songs',
        {
          'file_size': newSize,
          'date_modified': newMod,
          'has_custom_cover': 1,
        },
        where: 'id = ?',
        whereArgs: [song.id],
      );

      await _deleteLegacyCustomCoverFile(song.mediaStoreId);
      clearArtworkCache(mediaStoreId: song.mediaStoreId, filePath: song.filePath);

      return ArtworkUpdateResult(
        isSuccess: true,
        message: 'Sampul berhasil ditanamkan ke file MP3 secara permanen.',
        newFileSize: newSize,
        newDateModified: newMod,
      );
    } catch (e) {
      return ArtworkUpdateResult(
        isSuccess: false,
        message: 'Terjadi kesalahan saat menyimpan sampul: $e',
      );
    }
  }

  /// Menghapus sampul dari file .mp3 fisik agar kembali menggunakan sampul default Reumenka
  Future<ArtworkUpdateResult> removeCustomCover(SongModel song) async {
    if (p.extension(song.filePath).toLowerCase() != '.mp3') {
      return const ArtworkUpdateResult(
        isSuccess: false,
        message: 'Penghapusan sampul file fisik saat ini hanya mendukung format .mp3.',
      );
    }

    try {
      final rawResult = await _channel.invokeMethod<Map<dynamic, dynamic>>('updateMp3Tags', {
        'filePath': song.filePath,
        'removeArtwork': true,
      });

      final success = rawResult?['success'] == true;
      if (!success) {
        return const ArtworkUpdateResult(
          isSuccess: false,
          message: 'Gagal menghapus sampul dari file MP3.',
        );
      }

      final newSize = (rawResult?['fileSize'] as num?)?.toInt() ?? song.fileSize;
      final newMod = (rawResult?['dateModified'] as num?)?.toInt() ?? (DateTime.now().millisecondsSinceEpoch ~/ 1000);

      final db = await AppDatabase.instance.database;
      await db.update(
        'songs',
        {
          'file_size': newSize,
          'date_modified': newMod,
          'has_custom_cover': 0,
        },
        where: 'id = ?',
        whereArgs: [song.id],
      );

      await _deleteLegacyCustomCoverFile(song.mediaStoreId);
      clearArtworkCache(mediaStoreId: song.mediaStoreId, filePath: song.filePath);

      return ArtworkUpdateResult(
        isSuccess: true,
        message: 'Sampul dihapus. Lagu kini menggunakan sampul default Reumenka.',
        newFileSize: newSize,
        newDateModified: newMod,
      );
    } catch (e) {
      return ArtworkUpdateResult(
        isSuccess: false,
        message: 'Terjadi kesalahan saat menghapus sampul: $e',
      );
    }
  }

  Future<void> _deleteLegacyCustomCoverFile(int mediaStoreId) async {
    try {
      final docDir = await getApplicationDocumentsDirectory();
      final legacyFile = File(p.join(docDir.path, 'custom_covers', '$mediaStoreId.jpg'));
      if (legacyFile.existsSync()) {
        await legacyFile.delete();
      }
    } catch (_) {}
  }

  bool _isIgnoredAudio(String path, String title) {
    final lowerPath = path.toLowerCase();
    final lowerTitle = title.toLowerCase();

    if (lowerPath.contains('/whatsapp/media/whatsapp voice notes/') ||
        lowerPath.contains('/whatsapp/media/whatsapp audio/') ||
        lowerPath.contains('/telegram/telegram audio/') ||
        lowerPath.contains('/notifications/') ||
        lowerPath.contains('/ringtones/') ||
        lowerPath.contains('/alarms/') ||
        lowerPath.contains('/recordings/')) {
      return true;
    }

    if (lowerTitle.startsWith('ptt-') || lowerTitle.startsWith('aud-')) {
      return true;
    }

    return false;
  }

  String _extractFolderPath(String fullPath) {
    final lastSlashIndex = fullPath.lastIndexOf('/');
    if (lastSlashIndex != -1) {
      return fullPath.substring(0, lastSlashIndex);
    }
    return fullPath;
  }
}
