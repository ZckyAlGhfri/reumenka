import 'dart:typed_data';
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:reumenka/core/theme/app_theme.dart';
import 'package:reumenka/core/utils/h2h_identity_helper.dart';
import 'package:reumenka/data/models/song_model.dart';
import 'package:reumenka/data/repositories/entity_cover_repository.dart';
import 'package:reumenka/data/repositories/metadata_repository.dart';
import 'package:reumenka/main.dart';
import 'package:reumenka/presentation/screens/album_detail_screen.dart';
import 'package:reumenka/presentation/widgets/entity_artwork_thumbnail.dart';
import 'package:reumenka/presentation/widgets/entity_cover_picker_sheet.dart';
import 'package:reumenka/presentation/widgets/h2h_emblem.dart';
import 'package:reumenka/presentation/widgets/reumenka_mini_player.dart';
import 'package:reumenka/presentation/widgets/song_artwork_thumbnail.dart';
import 'package:reumenka/presentation/widgets/song_options_sheet.dart';
import 'package:reumenka/services/music_scanner_service.dart';

class ArtistDetailScreen extends StatefulWidget {
  final ArtistEntity artist;

  const ArtistDetailScreen({super.key, required this.artist});

  @override
  State<ArtistDetailScreen> createState() => _ArtistDetailScreenState();
}

class _ArtistDetailScreenState extends State<ArtistDetailScreen> {
  List<SongModel> _songs = [];
  List<AlbumEntity> _albums = [];
  bool _isLoading = true;

  bool get _isH2HArtist => H2HIdentityHelper.matchesText(widget.artist.name);

  @override
  void initState() {
    super.initState();
    _loadData(showLoading: true);
  }

