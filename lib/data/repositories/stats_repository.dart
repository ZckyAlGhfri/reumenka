import 'package:reumenka/data/datasources/local/app_database.dart';
import 'package:sqflite/sqflite.dart';

enum StatsLanguage {
  id('id', 'ID', 'Indonesia'),
  en('en', 'EN', 'English');

  final String code;
  final String shortCode;
  final String displayName;

  const StatsLanguage(this.code, this.shortCode, this.displayName);

  static StatsLanguage fromCode(String? raw) =>
      raw == 'en' ? StatsLanguage.en : StatsLanguage.id;
}

enum StatsPeriod {
  days7('7 Hari', '7 Hari Terakhir', 7),
  month1('1 Bulan', '30 Hari Terakhir', 30),
  months3('3 Bulan', '90 Hari Terakhir', 90),
  months6('6 Bulan', '180 Hari Terakhir', 180),
  year1('1 Tahun', '365 Hari Terakhir', 365),
  allTime('Semua', 'Sepanjang Waktu', null);

  final String shortLabel;
  final String fullLabel;
  final int? days;

  const StatsPeriod(this.shortLabel, this.fullLabel, this.days);

  String shortLabelFor(StatsLanguage lang) {
    if (lang == StatsLanguage.id) return shortLabel;
    return switch (this) {
      StatsPeriod.days7 => '7 Days',
      StatsPeriod.month1 => '1 Month',
      StatsPeriod.months3 => '3 Months',
      StatsPeriod.months6 => '6 Months',
      StatsPeriod.year1 => '1 Year',
      StatsPeriod.allTime => 'All Time',
    };
  }

  String fullLabelFor(StatsLanguage lang) {
    if (lang == StatsLanguage.id) return fullLabel;
    return switch (this) {
      StatsPeriod.days7 => 'Last 7 Days',
      StatsPeriod.month1 => 'Last 30 Days',
      StatsPeriod.months3 => 'Last 90 Days',
      StatsPeriod.months6 => 'Last 180 Days',
      StatsPeriod.year1 => 'Last 365 Days',
      StatsPeriod.allTime => 'All Time',
    };
  }

  int? get startTimestampSec {
    if (days == null) return null;
    final now = DateTime.now();
    final start = now.subtract(Duration(days: days!));
    return start.millisecondsSinceEpoch ~/ 1000;
  }

  String get dateRangeText => dateRangeTextFor(StatsLanguage.id);

  String dateRangeTextFor(StatsLanguage lang) {
    if (days == null) {
      return lang == StatsLanguage.en ? 'All Time' : 'Sepanjang Waktu';
    }
    final now = DateTime.now();
    final start = now.subtract(Duration(days: days!));
    return '${_formatShortDate(start, lang)} – ${_formatShortDate(now, lang)}';
  }

  static String _formatShortDate(DateTime dt, StatsLanguage lang) {
    const monthsId = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];
    const monthsEn = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final m = lang == StatsLanguage.en ? monthsEn : monthsId;
    return '${dt.day} ${m[dt.month - 1]} ${dt.year}';
  }
}

enum StatsSortOption {
  mostPlays('Putar Terbanyak'),
  mostMinutes('Paling lama didengar'),
  recent('Terakhir Diputar');

  final String label;
  const StatsSortOption(this.label);
}

class SongArtworkRef {
  final int songId;
  final int mediaStoreId;
  final String filePath;

  const SongArtworkRef({
    required this.songId,
    required this.mediaStoreId,
    required this.filePath,
  });
}

class SongStatItem {
  final int songId;
  final String title;
  final String artist;
  final String album;
  final String? genre;
  final int? year;
  final int mediaStoreId;
  final String filePath;
  final int durationMs;
  final int playCount;
  final int totalDurationMs;
  final int completedCount;
  final int lastPlayedAt;

  const SongStatItem({
    required this.songId,
    required this.title,
    required this.artist,
    required this.album,
    this.genre,
    this.year,
    required this.mediaStoreId,
    required this.filePath,
    required this.durationMs,
    required this.playCount,
    required this.totalDurationMs,
    required this.completedCount,
    required this.lastPlayedAt,
  });

  double get completionRate =>
      playCount == 0 ? 0.0 : (completedCount / playCount).clamp(0.0, 1.0);

