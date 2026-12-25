import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:reumenka/data/datasources/local/app_database.dart';
import 'package:reumenka/data/models/song_model.dart';
import 'package:reumenka/services/lrc_service.dart';
import 'package:reumenka/services/music_scanner_service.dart';

class FileOperationResult {
  final bool isSuccess;
  final String message;
  final String? newPath;
  final SongModel? updatedSong;

  const FileOperationResult({
    required this.isSuccess,
    required this.message,
    this.newPath,
    this.updatedSong,
  });
}

class FileOperationService {
  FileOperationService._internal();
  static final FileOperationService instance = FileOperationService._internal();

  static const MethodChannel _channel = MethodChannel('com.reumenka.player/media_store');

  /// Mengambil lokasi direktori Music resmi perangkat Android
  Future<String> getMusicRootDirectory() async {
    try {
      final path = await _channel.invokeMethod<String>('getMusicRootDirectory');
      if (path != null && path.isNotEmpty) {
        return path;
      }
    } catch (_) {}
    return '/storage/emulated/0/Music';
  }

  /// 1. RENAME FILE FISIK, IKUT SESUAIKAN .LRC PENDAMPING & UPDATE DATABASE ATOMIK
  Future<FileOperationResult> renameSong({
    required SongModel song,
    required String newNameWithoutExt,
  }) async {
    final trimmedName = newNameWithoutExt.trim();

    if (trimmedName.isEmpty) {
      return const FileOperationResult(isSuccess: false, message: 'Nama file tidak boleh kosong.');
    }
    final illegalChars = RegExp(r'[\\/:*?"<>|]');
    if (illegalChars.hasMatch(trimmedName)) {
      return const FileOperationResult(
        isSuccess: false,
        message: 'Nama file mengandung karakter yang dilarang (/ \\ : * ? " < > |).',
      );
    }

    final oldFile = File(song.filePath);
    if (!oldFile.existsSync()) {
      return const FileOperationResult(
        isSuccess: false,
        message: 'File asli tidak ditemukan di penyimpanan fisik.',
      );
    }

    final oldBaseName = p.basenameWithoutExtension(song.filePath);
    final extension = p.extension(song.filePath);
    final newFileName = '$trimmedName$extension';
    final directory = p.dirname(song.filePath);
    final newFilePath = p.join(directory, newFileName);

    if (File(newFilePath).existsSync() && newFilePath != song.filePath) {
      return const FileOperationResult(
        isSuccess: false,
        message: 'Sudah ada file dengan nama tersebut di folder ini.',
      );
    }

    try {
      final bool? success = await _channel.invokeMethod<bool>('renamePhysicalFile', {
        'oldPath': song.filePath,
        'newPath': newFilePath,
      });

      if (success != true) {
        return const FileOperationResult(
          isSuccess: false,
          message: 'Sistem Android menolak perubahan nama file fisik.',
        );
      }

      // Sinkronkan file .lrc pendamping jika ada
      await _syncCompanionLrcOnRename(
        oldAudioPath: song.filePath,
        newAudioPath: newFilePath,
        oldBaseName: oldBaseName,
        newBaseName: trimmedName,
      );

      final db = await AppDatabase.instance.database;
      final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;

      // Rename file fisik menjaga metadata Judul/Artis/Album tetap utuh terpisah
      await db.update(
        'songs',
        {
          'file_path': newFilePath,
          'file_name': newFileName,
          'date_modified': now,
        },
        where: 'id = ?',
        whereArgs: [song.id],
      );

      MusicScannerService.instance.clearArtworkCache(
        mediaStoreId: song.mediaStoreId,
        filePath: song.filePath,
      );

      final updatedSong = song.copyWithPhysicalPath(
        newFilePath: newFilePath,
        newFileName: newFileName,
        newFolderPath: directory,
        newDateModified: now,
      );

      return FileOperationResult(
        isSuccess: true,
        message: 'Nama file berhasil diubah menjadi "$newFileName".',
        newPath: newFilePath,
        updatedSong: updatedSong,
      );
    } catch (e) {
      return FileOperationResult(isSuccess: false, message: 'Terjadi kesalahan: $e');
    }
  }

