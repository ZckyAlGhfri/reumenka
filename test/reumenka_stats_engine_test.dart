import 'package:flutter_test/flutter_test.dart';
import 'package:reumenka/core/utils/audio_hook_resolver.dart';
import 'package:reumenka/core/utils/reumenka_stats_engine.dart';
import 'package:reumenka/data/repositories/entity_cover_repository.dart';
import 'package:reumenka/data/repositories/stats_repository.dart';
import 'package:reumenka/services/lrc_service.dart';

StatsSummary _sampleSummary({
  int totalDurationMs = 24000000,
  int totalPlayCount = 45,
  int peakHour = 23,
  String topArtist = 'Hearts2Hearts',
  int topSongPlays = 14,
  int completedCount = 13,
}) {
  const topSong = SongStatItem(
    songId: 1,
    title: 'The Chase',
    artist: 'Hearts2Hearts',
    album: 'Single Album',
    mediaStoreId: 101,
    filePath: '/storage/emulated/0/Music/The Chase.mp3',
    durationMs: 185000,
    playCount: 14,
    totalDurationMs: 2590000,
    completedCount: 13,
    lastPlayedAt: 1797250000,
  );

  return StatsSummary(
    period: StatsPeriod.month1,
    totalDurationMs: totalDurationMs,
    todayDurationMs: 600000,
    totalPlayCount: totalPlayCount,
    totalCompletedCount: completedCount,
    uniqueSongsCount: 18,
    uniqueArtistsCount: 5,
    activeDaysCount: 9,
    hourlyDurationMs: List<int>.generate(24, (h) => h == peakHour ? 9000000 : 100000),
    peakHour: peakHour,
    firstSong: topSong,
    mostLoyalSong: SongStatItem(
      songId: 1,
      title: 'The Chase',
      artist: topArtist,
      album: 'Single Album',
      mediaStoreId: 101,
      filePath: '/storage/emulated/0/Music/The Chase.mp3',
      durationMs: 185000,
      playCount: topSongPlays,
      totalDurationMs: 2590000,
      completedCount: completedCount,
      lastPlayedAt: 1797250000,
    ),
    topSongs: [topSong],
    topArtists: [
      ArtistStatItem(
        artist: topArtist,
        playCount: totalPlayCount,
        totalDurationMs: totalDurationMs,
        uniqueSongCount: 4,
      ),
    ],
    topAlbums: const [],
    topPlaylists: const [],
    recentLogs: const [],
  );
}

void main() {
  test('Adaptive greeting supports Indonesian and English cleanly', () {
    final summary = _sampleSummary();
    final idGreeting = ReumenkaStatsEngine.buildAdaptiveGreeting(
      userName: 'Zcky',
      summary: summary,
      language: StatsLanguage.id,
      nowOverride: DateTime(2026, 12, 14, 23, 30),
    );
    expect(idGreeting.headline.contains('Zcky'), isTrue);
    expect(idGreeting.subheadline.contains('Hearts2Hearts'), isTrue);

    final enGreeting = ReumenkaStatsEngine.buildAdaptiveGreeting(
      userName: 'Zcky',
      summary: summary,
      language: StatsLanguage.en,
      nowOverride: DateTime(2026, 12, 14, 9, 0),
    );
    expect(enGreeting.headline.contains('Zcky'), isTrue);

    final withoutName = ReumenkaStatsEngine.buildAdaptiveGreeting(
      userName: '',
      summary: summary,
      language: StatsLanguage.en,
      nowOverride: DateTime(2026, 12, 14, 9, 0),
    );
    expect(withoutName.headline.trim().isNotEmpty, isTrue);
    expect(withoutName.headline.contains(','), isFalse);
  });

  test('Persona, listening age & entity cover keys resolve consistently', () {
    final midnight = ReumenkaStatsEngine.resolvePersona(
      _sampleSummary(peakHour: 23),
      language: StatsLanguage.en,
    );
    expect(midnight.title, 'The Midnight Repeater');

    final age = ReumenkaStatsEngine.describeListeningAge(
      2024,
      currentYearOverride: 2026,
      language: StatsLanguage.id,
    );
    expect(age.musicalAge, 20);
    expect(age.averageYear, 2024);

    expect(EntityCoverRepository.artistKey('  Hearts2Hearts  '), 'hearts2hearts');
    expect(EntityCoverRepository.albumKey('FOCUS', 'H2H'), 'focus||h2h');
    expect(EntityCoverRepository.playlistKey(42), 'playlist_42');
  });

  test('AudioHookResolver detects repeated chorus timestamp from LRC lines', () {
    final lines = [
      const LyricLine(timestamp: Duration(seconds: 12), text: 'Verse one opening line'),
      const LyricLine(timestamp: Duration(seconds: 48), text: 'Hold my hand tonight'),
      const LyricLine(timestamp: Duration(seconds: 54), text: 'Shining under city lights'),
      const LyricLine(timestamp: Duration(seconds: 105), text: 'Hold my hand tonight!'),
      const LyricLine(timestamp: Duration(seconds: 112), text: 'Shining under city lights'),
    ];
    final chorus = AudioHookResolver.detectChorusTimestampFromLrc(
      lines,
      durationMs: 180000,
    );
    expect(chorus, const Duration(seconds: 48));
  });

  test('rankTopSongsByPlays ranks by playCount descending, tie-breaking by totalDurationMs', () {
    const a = SongStatItem(
      songId: 1,
      title: 'A',
      artist: 'X',
      album: 'Alb',
      mediaStoreId: 1,
      filePath: '/a.mp3',
      durationMs: 180000,
      playCount: 5,
      totalDurationMs: 500000,
      completedCount: 4,
      lastPlayedAt: 100,
    );
    const b = SongStatItem(
      songId: 2,
      title: 'B',
      artist: 'X',
      album: 'Alb',
      mediaStoreId: 2,
      filePath: '/b.mp3',
      durationMs: 180000,
      playCount: 5,
      totalDurationMs: 900000,
      completedCount: 5,
      lastPlayedAt: 200,
    );
    const c = SongStatItem(
      songId: 3,
      title: 'C',
      artist: 'Y',
      album: 'Alb',
      mediaStoreId: 3,
      filePath: '/c.mp3',
      durationMs: 180000,
      playCount: 7,
      totalDurationMs: 400000,
      completedCount: 3,
      lastPlayedAt: 300,
    );
    final ranked = StatsRepository.rankTopSongsByPlays([a, b, c]);
    expect(ranked.map((e) => e.title).toList(), ['C', 'B', 'A']);
  });
}
