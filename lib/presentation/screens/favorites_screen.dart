import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:reumenka/core/theme/app_theme.dart';
import 'package:reumenka/data/models/song_model.dart';
import 'package:reumenka/data/repositories/favorite_repository.dart';
import 'package:reumenka/main.dart';
import 'package:reumenka/presentation/widgets/h2h_heart_button.dart';
import 'package:reumenka/presentation/widgets/reumenka_mini_player.dart';
import 'package:reumenka/presentation/widgets/song_artwork_thumbnail.dart';
import 'package:reumenka/presentation/widgets/song_options_sheet.dart';
import 'package:reumenka/services/music_scanner_service.dart';

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  List<SongModel> _favoriteSongs = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadFavorites(showLoading: true);
  }

  Future<void> _loadFavorites({bool showLoading = false}) async {
    if (showLoading) setState(() => _isLoading = true);
    final songs = await FavoriteRepository.instance.getAllFavoriteSongs();
    MusicScannerService.instance.registerSongPaths(songs);
    if (mounted) {
      setState(() {
        _favoriteSongs = songs;
        _isLoading = false;
      });
    }
  }

  String _formatDuration(int ms) {
    final d = Duration(milliseconds: ms);
    return '${d.inMinutes.remainder(60).toString().padLeft(2, '0')}:${d.inSeconds.remainder(60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bgDark,
      appBar: AppBar(
        title: const Text('Favorit'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              children: [
                _favoriteSongs.isEmpty
                    ? _buildEmptyState()
                    : Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
                            child: Row(
                              children: [
                                Expanded(
                                  child: FilledButton.icon(
                                    onPressed: () => audioHandler.playSongList(_favoriteSongs, 0),
                                    style: FilledButton.styleFrom(
                                      backgroundColor: AppTheme.primaryBlue,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(vertical: 12),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                    ),
                                    icon: const Icon(Icons.play_arrow_rounded, size: 24),
                                    label: Text(
                                      'Putar Semua (${_favoriteSongs.length})',
                                      style: const TextStyle(fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                FilledButton.tonalIcon(
                                  onPressed: () => audioHandler.shufflePlay(_favoriteSongs),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppTheme.surfaceLightDark,
                                    foregroundColor: AppTheme.accentCyan,
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                  ),
                                  icon: const Icon(Icons.shuffle_rounded),
                                  label: const Text('Acak'),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: StreamBuilder<MediaItem?>(
                              stream: audioHandler.mediaItem,
                              builder: (context, mediaSnap) {
                                final currentSongId = mediaSnap.data?.id;

                                return ListView.separated(
                                  padding: const EdgeInsets.only(bottom: 100),
                                  physics: const BouncingScrollPhysics(),
                                  itemCount: _favoriteSongs.length,
                                  separatorBuilder: (context, index) => const Divider(
                                    height: 1,
                                    thickness: 0.5,
                                    indent: 76,
                                    color: Colors.white10,
                                  ),
                                  itemBuilder: (context, index) {
                                    final song = _favoriteSongs[index];
                                    final isPlaying = currentSongId == song.id.toString();

                                    return ListTile(
                                      contentPadding: const EdgeInsets.only(left: 20, right: 8, top: 4, bottom: 4),
                                      leading: SongArtworkThumbnail(
                                        mediaStoreId: song.mediaStoreId,
                                        filePath: song.filePath,
                                        dateModified: song.dateModified,
                                        size: 48,
                                        borderRadius: 10,
                                        fallbackColor: isPlaying ? AppTheme.accentCyan : Colors.white38,
                                      ),
                                      title: Text(
                                        song.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                          color: isPlaying ? AppTheme.accentCyan : Colors.white,
                                        ),
                                      ),
                                      subtitle: Text(
                                        '${song.artist} • ${_formatDuration(song.durationMs)}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: isPlaying ? Colors.white70 : Colors.white54,
                                        ),
                                      ),
                                      trailing: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Hearts2HeartsButton(
                                            isFavorite: true,
                                            onTap: () async {
                                              if (song.id != null) {
                                                final newFav = await FavoriteRepository.instance.toggleFavorite(song.id!);
                                                audioHandler.syncFavoriteStatus(song.id!, newFav);
                                                _loadFavorites();
                                              }
                                            },
                                          ),
                                          IconButton(
                                            icon: const Icon(Icons.more_vert_rounded, color: Colors.white38, size: 20),
                                            onPressed: () => SongOptionsSheet.show(
                                              context: context,
                                              song: song,
                                              onRefresh: _loadFavorites,
                                            ),
                                          ),
                                        ],
                                      ),
                                      onTap: () => audioHandler.playSongList(_favoriteSongs, index),
                                    );
                                  },
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                const Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: ReumenkaMiniPlayer(),
                ),
              ],
            ),
    );
  }

  Widget _buildEmptyState() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.favorite_border_rounded, size: 64, color: Colors.white24),
          SizedBox(height: 16),
          Text('Belum Ada Lagu Favorit', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          SizedBox(height: 8),
          Text(
            'Ketuk ikon hati Hearts2Hearts di layar Now Playing\nuntuk memasukkan lagu ke sini.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: Colors.white54),
          ),
        ],
      ),
    );
  }
}
