import 'dart:typed_data';
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:reumenka/core/theme/app_theme.dart';
import 'package:reumenka/data/models/song_model.dart';
import 'package:reumenka/data/repositories/entity_cover_repository.dart';
import 'package:reumenka/data/repositories/metadata_repository.dart';
import 'package:reumenka/main.dart';
import 'package:reumenka/presentation/widgets/entity_artwork_thumbnail.dart';
import 'package:reumenka/presentation/widgets/entity_cover_picker_sheet.dart';
import 'package:reumenka/presentation/widgets/reumenka_mini_player.dart';
import 'package:reumenka/presentation/widgets/song_options_sheet.dart';
import 'package:reumenka/services/music_scanner_service.dart';

class AlbumDetailScreen extends StatefulWidget {
  final AlbumEntity album;

  const AlbumDetailScreen({super.key, required this.album});

  @override
  State<AlbumDetailScreen> createState() => _AlbumDetailScreenState();
}

class _AlbumDetailScreenState extends State<AlbumDetailScreen> {
  List<SongModel> _songs = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSongs(showLoading: true);
  }

  Future<void> _loadSongs({bool showLoading = false}) async {
    if (showLoading) setState(() => _isLoading = true);
    final songs = await MetadataRepository.instance.getSongsByAlbum(widget.album.name, widget.album.artist);
    MusicScannerService.instance.registerSongPaths(songs);
    if (mounted) {
      setState(() {
        _songs = songs;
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
        title: Text(widget.album.name),
        actions: [
          IconButton(
            tooltip: 'Ubah Sampul Album',
            icon: const Icon(Icons.add_photo_alternate_outlined),
            onPressed: () {
              EntityCoverPickerSheet.show(
                context: context,
                type: EntityCoverType.album,
                entityKey: EntityCoverRepository.albumKey(
                  widget.album.name,
                  widget.album.artist,
                ),
                displayTitle: widget.album.name,
              );
            },
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              children: [
                Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Row(
                        children: [
                          GestureDetector(
                            onTap: () {
                              EntityCoverPickerSheet.show(
                                context: context,
                                type: EntityCoverType.album,
                                entityKey: EntityCoverRepository.albumKey(
                                  widget.album.name,
                                  widget.album.artist,
                                ),
                                displayTitle: widget.album.name,
                              );
                            },
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: Container(
                                width: 88,
                                height: 88,
                                color: AppTheme.surfaceLightDark,
                                child: EntityArtworkThumbnail(
                                  type: EntityCoverType.album,
                                  entityKey: EntityCoverRepository.albumKey(
                                    widget.album.name,
                                    widget.album.artist,
                                  ),
                                  size: 88,
                                  borderRadius: BorderRadius.circular(16),
                                  fallbackBuilder: (_) => FutureBuilder<Uint8List?>(
                                    future: MusicScannerService.instance.getSongArtwork(
                                      widget.album.representativeMediaStoreId,
                                      filePath: _songs.isNotEmpty ? _songs.first.filePath : null,
                                    ),
                                    builder: (context, art) {
                                      if (art.hasData && art.data != null) {
                                        return Image.memory(art.data!, fit: BoxFit.cover, gaplessPlayback: true);
                                      }
                                      return const Icon(Icons.album_rounded, size: 48, color: Colors.white24);
                                    },
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.album.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  widget.album.artist,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 14, color: AppTheme.accentCyan),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${_songs.length} lagu • ${MetadataRepository.formatTotalDuration(_songs.fold<int>(0, (sum, s) => sum + s.durationMs))}',
                                  style: const TextStyle(fontSize: 12, color: Colors.white54),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
                      child: Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: _songs.isEmpty ? null : () => audioHandler.playSongList(_songs, 0),
                              style: FilledButton.styleFrom(
                                backgroundColor: AppTheme.primaryBlue,
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                              icon: const Icon(Icons.play_arrow_rounded, size: 24),
                              label: Text('Putar Album (${_songs.length})', style: const TextStyle(fontWeight: FontWeight.bold)),
                            ),
                          ),
                          const SizedBox(width: 12),
                          FilledButton.tonalIcon(
                            onPressed: _songs.isEmpty ? null : () => audioHandler.shufflePlay(_songs),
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
                    const SizedBox(height: 8),
                    Expanded(
                      child: StreamBuilder<MediaItem?>(
                        stream: audioHandler.mediaItem,
                        builder: (context, mediaSnap) {
                          final currentSongId = mediaSnap.data?.id;

                          return ListView.separated(
                            padding: const EdgeInsets.only(bottom: 100),
                            physics: const BouncingScrollPhysics(),
                            itemCount: _songs.length,
                            separatorBuilder: (context, index) => const Divider(
                              height: 1,
                              thickness: 0.5,
                              indent: 48,
                              color: Colors.white10,
                            ),
                            itemBuilder: (context, index) {
                              final song = _songs[index];
                              final isPlaying = currentSongId == song.id.toString();

                              return ListTile(
                                contentPadding: const EdgeInsets.only(left: 20, right: 8, top: 2, bottom: 2),
                                leading: SizedBox(
                                  width: 24,
                                  child: Center(
                                    child: Text(
                                      song.trackNumber != null && song.trackNumber! > 0
                                          ? '${song.trackNumber}'
                                          : '${index + 1}',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: isPlaying ? AppTheme.accentCyan : Colors.white38,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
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
                                  _formatDuration(song.durationMs),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: isPlaying ? Colors.white70 : Colors.white54,
                                  ),
                                ),
                                trailing: IconButton(
                                  icon: const Icon(Icons.more_vert_rounded, color: Colors.white38, size: 20),
                                  onPressed: () => SongOptionsSheet.show(
                                    context: context,
                                    song: song,
                                    onRefresh: _loadSongs,
                                  ),
                                ),
                                onTap: () => audioHandler.playSongList(_songs, index),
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
}