  Future<void> _loadData({bool showLoading = false}) async {
    if (showLoading) setState(() => _isLoading = true);
    final songs = await MetadataRepository.instance.getSongsByArtist(widget.artist.name);
    final albums = await MetadataRepository.instance.getAlbumsByArtist(widget.artist.name);
    MusicScannerService.instance.registerSongPaths(songs);
    if (mounted) {
      setState(() {
        _songs = songs;
        _albums = albums;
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
    final isSpecial = _isH2HArtist;
    final totalDurationMs = _songs.fold<int>(0, (sum, s) => sum + s.durationMs);
    final totalDurationLabel = MetadataRepository.formatTotalDuration(totalDurationMs);

    return Scaffold(
      backgroundColor: AppTheme.bgDark,
      appBar: AppBar(
        title: Text(widget.artist.name),
        actions: [
          IconButton(
            tooltip: 'Ubah Sampul Artis',
            icon: const Icon(Icons.add_photo_alternate_outlined),
            onPressed: () {
              EntityCoverPickerSheet.show(
                context: context,
                type: EntityCoverType.artist,
                entityKey: EntityCoverRepository.artistKey(widget.artist.name),
                displayTitle: widget.artist.name,
              );
            },
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              children: [
                StreamBuilder<MediaItem?>(
                  stream: audioHandler.mediaItem,
                  builder: (context, mediaSnap) {
                    final currentSongId = mediaSnap.data?.id;

                    return CustomScrollView(
                      physics: const BouncingScrollPhysics(),
                      slivers: [
                        // 1. BANNER PROFIL ARTIS
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Container(
                              padding: const EdgeInsets.all(18),
                              decoration: BoxDecoration(
                                gradient: isSpecial
                                    ? const LinearGradient(
                                        colors: [Color(0xFF14244A), Color(0xFF0F1728)],
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      )
                                    : null,
                                color: isSpecial ? null : AppTheme.surfaceLightDark,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: isSpecial ? AppTheme.accentCyan.withAlpha(140) : Colors.white12,
                                  width: isSpecial ? 1.5 : 1.0,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Stack(
                                    alignment: Alignment.bottomRight,
                                    children: [
                                      Container(
                                        width: 60,
                                        height: 60,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: isSpecial ? AppTheme.accentCyan : Colors.white24,
                                            width: isSpecial ? 1.6 : 1.0,
                                          ),
                                        ),
                                        child: GestureDetector(
                                          onTap: () {
                                            EntityCoverPickerSheet.show(
                                              context: context,
                                              type: EntityCoverType.artist,
                                              entityKey: EntityCoverRepository.artistKey(widget.artist.name),
                                              displayTitle: widget.artist.name,
                                            );
                                          },
                                          child: ClipOval(
                                            child: EntityArtworkThumbnail(
                                              type: EntityCoverType.artist,
                                              entityKey: EntityCoverRepository.artistKey(widget.artist.name),
                                              size: 60,
                                              borderRadius: BorderRadius.circular(30),
                                              fallbackBuilder: (_) => SongArtworkThumbnail(
                                                mediaStoreId: widget.artist.representativeMediaStoreId,
                                                filePath: _songs.isNotEmpty
                                                    ? _songs.first.filePath
                                                    : widget.artist.representativeFilePath,
                                                size: 60,
                                                borderRadius: 30,
                                                fallbackIcon: Icons.person_rounded,
                                                fallbackColor: isSpecial ? AppTheme.accentCyan : Colors.white54,
                                                fallbackIconSize: 32,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      if (isSpecial)
                                        Container(
                                          padding: const EdgeInsets.all(3),
                                          decoration: const BoxDecoration(
                                            color: AppTheme.surfaceDark,
                                            shape: BoxShape.circle,
                                          ),
                                          child: CustomPaint(
                                            size: const Size(16, 16),
                                            painter: H2HEmblemPainter(
                                              strokeColor: AppTheme.accentCyan,
                                              strokeWidth: 1.5,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Flexible(
                                              child: Text(
                                                widget.artist.name,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 18,
                                                  fontWeight: FontWeight.bold,
                                                  color: isSpecial ? AppTheme.accentCyan : Colors.white,
                                                ),
                                              ),
                                            ),
                                            if (isSpecial) ...[
                                              const SizedBox(width: 6),
                                              const Icon(Icons.verified_rounded, size: 16, color: AppTheme.accentCyan),
                                            ],
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${_songs.length} lagu • ${_albums.length} album • $totalDurationLabel',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 12, color: Colors.white54),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),

                        // 2. TOMBOL PUTAR & ACAK
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 2.0),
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
                                    label: Text('Putar Semua (${_songs.length})', style: const TextStyle(fontWeight: FontWeight.bold)),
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
                        ),

                        // 3. DAFTAR ALBUM MILIK ARTIS (HORIZONTAL CAROUSEL)
                        if (_albums.isNotEmpty)
                          SliverToBoxAdapter(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Padding(
                                  padding: EdgeInsets.fromLTRB(20, 18, 20, 10),
                                  child: Text(
                                    'ALBUM',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 1.2,
                                      color: AppTheme.accentCyan,
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  height: 158,
                                  child: ListView.separated(
                                    scrollDirection: Axis.horizontal,
                                    physics: const BouncingScrollPhysics(),
                                    padding: const EdgeInsets.symmetric(horizontal: 16),
                                    itemCount: _albums.length,
                                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                                    itemBuilder: (context, idx) {
                                      final album = _albums[idx];
                                      return InkWell(
                                        borderRadius: BorderRadius.circular(14),
                                        onTap: () async {
                                          await Navigator.push(
                                            context,
                                            MaterialPageRoute(builder: (ctx) => AlbumDetailScreen(album: album)),
                                          );
                                          _loadData();
                                        },
                                        child: Container(
                                          width: 118,
                                          padding: const EdgeInsets.all(8),
                                          decoration: BoxDecoration(
                                            color: AppTheme.surfaceLightDark,
                                            borderRadius: BorderRadius.circular(14),
                                            border: Border.all(color: Colors.white12),
                                          ),
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              ClipRRect(
                                                borderRadius: BorderRadius.circular(10),
                                                child: Container(
                                                  width: 100,
                                                  height: 92,
                                                  color: AppTheme.surfaceDark,
                                                  child: EntityArtworkThumbnail(
                                                    type: EntityCoverType.album,
                                                    entityKey: EntityCoverRepository.albumKey(album.name, album.artist),
                                                    size: 100,
                                                    borderRadius: BorderRadius.circular(10),
                                                    fallbackBuilder: (_) => FutureBuilder<Uint8List?>(
                                                      future: MusicScannerService.instance.getSongThumbnail(
                                                        album.representativeMediaStoreId,
                                                        filePath: album.representativeFilePath,
                                                      ),
                                                      builder: (context, art) {
                                                        if (art.hasData && art.data != null) {
                                                          return Image.memory(
                                                            art.data!,
                                                            fit: BoxFit.cover,
                                                            cacheWidth: 240,
                                                            cacheHeight: 240,
                                                            gaplessPlayback: true,
                                                          );
                                                        }
                                                        return const Icon(Icons.album_rounded, size: 36, color: Colors.white24);
                                                      },
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(height: 6),
                                              Text(
                                                album.name,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.white,
                                                ),
                                              ),
                                              Text(
                                                '${album.songCount} lagu',
                                                style: const TextStyle(fontSize: 10.5, color: Colors.white54),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ),

                        // 4. HEADER DAFTAR LAGU
                        const SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(20, 18, 20, 6),
                            child: Text(
                              'SEMUA LAGU',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1.2,
                                color: AppTheme.accentCyan,
                              ),
                            ),
                          ),
                        ),

                        // 5. DAFTAR LAGU ARTIS
                        SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) {
                              final song = _songs[index];
                              final isPlaying = currentSongId == song.id.toString();

                              return Column(
                                children: [
                                  ListTile(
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
                                      '${song.album} • ${_formatDuration(song.durationMs)}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: isPlaying ? Colors.white70 : Colors.white54,
                                      ),
                                    ),
                                    trailing: IconButton(
                                      icon: const Icon(Icons.more_vert_rounded, color: Colors.white38, size: 20),
                                      onPressed: () => SongOptionsSheet.show(
                                        context: context,
                                        song: song,
                                        onRefresh: _loadData,
                                      ),
                                    ),
                                    onTap: () => audioHandler.playSongList(_songs, index),
                                  ),
                                  if (index < _songs.length - 1)
                                    const Divider(height: 1, thickness: 0.5, indent: 76, color: Colors.white10),
                                ],
                              );
                            },
                            childCount: _songs.length,
                          ),
                        ),

                        const SliverPadding(padding: EdgeInsets.only(bottom: 100)),
                      ],
                    );
                  },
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
