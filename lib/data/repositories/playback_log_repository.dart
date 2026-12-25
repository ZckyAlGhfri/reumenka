import 'package:reumenka/data/datasources/local/app_database.dart';
import 'package:reumenka/data/models/song_model.dart';

class PlaybackLogEntry {
  final int id;
  final SongModel song;
  final int startedAt;
  final int durationPlayedMs;
  final bool isCompleted;
  final String sessionId;

  const PlaybackLogEntry({
    required this.id,
    required this.song,
    required this.startedAt,
    required this.durationPlayedMs,
    required this.isCompleted,
    required this.sessionId,
  });
}

class PlaybackLogRepository {
  PlaybackLogRepository._internal();
  static final PlaybackLogRepository instance = PlaybackLogRepository._internal();

  /// Menyimpan catatan pemutaran permanen ke tabel listening_logs
  Future<void> recordListeningLog({
    required int songId,
    required int startedAt,
    required int durationPlayedMs,
    required bool isCompleted,
    required String sessionId,
  }) async {
    final db = await AppDatabase.instance.database;
    await db.insert('listening_logs', {
      'song_id': songId,
      'started_at': startedAt,
      'duration_played_ms': durationPlayedMs,
      'is_completed': isCompleted ? 1 : 0,
      'session_id': sessionId,
    });
  }

  /// Mengambil semua log riwayat lengkap terurut dari yang terbaru
  Future<List<PlaybackLogEntry>> getFullHistoryLogs({int limit = 100}) async {
    final db = await AppDatabase.instance.database;
    final result = await db.rawQuery('''
      SELECT l.*, s.*, l.id AS log_id
      FROM listening_logs l
      JOIN songs s ON l.song_id = s.id
      ORDER BY l.started_at DESC
      LIMIT ?
    ''', [limit]);

    return result.map((row) {
      return PlaybackLogEntry(
        id: row['log_id'] as int,
        song: SongModel.fromMap(row),
        startedAt: row['started_at'] as int,
        durationPlayedMs: row['duration_played_ms'] as int,
        isCompleted: (row['is_completed'] as int) == 1,
        sessionId: row['session_id'] as String,
      );
    }).toList();
  }

  /// Menghitung total durasi mendengarkan hari ini (dalam milidetik)
  Future<int> getTodayListeningDurationMs() async {
    final db = await AppDatabase.instance.database;
    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day).millisecondsSinceEpoch ~/ 1000;

    final result = await db.rawQuery('''
      SELECT SUM(duration_played_ms) AS total_ms
      FROM listening_logs
      WHERE started_at >= ?
    ''', [startOfDay]);

    return (result.first['total_ms'] as num?)?.toInt() ?? 0;
  }
}