  /// 2. MOVE FILE FISIK KE FOLDER TUJUAN (+ IKUT PINDAHKAN .LRC PENDAMPING)
  Future<FileOperationResult> moveSong({
    required SongModel song,
    required String targetDirectoryPath,
  }) async {
    final oldFile = File(song.filePath);
    if (!oldFile.existsSync()) {
      return const FileOperationResult(
        isSuccess: false,
        message: 'File asli tidak ditemukan di penyimpanan fisik.',
      );
    }

    final fileName = p.basename(song.filePath);
    final newFilePath = p.join(targetDirectoryPath, fileName);

    if (newFilePath == song.filePath) {
      return const FileOperationResult(
        isSuccess: false,
        message: 'Lagu sudah berada di folder tujuan tersebut.',
      );
    }

    if (File(newFilePath).existsSync()) {
      return const FileOperationResult(
        isSuccess: false,
        message: 'File dengan nama yang sama sudah ada di folder tujuan.',
      );
    }

    try {
      final bool? success = await _channel.invokeMethod<bool>('movePhysicalFile', {
        'sourcePath': song.filePath,
        'targetPath': newFilePath,
      });

      if (success != true) {
        return const FileOperationResult(
          isSuccess: false,
          message: 'Gagal memindahkan file ke folder tujuan.',
        );
      }

      // Ikut pindahkan file .lrc di folder yang sama bila ada
      final oldLrcPath = p.setExtension(song.filePath, '.lrc');
      final newLrcPath = p.setExtension(newFilePath, '.lrc');
      if (File(oldLrcPath).existsSync() && !File(newLrcPath).existsSync()) {
        try {
          await File(oldLrcPath).rename(newLrcPath);
        } catch (_) {}
      }

      final db = await AppDatabase.instance.database;
      final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;

      await db.update(
        'songs',
        {
          'file_path': newFilePath,
          'folder_path': targetDirectoryPath,
          'date_modified': now,
        },
        where: 'id = ?',
        whereArgs: [song.id],
      );

      MusicScannerService.instance.clearArtworkCache(
        mediaStoreId: song.mediaStoreId,
        filePath: song.filePath,
      );

      final updatedSong = song.copyWithPhysicalPath(
        newFilePath: newFilePath,
        newFileName: fileName,
        newFolderPath: targetDirectoryPath,
        newDateModified: now,
      );

      return FileOperationResult(
        isSuccess: true,
        message: 'Lagu berhasil dipindahkan ke ${p.basename(targetDirectoryPath)}.',
        newPath: newFilePath,
        updatedSong: updatedSong,
      );
    } catch (e) {
      return FileOperationResult(isSuccess: false, message: 'Terjadi kesalahan: $e');
    }
  }

