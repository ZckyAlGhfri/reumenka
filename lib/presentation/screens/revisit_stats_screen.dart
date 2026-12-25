import 'package:flutter/material.dart';
import 'package:reumenka/core/utils/reumenka_stats_engine.dart';
import 'package:reumenka/data/repositories/entity_cover_repository.dart';
import 'package:reumenka/data/repositories/stats_repository.dart';
import 'package:reumenka/presentation/widgets/reumenka_stats_cover.dart';

class RevisitStatsScreen extends StatelessWidget {
  final StatsSummary summary;
  final String userName;
  final StatsLanguage language;
  final VoidCallback onReplayStory;
  final ValueChanged<int>? onJumpToSlide;

  const RevisitStatsScreen({
    super.key,
    required this.summary,
    required this.userName,
    this.language = StatsLanguage.id,
    required this.onReplayStory,
    this.onJumpToSlide,
  });

  @override
  Widget build(BuildContext context) {
    final isEn = language == StatsLanguage.en;
    final persona = ReumenkaStatsEngine.resolvePersona(summary, language: language);
    final timeWindow = ReumenkaStatsEngine.describePeakHour(
      summary.peakHour,
      language: language,
    );
    final rankedSongs = summary.topSongsRanked;
    final topSong = rankedSongs.isNotEmpty ? rankedSongs.first : null;
    final topArtist =
        summary.topArtists.isNotEmpty ? summary.topArtists.first : null;
    final topAlbum =
        summary.topAlbums.isNotEmpty ? summary.topAlbums.first : null;
    final topPlaylist =
        summary.topPlaylists.isNotEmpty ? summary.topPlaylists.first : null;

    final cards = <_RevisitCardData>[
      _RevisitCardData(
        eyebrow: isEn ? 'TIME LISTENED' : 'TOTAL DENGAR',
        title: isEn
            ? '${summary.totalMinutes} Minutes'
            : '${summary.totalMinutes} Menit',
        subtitle: isEn
            ? '${summary.uniqueSongsCount} tracks • ${summary.activeDaysCount} active days'
            : '${summary.uniqueSongsCount} lagu • ${summary.activeDaysCount} hari aktif',
        gradient: const [Color(0xFF0F172A), Color(0xFF1D4ED8)],
        icon: Icons.headphones_rounded,
        slideIndex: 2,
      ),
      if (topSong != null)
        _RevisitCardData(
          eyebrow: isEn ? 'TOP SONG' : 'LAGU #1',
          title: topSong.title,
          subtitle: isEn
              ? '${topSong.artist} • ${topSong.playCount} plays'
              : '${topSong.artist} • ${topSong.playCount}x diputar',
          gradient: const [Color(0xFF1E1B4B), Color(0xFF0EA5E9)],
          coverKind: StatsCoverKind.song,
          artworkRef: topSong.artworkRef,
          slideIndex: 4,
        ),
      if (topArtist != null)
        _RevisitCardData(
          eyebrow: isEn ? 'TOP ARTIST' : 'ARTIS #1',
          title: topArtist.artist,
          subtitle: isEn
              ? '${ReumenkaStatsEngine.formatDurationCompact(topArtist.totalDurationMs, language: language)} • ${topArtist.uniqueSongCount} tracks'
              : '${ReumenkaStatsEngine.formatDurationCompact(topArtist.totalDurationMs, language: language)} • ${topArtist.uniqueSongCount} lagu',
          gradient: const [Color(0xFF581C87), Color(0xFFEC4899)],
          coverKind: StatsCoverKind.artist,
          entityKey: EntityCoverRepository.artistKey(topArtist.artist),
          artworkRef: topArtist.representativeArtwork,
          slideIndex: 6,
        ),
      _RevisitCardData(
        eyebrow: isEn ? 'LISTENER PERSONA' : 'PERSONA KAMU',
        title: persona.title,
        subtitle: persona.subtitle,
        gradient: [persona.gradientColors.first, persona.gradientColors.last],
        icon: persona.icon,
        slideIndex: 7,
      ),
      _RevisitCardData(
        eyebrow: isEn ? 'PEAK HOUR' : 'JAM FAVORIT',
        title: timeWindow.shortTag,
        subtitle: timeWindow.label,
        gradient: const [Color(0xFF0F766E), Color(0xFF0284C7)],
        icon: timeWindow.icon,
        slideIndex: 2,
      ),
      if (topAlbum != null)
        _RevisitCardData(
          eyebrow: isEn ? 'TOP ALBUM' : 'ALBUM TERATAS',
          title: topAlbum.album,
          subtitle: topAlbum.artist,
          gradient: const [Color(0xFF831843), Color(0xFFF59E0B)],
          coverKind: StatsCoverKind.album,
          entityKey: EntityCoverRepository.albumKey(topAlbum.album, topAlbum.artist),
          artworkRef: topAlbum.representativeArtwork,
          slideIndex: 5,
        )
      else if (topPlaylist != null)
        _RevisitCardData(
          eyebrow: isEn ? 'TOP PLAYLIST' : 'PLAYLIST TERATAS',
          title: topPlaylist.name,
          subtitle: isEn
              ? '${topPlaylist.playCount} plays'
              : '${topPlaylist.playCount}x diputar',
          gradient: const [Color(0xFF1E3A8A), Color(0xFF06B6D4)],
          coverKind: StatsCoverKind.playlist,
          entityKey: EntityCoverRepository.playlistKey(topPlaylist.playlistId),
          playlistArtworks: topPlaylist.previewArtworks,
          slideIndex: 5,
        ),
    ];

    return Scaffold(
      backgroundColor: const Color(0xFF060913),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          isEn ? 'Revisit Reumenka Stats' : 'Lihat Lagi Reumenka Stats',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0F2942), Color(0xFF1E3A8A)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: const Color(0xFF38BDF8).withValues(alpha: 0.25),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        summary.period.fullLabelFor(language).toUpperCase(),
                        style: const TextStyle(
                          color: Color(0xFF38BDF8),
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        userName.trim().isEmpty
                            ? (isEn ? 'Your Sound Recap' : 'Kilas Balik Musikmu')
                            : (isEn
                                ? "${userName.trim()}'s Recap"
                                : 'Kilas Balik ${userName.trim()}'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        summary.period.dateRangeTextFor(language),
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.7),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: onReplayStory,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF38BDF8),
                    foregroundColor: const Color(0xFF04101F),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                  ),
                  icon: const Icon(Icons.replay_rounded, size: 18),
                  label: Text(
                    isEn ? 'Replay' : 'Putar Ulang',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: cards.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 0.84,
            ),
            itemBuilder: (context, index) {
              final card = cards[index];
              return InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: onJumpToSlide == null
                    ? null
                    : () {
                        Navigator.of(context).pop();
                        onJumpToSlide!(card.slideIndex);
                      },
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: card.gradient,
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.14),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        card.eyebrow,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.78),
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.1,
                        ),
                      ),
                      const Spacer(),
                      if (card.coverKind != null)
                        Center(
                          child: ReumenkaStatsCover(
                            kind: card.coverKind!,
                            label: card.title,
                            entityKey: card.entityKey,
                            artwork: card.artworkRef,
                            playlistArtworks: card.playlistArtworks,
                            size: 74,
                          ),
                        )
                      else if (card.icon != null)
                        Center(
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withValues(alpha: 0.15),
                            ),
                            child: Icon(
                              card.icon,
                              color: Colors.white,
                              size: 32,
                            ),
                          ),
                        ),
                      const Spacer(),
                      Text(
                        card.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        card.subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.78),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _RevisitCardData {
  final String eyebrow;
  final String title;
  final String subtitle;
  final List<Color> gradient;
  final IconData? icon;
  final StatsCoverKind? coverKind;
  final String? entityKey;
  final SongArtworkRef? artworkRef;
  final List<SongArtworkRef>? playlistArtworks;
  final int slideIndex;

  const _RevisitCardData({
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    required this.gradient,
    this.icon,
    this.coverKind,
    this.entityKey,
    this.artworkRef,
    this.playlistArtworks,
    required this.slideIndex,
  });
}
