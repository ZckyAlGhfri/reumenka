import 'dart:async';
import 'package:reumenka/data/datasources/local/app_database.dart';
import 'package:reumenka/data/models/song_model.dart';
import 'package:reumenka/data/repositories/playback_log_repository.dart';
import 'package:sqflite/sqflite.dart';

class SessionTrackingService {
  SessionTrackingService._internal();
  static final SessionTrackingService instance = SessionTrackingService._internal();

  static const String _minDurationKey = 'min_duration_ms';
  int _minDurationMs = 30000;
  bool _loadedSetting = false;

  String _currentSessionId = '';
  DateTime? _lastActivityTime;

  // State Pelacakan Lagu Aktif
  SongModel? _activeSong;
  DateTime? _songStartTime;
  int _activeListeningMs = 0;
  Timer? _tickerTimer;

  Future<int> getMinDurationMs() async {
    if (!_loadedSetting) {
      await _loadMinDurationSetting();
    }
    return _minDurationMs;
  }

  Future<void> setMinDurationMs(int ms) async {
    _minDurationMs = ms.clamp(10000, 120000);
    _loadedSetting = true;
    final db = await AppDatabase.instance.database;
    await db.insert(
      'settings',
      {'key': _minDurationKey, 'value': '$_minDurationMs'},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> _loadMinDurationSetting() async {
    try {
      final db = await AppDatabase.instance.database;
      final rows = await db.query(
        'settings',
        columns: ['value'],
        where: 'key = ?',
        whereArgs: [_minDurationKey],
        limit: 1,
      );
      if (rows.isNotEmpty) {
        final parsed = int.tryParse(rows.first['value'] as String? ?? '');
        if (parsed != null && parsed >= 10000 && parsed <= 120000) {
          _minDurationMs = parsed;
        }
      }
      _loadedSetting = true;
    } catch (_) {}
  }

  String get currentSessionId {
    final now = DateTime.now();
    // Jika tidak ada aktivitas mendengarkan selama lebih dari 20 menit, buat sesi baru
    if (_lastActivityTime == null || now.difference(_lastActivityTime!).inMinutes > 20) {
      _currentSessionId = 'SES_${now.millisecondsSinceEpoch}';
    }
    _lastActivityTime = now;
    return _currentSessionId;
  }

  /// Dipanggil saat sebuah lagu baru mulai diputar
  void startTracking(SongModel song) {
    commitCurrentSession();
    if (!_loadedSetting) {
      unawaited(_loadMinDurationSetting());
    }

    _activeSong = song;
    _songStartTime = DateTime.now();
    _activeListeningMs = 0;

    _tickerTimer?.cancel();
    _tickerTimer = Timer.periodic(const Duration(milliseconds: 500), (timer) {
      _activeListeningMs += 500;
    });
  }

  /// Dipanggil saat lagu selesai atau diganti ke lagu berikutnya
  void commitCurrentSession({bool forcedCompleted = false}) {
    _tickerTimer?.cancel();
    _tickerTimer = null;

    if (_activeSong == null || _songStartTime == null || _activeSong!.id == null) {
      return;
    }

    final durationPlayed = _activeListeningMs;
    final totalDuration = _activeSong!.durationMs;

    if (durationPlayed >= _minDurationMs || forcedCompleted) {
      final isCompleted = forcedCompleted || (totalDuration > 0 && (durationPlayed / totalDuration) >= 0.85);

      PlaybackLogRepository.instance.recordListeningLog(
        songId: _activeSong!.id!,
        startedAt: _songStartTime!.millisecondsSinceEpoch ~/ 1000,
        durationPlayedMs: durationPlayed,
        isCompleted: isCompleted,
        sessionId: currentSessionId,
      );
    }

    _activeSong = null;
    _songStartTime = null;
    _activeListeningMs = 0;
  }
}