  SongArtworkRef get artworkRef => SongArtworkRef(
        songId: songId,
        mediaStoreId: mediaStoreId,
        filePath: filePath,
      );
}

class ArtistStatItem {
  final String artist;
  final int playCount;
  final int totalDurationMs;
  final int uniqueSongCount;
  final SongArtworkRef? representativeArtwork;

  const ArtistStatItem({
    required this.artist,
    required this.playCount,
    required this.totalDurationMs,
    required this.uniqueSongCount,
    this.representativeArtwork,
  });
}

class AlbumStatItem {
  final String album;
  final String artist;
  final int playCount;
  final int totalDurationMs;
  final int uniqueSongCount;
  final SongArtworkRef? representativeArtwork;

  const AlbumStatItem({
    required this.album,
    required this.artist,
    required this.playCount,
    required this.totalDurationMs,
    required this.uniqueSongCount,
    this.representativeArtwork,
  });
}

class PlaylistStatItem {
  final int playlistId;
  final String name;
  final int playCount;
  final int totalDurationMs;
  final int songCount;
  final List<SongArtworkRef> previewArtworks;

  const PlaylistStatItem({
    required this.playlistId,
    required this.name,
    required this.playCount,
    required this.totalDurationMs,
    required this.songCount,
    required this.previewArtworks,
  });
}

class GenreStatItem {
  final String genre;
  final int playCount;
  final int totalDurationMs;
  final int uniqueSongCount;
  final SongStatItem topSong;

  const GenreStatItem({
    required this.genre,
    required this.playCount,
    required this.totalDurationMs,
    required this.uniqueSongCount,
    required this.topSong,
  });
}

class StatsLogEntry {
  final int id;
  final int songId;
  final String title;
  final String artist;
  final String album;
  final int mediaStoreId;
  final String filePath;
  final int startedAt;
  final int durationPlayedMs;
  final bool isCompleted;

  const StatsLogEntry({
    required this.id,
    required this.songId,
    required this.title,
    required this.artist,
    required this.album,
    required this.mediaStoreId,
    required this.filePath,
    required this.startedAt,
    required this.durationPlayedMs,
    required this.isCompleted,
  });
}

class StatsSummary {
  final StatsPeriod period;
  final int totalDurationMs;
  final int todayDurationMs;
  final int totalPlayCount;
  final int totalCompletedCount;
  final int uniqueSongsCount;
  final int uniqueArtistsCount;
  final int activeDaysCount;
  final List<int> hourlyDurationMs;
  final Map<int, SongStatItem> hourlyTopSongs;
  final int peakHour;
  final SongStatItem? firstSong;
  final int? firstSongPlayedAt;
  final SongStatItem? mostLoyalSong;
  final SongStatItem? mostReplayedTrack;
  final SongStatItem? mostTimeSpentTrack;
  final List<SongStatItem> topSongs;
  final List<SongStatItem> topSongsByPlays;
  final List<ArtistStatItem> topArtists;
  final List<AlbumStatItem> topAlbums;
  final List<PlaylistStatItem> topPlaylists;
  final List<GenreStatItem> topGenres;
  final int? averageReleaseYear;
  final int validYearSongsCount;
  final List<StatsLogEntry> recentLogs;

  const StatsSummary({
    required this.period,
    required this.totalDurationMs,
    required this.todayDurationMs,
    required this.totalPlayCount,
    required this.totalCompletedCount,
    required this.uniqueSongsCount,
    required this.uniqueArtistsCount,
    required this.activeDaysCount,
    required this.hourlyDurationMs,
    this.hourlyTopSongs = const {},
    required this.peakHour,
    required this.firstSong,
    this.firstSongPlayedAt,
    required this.mostLoyalSong,
    this.mostReplayedTrack,
    this.mostTimeSpentTrack,
    required this.topSongs,
    this.topSongsByPlays = const [],
    required this.topArtists,
    required this.topAlbums,
    required this.topPlaylists,
    this.topGenres = const [],
    this.averageReleaseYear,
    this.validYearSongsCount = 0,
    required this.recentLogs,
  });

  int get totalMinutes => (totalDurationMs / 60000).round();
  int get todayMinutes => (todayDurationMs / 60000).round();
  bool get hasData => totalPlayCount > 0 && totalDurationMs > 0;