  /// 3. TULIS METADATA PERMANEN KE TAG ID3 FILE .MP3 FISIK & UPDATE DATABASE
  Future<FileOperationResult> updateMp3Metadata({
    required SongModel song,
    required String newTitle,
    required String newArtist,
    required String newAlbum,
    String? newGenre,
    int? newYear,
    bool clearYear = false,
  }) async {
    if (p.extension(song.filePath).toLowerCase() != '.mp3') {
      return const FileOperationResult(
        isSuccess: false,
        message: 'Penulisan metadata permanen ke file fisik saat ini hanya mendukung format .mp3.',
      );
    }

    if (!File(song.filePath).existsSync()) {
      return const FileOperationResult(
        isSuccess: false,
        message: 'File fisik tidak ditemukan di penyimpanan.',
      );
    }

    final cleanTitle = newTitle.trim();
    if (cleanTitle.isEmpty) {
      return const FileOperationResult(
        isSuccess: false,
        message: 'Judul lagu tidak boleh kosong.',
      );
    }
    final cleanArtist = newArtist.trim().isNotEmpty ? newArtist.trim() : 'Unknown Artist';
    final cleanAlbum = newAlbum.trim().isNotEmpty ? newAlbum.trim() : 'Unknown Album';
    final cleanGenre = newGenre?.trim();
    final validYear = (newYear != null && newYear > 1900 && newYear <= 2100) ? newYear : null;

    try {
      final rawResult = await _channel.invokeMethod<Map<dynamic, dynamic>>('updateMp3Tags', {
        'filePath': song.filePath,
        'title': cleanTitle,
        'artist': cleanArtist,
        'album': cleanAlbum,
        if (cleanGenre != null) 'genre': cleanGenre,
        if (validYear != null) 'year': validYear,
        if (clearYear) 'clearYear': true,
      });

      final success = rawResult?['success'] == true;
      if (!success) {
        return const FileOperationResult(
          isSuccess: false,
          message: 'Gagal menulis tag metadata ke dalam file MP3.',
        );
      }

      final newSize = (rawResult?['fileSize'] as num?)?.toInt() ?? song.fileSize;
      final newMod = (rawResult?['dateModified'] as num?)?.toInt() ?? (DateTime.now().millisecondsSinceEpoch ~/ 1000);

      final updatedGenre = cleanGenre == null
          ? song.genre
          : (cleanGenre.isEmpty ? null : cleanGenre);
      final updatedYear = clearYear ? null : (validYear ?? song.year);

      final db = await AppDatabase.instance.database;
      await db.update(
        'songs',
        {
          'title': cleanTitle,
          'artist': cleanArtist,
          'album': cleanAlbum,
          'genre': updatedGenre,
          'year': updatedYear,
          'file_size': newSize,
          'date_modified': newMod,
        },
        where: 'id = ?',
        whereArgs: [song.id],
      );

      final updatedSong = SongModel(
        id: song.id,
        mediaStoreId: song.mediaStoreId,
        title: cleanTitle,
        artist: cleanArtist,
        album: cleanAlbum,
        albumArtist: song.albumArtist,
        genre: updatedGenre,
        year: updatedYear,
        trackNumber: song.trackNumber,
        durationMs: song.durationMs,
        fileSize: newSize,
        filePath: song.filePath,
        fileName: song.fileName,
        folderPath: song.folderPath,
        contentUri: song.contentUri,
        dateAdded: song.dateAdded,
        dateModified: newMod,
        fingerprint: song.fingerprint,
        hasCustomCover: song.hasCustomCover,
      );

      return FileOperationResult(
        isSuccess: true,
        message: 'Metadata berhasil ditulis permanen ke file MP3.',
        newPath: song.filePath,
        updatedSong: updatedSong,
      );
    } catch (e) {
      return FileOperationResult(isSuccess: false, message: 'Terjadi kesalahan: $e');
    }
  }

  /// 4. HAPUS FILE FISIK & HAPUS DARI DATABASE
  Future<FileOperationResult> deleteSong(SongModel song) async {
    try {
      final bool? success = await _channel.invokeMethod<bool>('deletePhysicalFile', {
        'filePath': song.filePath,
      });

      if (success != true) {
        return const FileOperationResult(
          isSuccess: false,
          message: 'Gagal menghapus file fisik dari penyimpanan.',
        );
      }

      final db = await AppDatabase.instance.database;
      await db.delete('songs', where: 'id = ?', whereArgs: [song.id]);

      MusicScannerService.instance.clearArtworkCache(
        mediaStoreId: song.mediaStoreId,
        filePath: song.filePath,
      );

      return const FileOperationResult(
        isSuccess: true,
        message: 'Lagu berhasil dihapus permanen dari penyimpanan.',
      );
    } catch (e) {
      return FileOperationResult(isSuccess: false, message: 'Terjadi kesalahan: $e');
    }
  }

  Future<void> _syncCompanionLrcOnRename({
    required String oldAudioPath,
    required String newAudioPath,
    required String oldBaseName,
    required String newBaseName,
  }) async {
    try {
      final oldSameLrc = p.setExtension(oldAudioPath, '.lrc');
      final newSameLrc = p.setExtension(newAudioPath, '.lrc');
      if (File(oldSameLrc).existsSync() && !File(newSameLrc).existsSync()) {
        await File(oldSameLrc).rename(newSameLrc);
      }

      final oldDedicatedLrc = p.join(LrcService.dedicatedLyricsDir, '$oldBaseName.lrc');
      final newDedicatedLrc = p.join(LrcService.dedicatedLyricsDir, '$newBaseName.lrc');
      if (File(oldDedicatedLrc).existsSync() && !File(newDedicatedLrc).existsSync()) {
        await File(oldDedicatedLrc).rename(newDedicatedLrc);
      }
    } catch (_) {}
  }
}
