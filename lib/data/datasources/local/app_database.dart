import 'dart:async';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

class AppDatabase {
  static const String _databaseName = 'reumenka.db';
  static const int _databaseVersion = 5; // Naikkan ke versi 5 (song_hooks)

  AppDatabase._internal();
  static final AppDatabase instance = AppDatabase._internal();

  Database? _database;

  Future<Database> get database async {
    if (_database != null && _database!.isOpen) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<void> closeDatabase() async {
    if (_database != null && _database!.isOpen) {
      await _database!.close();
    }
    _database = null;
  }

  Future<Database> _initDatabase() async {
    final docsDir = await getApplicationDocumentsDirectory();
    final dbPath = p.join(docsDir.path, _databaseName);

    return await openDatabase(
      dbPath,
      version: _databaseVersion,
      onConfigure: _onConfigure,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  Future<void> _onCreate(Database db, int version) async {
    // 1. TABEL SONGS
    await db.execute('''
      CREATE TABLE songs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        media_store_id INTEGER UNIQUE NOT NULL,
        title TEXT NOT NULL,
        artist TEXT NOT NULL,
        album TEXT NOT NULL,
        album_artist TEXT,
        genre TEXT,
        year INTEGER,
        track_number INTEGER,
        duration_ms INTEGER NOT NULL,
        file_size INTEGER NOT NULL,
        file_path TEXT NOT NULL,
        file_name TEXT NOT NULL,
        folder_path TEXT NOT NULL,
        content_uri TEXT,
        date_added INTEGER NOT NULL,
        date_modified INTEGER NOT NULL,
        fingerprint TEXT,
        has_custom_cover INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('CREATE INDEX idx_songs_title ON songs(title)');
    await db.execute('CREATE INDEX idx_songs_artist ON songs(artist)');
    await db.execute('CREATE INDEX idx_songs_album ON songs(album)');
    await db.execute('CREATE INDEX idx_songs_folder ON songs(folder_path)');

    // 2. TABEL PLAYLISTS
    await db.execute('''
      CREATE TABLE playlists (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        description TEXT,
        artwork_path TEXT,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');

    // 3. TABEL PLAYLIST_SONGS
    await db.execute('''
      CREATE TABLE playlist_songs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        playlist_id INTEGER NOT NULL,
        song_id INTEGER NOT NULL,
        sort_order INTEGER NOT NULL,
        FOREIGN KEY (playlist_id) REFERENCES playlists (id) ON DELETE CASCADE,
        FOREIGN KEY (song_id) REFERENCES songs (id) ON DELETE CASCADE
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_playlist_songs_order ON playlist_songs(playlist_id, sort_order)',
    );

    // 4. TABEL FAVORITES
    await db.execute('''
      CREATE TABLE favorites (
        song_id INTEGER PRIMARY KEY,
        created_at INTEGER NOT NULL,
        FOREIGN KEY (song_id) REFERENCES songs (id) ON DELETE CASCADE
      )
    ''');

    // 5. TABEL PLAY_HISTORY (UNTUK RECENTLY PLAYED UI - 10 LAGU)
    await db.execute('''
      CREATE TABLE play_history (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        song_id INTEGER NOT NULL,
        played_at INTEGER NOT NULL,
        duration_played_ms INTEGER NOT NULL,
        is_completed INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (song_id) REFERENCES songs (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('CREATE INDEX idx_history_played_at ON play_history(played_at)');

    // 6. TABEL SETTINGS
    await db.execute('''
      CREATE TABLE settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');

    await db.insert('settings', {
      'key': 'min_duration_ms',
      'value': '30000',
    });

    // 7. TABEL LISTENING_LOGS (JURNAL PEMUTARAN LENGKAP & SESI UNTUK STATS & WRAPPED)
    await _createListeningLogsTable(db);

    // 8. TABEL LYRIC_SKIP_LINES (PENANDA BARIS NON-LIRIK PER LAGU UNTUK SHARE CARD)
    await _createLyricSkipLinesTable(db);

    // 9. TABEL ENTITY_COVERS (SAMPUL KUSTOM ARTIS & ALBUM)
    await _createEntityCoversTable(db);

    // 10. TABEL SONG_HOOKS (DETIK REFF MANUAL PER LAGU UNTUK REUMENKA STATS)
    await _createSongHooksTable(db);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await _createListeningLogsTable(db);
    }
    if (oldVersion < 3) {
      await _addHasCustomCoverColumn(db);
      await _createLyricSkipLinesTable(db);
    }
    if (oldVersion < 4) {
      await _createEntityCoversTable(db);
    }
    if (oldVersion < 5) {
      await _createSongHooksTable(db);
    }
  }

  Future<void> _addHasCustomCoverColumn(Database db) async {
    final cols = await db.rawQuery('PRAGMA table_info(songs)');
    final hasCol = cols.any((c) => c['name'] == 'has_custom_cover');
    if (!hasCol) {
      await db.execute('ALTER TABLE songs ADD COLUMN has_custom_cover INTEGER NOT NULL DEFAULT 0');
    }
  }

  Future<void> _createLyricSkipLinesTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS lyric_skip_lines (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        song_key TEXT NOT NULL,
        line_index INTEGER NOT NULL,
        line_text TEXT NOT NULL,
        is_skipped INTEGER NOT NULL,
        UNIQUE(song_key, line_index)
      )
    ''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_lyric_skip_song ON lyric_skip_lines(song_key)');
  }

  Future<void> _createListeningLogsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS listening_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        song_id INTEGER NOT NULL,
        started_at INTEGER NOT NULL,
        duration_played_ms INTEGER NOT NULL,
        is_completed INTEGER NOT NULL DEFAULT 0,
        session_id TEXT NOT NULL,
        FOREIGN KEY (song_id) REFERENCES songs (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('CREATE INDEX IF NOT EXISTS idx_logs_started_at ON listening_logs(started_at)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_logs_session ON listening_logs(session_id)');
  }

  Future<void> _createEntityCoversTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS entity_covers (
        entity_type TEXT NOT NULL,
        entity_key TEXT NOT NULL,
        image_path TEXT NOT NULL,
        PRIMARY KEY (entity_type, entity_key)
      )
    ''');
  }

  Future<void> _createSongHooksTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS song_hooks (
        song_id INTEGER PRIMARY KEY,
        reff_start_ms INTEGER NOT NULL,
        FOREIGN KEY (song_id) REFERENCES songs (id) ON DELETE CASCADE
      )
    ''');
  }

  Future<List<String>> getCreatedTables() async {
    final db = await database;
    final result = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%' AND name NOT LIKE 'android_%'",
    );
    return result.map((row) => row['name'] as String).toList();
  }
}