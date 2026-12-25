import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:reumenka/core/theme/app_theme.dart';
import 'package:reumenka/main.dart';
import 'package:reumenka/presentation/screens/now_playing_screen.dart';
import 'package:reumenka/presentation/widgets/song_artwork_thumbnail.dart';

class ReumenkaMiniPlayer extends StatelessWidget {
  final EdgeInsetsGeometry margin;

  const ReumenkaMiniPlayer({
    super.key,
    this.margin = const EdgeInsets.fromLTRB(12, 4, 12, 12),
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<MediaItem?>(
      stream: audioHandler.mediaItem,
      builder: (context, mediaSnapshot) {
        final currentItem = mediaSnapshot.data;
        if (currentItem == null) return const SizedBox.shrink();

        final activeSong = audioHandler.currentSong;
        final mediaStoreId = activeSong?.mediaStoreId ?? (currentItem.extras?['mediaStoreId'] as int?);
        final filePath = activeSong?.filePath ?? (currentItem.extras?['filePath'] as String?);
        final dateModified = activeSong?.dateModified ?? 0;

        return StreamBuilder<PlaybackState>(
          stream: audioHandler.playbackState,
          builder: (context, playStateSnapshot) {
            final isPlaying = playStateSnapshot.data?.playing ?? false;

            return GestureDetector(
              onTap: () {
                Navigator.of(context).push(
                  PageRouteBuilder(
                    pageBuilder: (context, anim, secAnim) => const NowPlayingScreen(),
                    transitionsBuilder: (context, anim, secAnim, child) {
                      const begin = Offset(0.0, 1.0);
                      const end = Offset.zero;
                      const curve = Curves.easeOutCubic;
                      final tween = Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
                      return SlideTransition(position: anim.drive(tween), child: child);
                    },
                  ),
                );
              },
              child: Container(
                margin: margin,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  // Latar solid agar teks daftar di belakang tidak tembus/bocor
                  color: AppTheme.surfaceDark,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFF28324A), width: 1.1),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.65),
                      blurRadius: 16,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    if (mediaStoreId != null)
                      SongArtworkThumbnail(
                        mediaStoreId: mediaStoreId,
                        filePath: filePath,
                        dateModified: dateModified,
                        size: 42,
                        borderRadius: 12,
                        fallbackColor: AppTheme.accentCyan,
                      )
                    else
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: AppTheme.surfaceLightDark,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.music_note_rounded, color: AppTheme.accentCyan),
                      ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            currentItem.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            currentItem.artist ?? 'Unknown Artist',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12, color: Colors.white60),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.skip_previous_rounded, color: Colors.white, size: 26),
                      onPressed: () => audioHandler.skipToPrevious(),
                    ),
                    IconButton(
                      icon: Icon(
                        isPlaying ? Icons.pause_circle_filled_rounded : Icons.play_circle_filled_rounded,
                        color: AppTheme.primaryBlue,
                        size: 38,
                      ),
                      onPressed: () {
                        if (isPlaying) {
                          audioHandler.pause();
                        } else {
                          audioHandler.play();
                        }
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.skip_next_rounded, color: Colors.white, size: 26),
                      onPressed: () => audioHandler.skipToNext(),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