  /// Aturan C: Lagu Teratas = jumlah putar terbanyak, seri diputus oleh total durasi.
  List<SongStatItem> get topSongsRanked =>
      topSongsByPlays.isNotEmpty ? topSongsByPlays : StatsRepository.rankTopSongsByPlays(topSongs);
}

class StatsRepository {
  StatsRepository._internal();
  static final StatsRepository instance = StatsRepository._internal();

  static const String _userNameSettingKey = 'user_display_name';
  static const String _statsLangSettingKey = 'stats_language';

  Future<StatsLanguage> getStatsLanguage() async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query(
      'settings',
      columns: ['value'],
      where: 'key = ?',
      whereArgs: [_statsLangSettingKey],
      limit: 1,
    );
    if (rows.isEmpty) return StatsLanguage.id;
    return StatsLanguage.fromCode(rows.first['value'] as String?);
  }

  Future<void> setStatsLanguage(StatsLanguage language) async {
    final db = await AppDatabase.instance.database;
    await db.insert(
      'settings',
      {'key': _statsLangSettingKey, 'value': language.code},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<String> getUserDisplayName() async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query(
      'settings',
      columns: ['value'],
      where: 'key = ?',
      whereArgs: [_userNameSettingKey],
      limit: 1,
    );
    if (rows.isEmpty) return '';
    return (rows.first['value'] as String? ?? '').trim();
  }

  Future<void> setUserDisplayName(String name) async {
    final db = await AppDatabase.instance.database;
    final cleaned = name.trim();
    if (cleaned.isEmpty) {
      await db.delete(
        'settings',
        where: 'key = ?',
        whereArgs: [_userNameSettingKey],
      );
      return;
    }
    await db.insert(
      'settings',
      {'key': _userNameSettingKey, 'value': cleaned},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<int?> createPlaylistFromTopSongs({
    required String playlistName,
    required List<int> songIds,
  }) async {
    if (songIds.isEmpty) return null;
    final db = await AppDatabase.instance.database;
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;

    return await db.transaction((txn) async {
      final playlistId = await txn.insert('playlists', {
        'name': playlistName.trim(),
        'description': 'Dibuat otomatis dari Reumenka Stats',
        'created_at': now,
        'updated_at': now,
      });

      for (int i = 0; i < songIds.length; i++) {
        await txn.insert('playlist_songs', {
          'playlist_id': playlistId,
          'song_id': songIds[i],
          'sort_order': i,
        });
      }
      return playlistId;
    });
  }

  static List<SongStatItem> rankTopSongsByPlays(Iterable<SongStatItem> items) {
    final list = List<SongStatItem>.from(items);
    list.sort((a, b) {
      final cmp = b.playCount.compareTo(a.playCount);
      return cmp != 0 ? cmp : b.totalDurationMs.compareTo(a.totalDurationMs);
    });
    return list;
  }

  Future<StatsSummary> getStatsSummary({
    required StatsPeriod period,
    StatsSortOption sortOption = StatsSortOption.mostPlays,
  }) async {
    final db = await AppDatabase.instance.database;
    final startSec = period.startTimestampSec;
    final whereClause = startSec != null ? 'WHERE l.started_at >= ?' : '';
    final whereArgs = startSec != null ? <Object>[startSec] : <Object>[];

    final rawLogs = await db.rawQuery('''
      SELECT
        l.id,
        l.song_id,
        l.started_at,
        l.duration_played_ms,
        l.is_completed,
        s.title,
        s.artist,
        s.album,
        s.album_artist,
        s.genre,
        s.year,
        s.media_store_id,
        s.file_path,
        s.duration_ms
      FROM listening_logs l
      LEFT JOIN songs s ON l.song_id = s.id
      $whereClause
      ORDER BY l.started_at DESC
    ''', whereArgs);

    final now = DateTime.now();
    final todayStartSec =
        DateTime(now.year, now.month, now.day).millisecondsSinceEpoch ~/ 1000;
    final todayRows = await db.rawQuery('''
      SELECT COALESCE(SUM(duration_played_ms), 0) AS total
      FROM listening_logs
      WHERE started_at >= ?
    ''', [todayStartSec]);
    final todayDurationMs = (todayRows.first['total'] as int?) ?? 0;

    int totalDurationMs = 0;
    int totalCompletedCount = 0;
    final uniqueSongIds = <int>{};
    final uniqueArtists = <String>{};
    final activeDayKeys = <String>{};
    final hourlyDurationMs = List<int>.filled(24, 0);
    final hourlySongDuration = List.generate(24, (_) => <int, int>{});

    final songAgg = <int, _MutableSongAgg>{};
    final artistAgg = <String, _MutableArtistAgg>{};
    final albumAgg = <String, _MutableAlbumAgg>{};
    final genreAgg = <String, _MutableGenreAgg>{};
    final recentLogs = <StatsLogEntry>[];

    Map<String, Object?>? earliestValidRow;

    for (final row in rawLogs) {
      final durationMs = (row['duration_played_ms'] as int?) ?? 0;
      final startedAt = (row['started_at'] as int?) ?? 0;
      final isCompleted = ((row['is_completed'] as int?) ?? 0) == 1;
      final songId = (row['song_id'] as int?) ?? 0;

      totalDurationMs += durationMs;
      if (isCompleted) totalCompletedCount++;

      final dt = DateTime.fromMillisecondsSinceEpoch(startedAt * 1000);
      hourlyDurationMs[dt.hour] += durationMs;
      activeDayKeys.add('${dt.year}-${dt.month}-${dt.day}');

      final title = row['title'] as String?;
      if (title == null) continue;

      earliestValidRow = row;
      hourlySongDuration[dt.hour][songId] =
          (hourlySongDuration[dt.hour][songId] ?? 0) + durationMs;

      final artist = _normalizeLabel(row['artist'] as String?, 'Artis Tak Dikenal');
      final album = _normalizeLabel(row['album'] as String?, 'Single / Lainnya');
      final albumArtist = _normalizeLabel(row['album_artist'] as String?, '');
      final rawGenre = (row['genre'] as String?)?.trim();
      final genre = (rawGenre != null && rawGenre.isNotEmpty) ? rawGenre : null;
      final rawYear = (row['year'] as num?)?.toInt();
      final year = (rawYear != null && rawYear > 1950 && rawYear <= now.year + 1)
          ? rawYear
          : null;
      final mediaStoreId = (row['media_store_id'] as int?) ?? 0;
      final filePath = (row['file_path'] as String?) ?? '';
      final songDurationMs = (row['duration_ms'] as int?) ?? 0;

      uniqueSongIds.add(songId);
      if (artist != 'Artis Tak Dikenal') {
        uniqueArtists.add(artist.toLowerCase());
      }

      if (recentLogs.length < 150) {
        recentLogs.add(
          StatsLogEntry(
            id: (row['id'] as int?) ?? 0,
            songId: songId,
            title: title,
            artist: artist,
            album: album,
            mediaStoreId: mediaStoreId,
            filePath: filePath,
            startedAt: startedAt,
            durationPlayedMs: durationMs,
            isCompleted: isCompleted,
          ),
        );
      }

      final sAgg = songAgg.putIfAbsent(
        songId,
        () => _MutableSongAgg(
          songId: songId,
          title: title,
          artist: artist,
          album: album,
          genre: genre,
          year: year,
          mediaStoreId: mediaStoreId,
          filePath: filePath,
          durationMs: songDurationMs,
        ),
      );
      sAgg.playCount++;
      sAgg.totalDurationMs += durationMs;
      if (isCompleted) sAgg.completedCount++;
      if (startedAt > sAgg.lastPlayedAt) sAgg.lastPlayedAt = startedAt;

      final artRef = SongArtworkRef(
        songId: songId,
        mediaStoreId: mediaStoreId,
        filePath: filePath,
      );

      final artistKey = artist.toLowerCase();
      final arAgg = artistAgg.putIfAbsent(
        artistKey,
        () => _MutableArtistAgg(artist: artist),
      );
      arAgg.playCount++;
      arAgg.totalDurationMs += durationMs;
      arAgg.songIds.add(songId);
      arAgg.representativeArtwork ??= artRef;

      final albumKey = albumArtist.isNotEmpty
          ? '${album.toLowerCase()}||${albumArtist.toLowerCase()}'
          : album.toLowerCase();
      final alAgg = albumAgg.putIfAbsent(
        albumKey,
        () => _MutableAlbumAgg(
          album: album,
          albumArtist: albumArtist.isNotEmpty ? albumArtist : null,
        ),
      );
      alAgg.playCount++;
      alAgg.totalDurationMs += durationMs;
      alAgg.songIds.add(songId);
      if (artist != 'Artis Tak Dikenal') {
        alAgg.distinctArtists.add(artist);
      }
      alAgg.representativeArtwork ??= artRef;

      if (genre != null) {
        final gKey = genre.toLowerCase();
        final gAgg = genreAgg.putIfAbsent(
          gKey,
          () => _MutableGenreAgg(genre: genre),
        );
        gAgg.playCount++;
        gAgg.totalDurationMs += durationMs;
        gAgg.songIds.add(songId);
      }
    }

    int peakHour = 20;
    int maxHourMs = -1;
    for (int h = 0; h < 24; h++) {
      if (hourlyDurationMs[h] > maxHourMs) {
        maxHourMs = hourlyDurationMs[h];
        peakHour = h;
      }
    }

    final hourlyTopSongs = <int, SongStatItem>{};
    for (int h = 0; h < 24; h++) {
      final hourMap = hourlySongDuration[h];
      if (hourMap.isEmpty) continue;
      int? bestSongId;
      int bestMs = -1;
      hourMap.forEach((sid, ms) {
        if (ms > bestMs) {
          bestMs = ms;
          bestSongId = sid;
        }
      });
      if (bestSongId != null && songAgg[bestSongId!] != null) {
        hourlyTopSongs[h] = songAgg[bestSongId!]!.toItem();
      }
    }

    final allSongItems = songAgg.values.map((e) => e.toItem()).toList();
    final topSongs = List<SongStatItem>.from(allSongItems);
    _sortSongs(topSongs, sortOption);

    final topSongsByPlays = rankTopSongsByPlays(allSongItems);

    final topSongsByDuration = List<SongStatItem>.from(allSongItems);
    _sortSongs(topSongsByDuration, StatsSortOption.mostMinutes);

    final topArtists = artistAgg.values
        .where((e) => e.artist != 'Artis Tak Dikenal')
        .map((e) => e.toItem())
        .toList();
    if (topArtists.isEmpty) {
      topArtists.addAll(artistAgg.values.map((e) => e.toItem()));
    }
    topArtists.sort((a, b) {
      if (sortOption == StatsSortOption.mostPlays) {
        final cmp = b.playCount.compareTo(a.playCount);
        return cmp != 0 ? cmp : b.totalDurationMs.compareTo(a.totalDurationMs);
      }
      final cmp = b.totalDurationMs.compareTo(a.totalDurationMs);
      return cmp != 0 ? cmp : b.playCount.compareTo(a.playCount);
    });

    final topAlbums = albumAgg.values
        .where((e) {
          final lower = e.album.trim().toLowerCase();
          return lower != 'single / lainnya' &&
              lower != 'unknown album' &&
              e.songIds.isNotEmpty;
        })
        .map((e) => e.toItem())
        .toList();
    topAlbums.sort((a, b) {
      final cmp = b.totalDurationMs.compareTo(a.totalDurationMs);
      return cmp != 0 ? cmp : b.playCount.compareTo(a.playCount);
    });

    final topGenres = <GenreStatItem>[];
    for (final g in genreAgg.values) {
      final genreSongs = g.songIds
          .map((sid) => songAgg[sid]?.toItem())
          .whereType<SongStatItem>()
          .toList()
        ..sort((a, b) => b.totalDurationMs.compareTo(a.totalDurationMs));
      if (genreSongs.isEmpty) continue;
      topGenres.add(
        GenreStatItem(
          genre: g.genre,
          playCount: g.playCount,
          totalDurationMs: g.totalDurationMs,
          uniqueSongCount: g.songIds.length,
          topSong: genreSongs.first,
        ),
      );
    }
    topGenres.sort((a, b) {
      final cmp = b.totalDurationMs.compareTo(a.totalDurationMs);
      return cmp != 0 ? cmp : b.playCount.compareTo(a.playCount);
    });

    int yearWeightedSum = 0;
    int yearWeightTotal = 0;
    int validYearSongsCount = 0;
    for (final s in allSongItems) {
      if (s.year != null && s.year! > 1950) {
        validYearSongsCount++;
        final weight = s.playCount.clamp(1, 50);
        yearWeightedSum += s.year! * weight;
        yearWeightTotal += weight;
      }
    }
    final averageReleaseYear = yearWeightTotal > 0
        ? (yearWeightedSum / yearWeightTotal).round()
        : null;

    SongStatItem? firstSong;
    int? firstSongPlayedAt;
    if (earliestValidRow != null) {
      final sid = (earliestValidRow['song_id'] as int?) ?? 0;
      firstSong = songAgg[sid]?.toItem();
      firstSongPlayedAt = earliestValidRow['started_at'] as int?;
    }

    SongStatItem? mostLoyalSong;
    final loyalCandidates = songAgg.values
        .where((s) => s.playCount >= 2 && s.completedCount > 0)
        .map((s) => s.toItem())
        .toList();
    if (loyalCandidates.isNotEmpty) {
      loyalCandidates.sort((a, b) {
        final rateCmp = b.completionRate.compareTo(a.completionRate);
        if (rateCmp != 0) return rateCmp;
        return b.playCount.compareTo(a.playCount);
      });
      mostLoyalSong = loyalCandidates.first;
    } else if (topSongsByPlays.isNotEmpty) {
      mostLoyalSong = topSongsByPlays.first;
    }

    final topPlaylists = await _queryTopPlaylists(db, startSec);

    return StatsSummary(
      period: period,
      totalDurationMs: totalDurationMs,
      todayDurationMs: todayDurationMs,
      totalPlayCount: rawLogs.length,
      totalCompletedCount: totalCompletedCount,
      uniqueSongsCount: uniqueSongIds.length,
      uniqueArtistsCount: uniqueArtists.length,
      activeDaysCount: activeDayKeys.length,
      hourlyDurationMs: hourlyDurationMs,
      hourlyTopSongs: hourlyTopSongs,
      peakHour: peakHour,
      firstSong: firstSong,
      firstSongPlayedAt: firstSongPlayedAt,
      mostLoyalSong: mostLoyalSong,
      mostReplayedTrack:
          topSongsByPlays.isNotEmpty ? topSongsByPlays.first : null,
      mostTimeSpentTrack:
          topSongsByDuration.isNotEmpty ? topSongsByDuration.first : null,
      topSongs: topSongs,
      topSongsByPlays: topSongsByPlays,
      topArtists: topArtists,
      topAlbums: topAlbums,
      topPlaylists: topPlaylists,
      topGenres: topGenres,
      averageReleaseYear: averageReleaseYear,
      validYearSongsCount: validYearSongsCount,
      recentLogs: recentLogs,
    );
  }

  Future<List<PlaylistStatItem>> _queryTopPlaylists(
    Database db,
    int? startSec,
  ) async {
    try {
      final whereClause = startSec != null ? 'WHERE l.started_at >= ?' : '';
      final whereArgs = startSec != null ? <Object>[startSec] : <Object>[];

      final rows = await db.rawQuery('''
        SELECT
          p.id AS playlist_id,
          p.name AS playlist_name,
          COUNT(l.id) AS play_count,
          COALESCE(SUM(l.duration_played_ms), 0) AS total_duration_ms
        FROM playlists p
        INNER JOIN playlist_songs ps ON ps.playlist_id = p.id
        INNER JOIN listening_logs l ON l.song_id = ps.song_id
        $whereClause
        GROUP BY p.id, p.name
        ORDER BY total_duration_ms DESC, play_count DESC
        LIMIT 5
      ''', whereArgs);

      final results = <PlaylistStatItem>[];
      for (final row in rows) {
        final pid = row['playlist_id'] as int;
        final previewRows = await db.rawQuery('''
          SELECT s.id, s.media_store_id, s.file_path
          FROM playlist_songs ps
          INNER JOIN songs s ON s.id = ps.song_id
          WHERE ps.playlist_id = ?
          ORDER BY ps.sort_order ASC
          LIMIT 4
        ''', [pid]);

        final countRows = await db.rawQuery(
          'SELECT COUNT(*) AS cnt FROM playlist_songs WHERE playlist_id = ?',
          [pid],
        );
        final songCount = (countRows.first['cnt'] as int?) ?? 0;

        results.add(
          PlaylistStatItem(
            playlistId: pid,
            name: (row['playlist_name'] as String?) ?? 'Playlist',
            playCount: (row['play_count'] as int?) ?? 0,
            totalDurationMs: (row['total_duration_ms'] as int?) ?? 0,
            songCount: songCount,
            previewArtworks: previewRows
                .map(
                  (r) => SongArtworkRef(
                    songId: (r['id'] as int?) ?? 0,
                    mediaStoreId: (r['media_store_id'] as int?) ?? 0,
                    filePath: (r['file_path'] as String?) ?? '',
                  ),
                )
                .toList(),
          ),
        );
      }
      return results;
    } catch (_) {
      return const [];
    }
  }

  void _sortSongs(List<SongStatItem> songs, StatsSortOption option) {
    songs.sort((a, b) {
      switch (option) {
        case StatsSortOption.mostMinutes:
          final cmp = b.totalDurationMs.compareTo(a.totalDurationMs);
          return cmp != 0 ? cmp : b.playCount.compareTo(a.playCount);
        case StatsSortOption.mostPlays:
          final cmp = b.playCount.compareTo(a.playCount);
          return cmp != 0 ? cmp : b.totalDurationMs.compareTo(a.totalDurationMs);
        case StatsSortOption.recent:
          return b.lastPlayedAt.compareTo(a.lastPlayedAt);
      }
    });
  }

  static String _normalizeLabel(String? raw, String fallback) {
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty ||
        trimmed == '<unknown>' ||
        trimmed.toLowerCase() == 'unknown artist' ||
        trimmed.toLowerCase() == 'unknown') {
      return fallback;
    }
    return trimmed;
  }
}

class _MutableSongAgg {
  final int songId;
  final String title;
  final String artist;
  final String album;
  final String? genre;
  final int? year;
  final int mediaStoreId;
  final String filePath;
  final int durationMs;
  int playCount = 0;
  int totalDurationMs = 0;
  int completedCount = 0;
  int lastPlayedAt = 0;

  _MutableSongAgg({
    required this.songId,
    required this.title,
    required this.artist,
    required this.album,
    this.genre,
    this.year,
    required this.mediaStoreId,
    required this.filePath,
    required this.durationMs,
  });

  SongStatItem toItem() => SongStatItem(
        songId: songId,
        title: title,
        artist: artist,
        album: album,
        genre: genre,
        year: year,
        mediaStoreId: mediaStoreId,
        filePath: filePath,
        durationMs: durationMs,
        playCount: playCount,
        totalDurationMs: totalDurationMs,
        completedCount: completedCount,
        lastPlayedAt: lastPlayedAt,
      );
}

class _MutableArtistAgg {
  final String artist;
  int playCount = 0;
  int totalDurationMs = 0;
  final Set<int> songIds = {};
  SongArtworkRef? representativeArtwork;

  _MutableArtistAgg({required this.artist});

  ArtistStatItem toItem() => ArtistStatItem(
        artist: artist,
        playCount: playCount,
        totalDurationMs: totalDurationMs,
        uniqueSongCount: songIds.length,
        representativeArtwork: representativeArtwork,
      );
}

class _MutableAlbumAgg {
  final String album;
  final String? albumArtist;
  final Set<String> distinctArtists = {};
  int playCount = 0;
  int totalDurationMs = 0;
  final Set<int> songIds = {};
  SongArtworkRef? representativeArtwork;

  _MutableAlbumAgg({required this.album, this.albumArtist});

  AlbumStatItem toItem() {
    final resolvedArtist = (albumArtist != null && albumArtist!.isNotEmpty)
        ? albumArtist!
        : (distinctArtists.length > 1
            ? 'Beragam artis'
            : (distinctArtists.isNotEmpty
                ? distinctArtists.first
                : 'Artis Tak Dikenal'));

    return AlbumStatItem(
      album: album,
      artist: resolvedArtist,
      playCount: playCount,
      totalDurationMs: totalDurationMs,
      uniqueSongCount: songIds.length,
      representativeArtwork: representativeArtwork,
    );
  }
}

class _MutableGenreAgg {
  final String genre;
  int playCount = 0;
  int totalDurationMs = 0;
  final Set<int> songIds = {};

  _MutableGenreAgg({required this.genre});
}
