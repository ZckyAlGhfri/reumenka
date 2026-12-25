import 'package:flutter/material.dart';
import 'package:reumenka/core/theme/app_theme.dart';
import 'package:reumenka/data/models/song_model.dart';
import 'package:reumenka/data/repositories/entity_cover_repository.dart';
import 'package:reumenka/data/repositories/playlist_repository.dart';
import 'package:reumenka/main.dart';
import 'package:reumenka/presentation/widgets/entity_cover_picker_sheet.dart';
import 'package:reumenka/presentation/widgets/reumenka_mini_player.dart';
import 'package:reumenka/presentation/widgets/song_artwork_thumbnail.dart';
import 'package:reumenka/presentation/widgets/song_options_sheet.dart';
import 'package:reumenka/presentation/widgets/song_picker_modal.dart';
import 'package:reumenka/services/music_scanner_service.dart';

class PlaylistDetailScreen extends StatefulWidget {
  final PlaylistEntity playlist;

  const PlaylistDetailScreen({super.key, required this.playlist});

  @override
  State<PlaylistDetailScreen> createState() => _PlaylistDetailScreenState();
}

class _PlaylistDetailScreenState extends State<PlaylistDetailScreen> {
  List<SongModel> _songs = [];
  bool _isLoading = true;
  late String _playlistName;

  @override
  void initState() {
    super.initState();
    _playlistName = widget.playlist.name;
    _loadPlaylistSongs(showLoading: true);
  }

  Future<void> _loadPlaylistSongs({bool showLoading = false}) async {
    if (showLoading) setState(() => _isLoading = true);
    final songs = await PlaylistRepository.instance.getSongsInPlaylist(widget.playlist.id);
    MusicScannerService.instance.registerSongPaths(songs);
    if (mounted) {
      setState(() {
        _songs = songs;
        _isLoading = false;
      });
    }
  }

  Future<void> _handleReorder(int oldIndex, int newIndex) async {
    final originalNewIndex = newIndex;
    setState(() {
      if (oldIndex < newIndex) {
        newIndex -= 1;
      }
      final item = _songs.removeAt(oldIndex);
      _songs.insert(newIndex, item);
    });

    await PlaylistRepository.instance.reorderSongs(
      widget.playlist.id,
      oldIndex,
      originalNewIndex,
    );
  }

  Future<void> _removeSong(SongModel song) async {
    if (song.id == null) return;
    await PlaylistRepository.instance.removeSongFromPlaylist(widget.playlist.id, song.id!);
    _loadPlaylistSongs();
  }

  void _shufflePlay() {
    if (_songs.isEmpty) return;
    // Otomatis aktifkan Shuffle Mode dan putar lagu acak seketika!
    audioHandler.shufflePlay(_songs);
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
        title: Text(_playlistName),
        actions: [
          IconButton(
            tooltip: 'Ubah Sampul Playlist',
            icon: const Icon(Icons.add_photo_alternate_outlined, size: 21, color: Colors.white70),
            onPressed: () {
              EntityCoverPickerSheet.show(
                context: context,
                type: EntityCoverType.playlist,
                entityKey: EntityCoverRepository.playlistKey(widget.playlist.id),
                displayTitle: _playlistName,
              );
            },
          ),
          IconButton(
            tooltip: 'Ganti Nama Playlist',
            icon: const Icon(Icons.edit_rounded, size: 21, color: Colors.white70),
            onPressed: () async {
              final renamed = await SongOptionsSheet.showRenamePlaylistDialog(
                context: context,
                playlist: PlaylistEntity(
                  id: widget.playlist.id,
                  name: _playlistName,
                  description: widget.playlist.description,
                  songCount: _songs.length,
                  createdAt: widget.playlist.createdAt,
                  updatedAt: widget.playlist.updatedAt,
                ),
              );
              if (renamed != null && mounted) {
                setState(() => _playlistName = renamed);
              }
            },
          ),
          IconButton(
            tooltip: 'Tambah Lagu ke Playlist',
            icon: const Icon(Icons.add_circle_outline_rounded, color: AppTheme.accentCyan),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (ctx) => SongPickerModal(
                    playlistId: widget.playlist.id,
                    playlistName: _playlistName,
                    onSongsAdded: _loadPlaylistSongs,
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              children: [
                _songs.isEmpty
                    ? _buildEmptyState()
                    : Column(
                        children: [
                          // Tombol Aksi: Putar Semua & Acak Playlist Sejati
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
                            child: Row(
                              children: [
                                Expanded(
                                  child: FilledButton.icon(
                                    onPressed: () => audioHandler.playSongList(_songs, 0),
                                    style: FilledButton.styleFrom(
                                      backgroundColor: AppTheme.primaryBlue,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(vertical: 12),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                    ),
                                    icon: const Icon(Icons.play_arrow_rounded, size: 24),
                                    label: Text('Putar Semua (${_songs.length})', style: const TextStyle(fontWeight: FontWeight.bold)),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                FilledButton.tonalIcon(
                                  onPressed: _shufflePlay,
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

                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 20.0, vertical: 4.0),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'Tahan ikon garis di kanan untuk mengatur urutan permanen',
                                style: TextStyle(fontSize: 11, color: Colors.white38),
                              ),
                            ),
                          ),

                          Expanded(
                            child: ReorderableListView.builder(
                              physics: const BouncingScrollPhysics(),
                              padding: const EdgeInsets.only(bottom: 100),
                              itemCount: _songs.length,
                              onReorder: _handleReorder,
                              itemBuilder: (context, index) {
                                final song = _songs[index];

                                return ListTile(
                                  key: ValueKey(song.id ?? index),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
                                  leading: SongArtworkThumbnail(
                                    mediaStoreId: song.mediaStoreId,
                                    filePath: song.filePath,
                                    dateModified: song.dateModified,
                                    size: 44,
                                    borderRadius: 8,
                                    fallbackIconSize: 22,
                                  ),
                                  title: Text(
                                    song.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.white),
                                  ),
                                  subtitle: Text(
                                    '${song.artist} • ${_formatDuration(song.durationMs)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 12, color: Colors.white54),
                                  ),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        icon: const Icon(Icons.remove_circle_outline_rounded, color: Colors.white30, size: 20),
                                        onPressed: () => _removeSong(song),
                                      ),
                                      ReorderableDragStartListener(
                                        index: index,
                                        child: const Icon(Icons.drag_handle_rounded, color: Colors.white38),
                                      ),
                                    ],
                                  ),
                                  onTap: () => audioHandler.playSongList(_songs, index),
                                );
                              },
                            ),
                          ),
                        ],
                      ),

                // Mini Player Persisten di Layar Detail Playlist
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
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.queue_music_rounded, size: 64, color: Colors.white24),
          const SizedBox(height: 16),
          const Text('Playlist Ini Masih Kosong', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (ctx) => SongPickerModal(
                    playlistId: widget.playlist.id,
                    playlistName: _playlistName,
                    onSongsAdded: _loadPlaylistSongs,
                  ),
                ),
              );
            },
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.primaryBlue,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Pilih Lagu'),
          ),
        ],
      ),
    );
  }
}