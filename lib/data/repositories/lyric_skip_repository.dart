import 'package:reumenka/data/datasources/local/app_database.dart';
import 'package:reumenka/data/models/song_model.dart';
import 'package:sqflite/sqflite.dart';

class LyricSkipRepository {
  LyricSkipRepository._internal();
  static final LyricSkipRepository instance = LyricSkipRepository._internal();

  String _songKeyFor(SongModel song) {
    if (song.id != null) return 'SONG_${song.id}';
    return song.filePath;
  }

  /// Mengambil peta override status skip baris lirik (index -> isSkipped) untuk suatu lagu.
  /// Hanya menerapkan override jika teks baris cocok agar aman bila file .lrc diedit ulang.
  Future<Map<int, bool>> getSkipOverrides(SongModel song, List<String> currentLineTexts) async {
    final db = await AppDatabase.instance.database;
    final key = _songKeyFor(song);

    final rows = await db.query(
      'lyric_skip_lines',
      where: 'song_key = ?',
      whereArgs: [key],
    );

    final Map<int, bool> result = {};
    for (final row in rows) {
      final index = row['line_index'] as int;
      final savedText = row['line_text'] as String;
      final isSkipped = (row['is_skipped'] as int) == 1;

      if (index >= 0 && index < currentLineTexts.length && currentLineTexts[index] == savedText) {
        result[index] = isSkipped;
      }
    }
    return result;
  }

  /// Menyimpan status skip/non-lirik untuk satu baris tertentu secara permanen per lagu.
  Future<void> setSkipOverride({
    required SongModel song,
    required int lineIndex,
    required String lineText,
    required bool isSkipped,
  }) async {
    final db = await AppDatabase.instance.database;
    final key = _songKeyFor(song);

    await db.insert(
      'lyric_skip_lines',
      {
        'song_key': key,
        'line_index': lineIndex,
        'line_text': lineText,
        'is_skipped': isSkipped ? 1 : 0,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
