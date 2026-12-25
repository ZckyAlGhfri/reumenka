import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:reumenka/data/datasources/local/app_database.dart';
import 'package:reumenka/data/repositories/entity_cover_repository.dart';

class BackupResult {
  final bool isSuccess;
  final String message;

  const BackupResult({
    required this.isSuccess,
    required this.message,
  });
}

class BackupService {
  BackupService._internal();
  static final BackupService instance = BackupService._internal();

  static const String backupDirPath = '/storage/emulated/0/Music/Reumenka/Backup';
  static const String backupDbName = 'reumenka_backup.db';

  Future<String> getBackupFilePath() async {
    return p.join(backupDirPath, backupDbName);
  }

  Future<bool> hasBackupFile() async {
    return File(p.join(backupDirPath, backupDbName)).exists();
  }

  Future<BackupResult> exportBackup() async {
    try {
      final db = await AppDatabase.instance.database;
      // Flush pending WAL changes into the main database file before copying
      try {
        await db.rawQuery('PRAGMA wal_checkpoint(FULL)');
      } catch (_) {}

      final docsDir = await getApplicationDocumentsDirectory();
      final liveDbFile = File(p.join(docsDir.path, 'reumenka.db'));
      if (!await liveDbFile.exists()) {
        return const BackupResult(
          isSuccess: false,
          message: 'Database belum ditemukan untuk di-backup.',
        );
      }

      final backupDir = Directory(backupDirPath);
      if (!await backupDir.exists()) {
        await backupDir.create(recursive: true);
      }

      final destDbFile = File(p.join(backupDirPath, backupDbName));
      await liveDbFile.copy(destDbFile.path);

      // Backup custom entity covers if any
      final liveCoversDir = Directory(p.join(docsDir.path, 'entity_covers'));
      if (await liveCoversDir.exists()) {
        final destCoversDir = Directory(p.join(backupDirPath, 'entity_covers'));
        if (!await destCoversDir.exists()) {
          await destCoversDir.create(recursive: true);
        }
        await for (final entity in liveCoversDir.list()) {
          if (entity is File) {
            final name = p.basename(entity.path);
            await entity.copy(p.join(destCoversDir.path, name));
          }
        }
      }

      return const BackupResult(
        isSuccess: true,
        message: 'Backup tersimpan di Music/Reumenka/Backup.',
      );
    } catch (e) {
      return BackupResult(
        isSuccess: false,
        message: 'Gagal membuat backup: $e',
      );
    }
  }

  Future<BackupResult> restoreBackup() async {
    try {
      final backupDbFile = File(p.join(backupDirPath, backupDbName));
      if (!await backupDbFile.exists()) {
        return const BackupResult(
          isSuccess: false,
          message: 'File backup tidak ditemukan di Music/Reumenka/Backup.',
        );
      }

      final docsDir = await getApplicationDocumentsDirectory();
      final liveDbPath = p.join(docsDir.path, 'reumenka.db');

      await AppDatabase.instance.closeDatabase();

      // Remove stale WAL/SHM sidecar files if present
      for (final suffix in ['-wal', '-shm']) {
        final f = File('$liveDbPath$suffix');
        if (await f.exists()) {
          await f.delete();
        }
      }

      await backupDbFile.copy(liveDbPath);

      // Restore custom entity covers if present
      final backupCoversDir = Directory(p.join(backupDirPath, 'entity_covers'));
      if (await backupCoversDir.exists()) {
        final liveCoversDir = Directory(p.join(docsDir.path, 'entity_covers'));
        if (!await liveCoversDir.exists()) {
          await liveCoversDir.create(recursive: true);
        }
        await for (final entity in backupCoversDir.list()) {
          if (entity is File) {
            final name = p.basename(entity.path);
            await entity.copy(p.join(liveCoversDir.path, name));
          }
        }
      }

      // Re-open DB so any needed migrations run cleanly and refresh cover cache
      await AppDatabase.instance.database;
      EntityCoverRepository.instance.coverRevision.value++;

      return const BackupResult(
        isSuccess: true,
        message: 'Data Statistik, Playlist & Favorit berhasil dipulihkan!',
      );
    } catch (e) {
      return BackupResult(
        isSuccess: false,
        message: 'Gagal memulihkan backup: $e',
      );
    }
  }
}
