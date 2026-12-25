import 'dart:async';
import 'dart:typed_data';
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:reumenka/core/theme/app_theme.dart';
import 'package:reumenka/main.dart';
import 'package:reumenka/presentation/widgets/h2h_heart_button.dart';
import 'package:reumenka/presentation/widgets/synchronized_lyrics_view.dart';
import 'package:reumenka/services/audio_handler.dart';
import 'package:reumenka/services/lrc_service.dart';
import 'package:reumenka/services/music_scanner_service.dart';
import 'package:reumenka/presentation/screens/lrc_studio_screen.dart';
import 'package:reumenka/presentation/widgets/story_card_share_modal.dart';

class NowPlayingScreen extends StatefulWidget {
  const NowPlayingScreen({super.key});

  @override
  State<NowPlayingScreen> createState() => _NowPlayingScreenState();
}

class _NowPlayingScreenState extends State<NowPlayingScreen> {
  bool _isDraggingSlider = false;
  double _dragValue = 0.0;
  bool _isPlayBtnPressed = false;

  // State Lirik
  bool _showLyrics = false;
  List<LyricLine> _currentLyrics = [];
  bool _isLoadingLyrics = false;

  StreamSubscription<MediaItem?>? _mediaItemSubscription;
  String? _lastSongId;

  @override
  void initState() {
    super.initState();
    _loadLyricsForCurrentSong();

    _mediaItemSubscription = audioHandler.mediaItem.listen((item) {
      if (item != null && item.id != _lastSongId) {
        _lastSongId = item.id;
        _loadLyricsForCurrentSong();
      }
    });
  }

  @override
  void dispose() {
    _mediaItemSubscription?.cancel();
    super.dispose();
  }

  Future<void> _loadLyricsForCurrentSong() async {
    final song = audioHandler.currentSong;
    if (song == null) return;

    setState(() => _isLoadingLyrics = true);
    final lyrics = await LrcService.instance.loadLyricsForSong(song.filePath);
    if (mounted) {
      setState(() {
        _currentLyrics = lyrics;
        _isLoadingLyrics = false;
      });
    }
  }

  Future<void> _handleToggleFavorite() async {
    final song = audioHandler.currentSong;
    if (song != null && song.id != null) {
      final newFav = await audioHandler.toggleCurrentFavorite();
      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            duration: const Duration(milliseconds: 1500),
            behavior: SnackBarBehavior.floating,
            backgroundColor: AppTheme.surfaceLightDark,
            content: Row(
              children: [
                Icon(
                  newFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                  color: newFav ? AppTheme.accentCyan : Colors.white60,
                  size: 20,
                ),
                const SizedBox(width: 12),
                Text(
                  newFav ? 'Tersimpan di Favorit Reumenka' : 'Dihapus dari Favorit',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: Colors.white12),
            ),
          ),
        );
      }
    }
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  /// WIDGET KARAOKE HALUS MENGALIR (FLUID SHADER SWEEP)
  Widget _buildInlineKaraokeLyric(Duration currentPosition) {
    if (_showLyrics || _currentLyrics.isEmpty) {
      return const SizedBox(height: 6);
    }

    int activeIdx = -1;
    for (int i = 0; i < _currentLyrics.length; i++) {
      if (currentPosition >= _currentLyrics[i].timestamp) {
        activeIdx = i;
      } else {
        break;
      }
    }

    if (activeIdx == -1) {
      return const SizedBox(
        height: 28,
        child: Center(
          child: Text('• • •', style: TextStyle(color: Colors.white24, fontSize: 13)),
        ),
      );
    }

    final line = _currentLyrics[activeIdx];
    final text = line.text.trim();
    if (text.isEmpty) {
      return const SizedBox(height: 6);
    }

    final nextTimestamp = (activeIdx + 1 < _currentLyrics.length)
        ? _currentLyrics[activeIdx + 1].timestamp
        : line.timestamp + const Duration(seconds: 4);

    final lineDurationMs = (nextTimestamp - line.timestamp).inMilliseconds;
    final elapsedMs = (currentPosition - line.timestamp).inMilliseconds;

    final safeDuration = lineDurationMs > 0 ? lineDurationMs : 3000;
    // Progress mengalir kontinu dari 0.0 sampai 1.0 setiap milidetik
    final progress = (elapsedMs / safeDuration).clamp(0.0, 1.0);

    return GestureDetector(
      onTap: () {
        setState(() {
          _showLyrics = true;
        });
      },
      child: Container(
        margin: const EdgeInsets.only(top: 10, bottom: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
        decoration: BoxDecoration(
          color: AppTheme.surfaceLightDark.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppTheme.primaryBlue.withAlpha(60), width: 1),
        ),
        child: ShaderMask(
          // GRADIENT SHADER: Sapuan warna Cyan mengalir lembut tanpa jeda patah-patah!
          shaderCallback: (bounds) {
            return LinearGradient(
              colors: [
                AppTheme.accentCyan,
                AppTheme.accentCyan,
                Colors.white.withValues(alpha: 0.25),
                Colors.white.withValues(alpha: 0.25),
              ],
              stops: [
                0.0,
                progress,
                (progress + 0.04).clamp(0.0, 1.0), // Gradasi tepi lembut
                1.0,
              ],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ).createShader(bounds);
          },
          blendMode: BlendMode.srcIn,
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: Colors.white,
              letterSpacing: 0.3,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bgDark,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 32, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
        centerTitle: true,
        title: Column(
          children: [
            const Text(
              'MEMUTAR DARI PERPUSTAKAAN',
              style: TextStyle(fontSize: 10, letterSpacing: 1.5, color: Colors.white54, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 2),
            Text(
              audioHandler.currentSong?.album ?? 'Reumenka',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.accentCyan),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.more_vert_rounded, color: Colors.white70),
            onPressed: () {
              final song = audioHandler.currentSong;
              if (song == null) return;

              showModalBottomSheet(
                context: context,
                backgroundColor: AppTheme.surfaceDark,
                shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
                builder: (ctx) => SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12.0),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ListTile(
                          leading: const Icon(Icons.edit_note_rounded, color: AppTheme.accentCyan, size: 26),
                          title: const Text('Buka LRC Studio', style: TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: const Text('Buat baru atau edit timing & teks lirik', style: TextStyle(fontSize: 11, color: Colors.white54)),
                          onTap: () {
                            Navigator.pop(ctx);
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (studioCtx) => LrcStudioScreen(
                                  song: song,
                                  onSaved: _loadLyricsForCurrentSong,
                                ),
                              ),
                            );
                          },
                        ),
                        ListTile(
                          leading: const Icon(Icons.share_rounded, color: AppTheme.accentCyan, size: 24),
                          title: const Text('Bagikan Kartu Lagu & Lirik', style: TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: const Text('Buat kartu estetik untuk Instagram Story & WhatsApp', style: TextStyle(fontSize: 11, color: Colors.white54)),
                          onTap: () {
                            Navigator.pop(ctx);
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (shareCtx) => StoryCardShareModal(
                                  song: song,
                                  lyrics: _currentLyrics,
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: StreamBuilder<MediaItem?>(
        stream: audioHandler.mediaItem,
        builder: (context, snapshot) {
          final mediaItem = snapshot.data;
          final song = audioHandler.currentSong;
          final mediaStoreId = song?.mediaStoreId;

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
              child: Column(
                children: [
                  const Spacer(flex: 1),

                  // 1. SWITCHER: ALBUM ARTWORK BESAR ATAU TAMPILAN LIRIK SINKRON
                  _showLyrics
                      ? SizedBox(
                          height: MediaQuery.of(context).size.width * 0.88,
                          child: _isLoadingLyrics
                              ? const Center(child: CircularProgressIndicator())
                              : SynchronizedLyricsView(
                                  lyrics: _currentLyrics,
                                  onLyricsUpdated: _loadLyricsForCurrentSong,
                                  onOpenLrcStudio: () {
                                  final song = audioHandler.currentSong;
                                    if (song != null) {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (ctx) => LrcStudioScreen(
                                            song: song,
                                            onSaved: _loadLyricsForCurrentSong,
                                          ),
                                        ),
                                      );
                                    }
                                  },
                                ),
                        )
                      : Center(
                          child: Container(
                            width: MediaQuery.of(context).size.width * 0.76,
                            height: MediaQuery.of(context).size.width * 0.76,
                            decoration: BoxDecoration(
                              color: AppTheme.surfaceLightDark,
                              borderRadius: BorderRadius.circular(28),
                              boxShadow: [
                                BoxShadow(
                                  color: AppTheme.primaryBlue.withAlpha(60),
                                  blurRadius: 36,
                                  offset: const Offset(0, 14),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(28),
                              child: mediaStoreId != null
                                  ? FutureBuilder<Uint8List?>(
                                      future: MusicScannerService.instance.getSongArtwork(
                                        mediaStoreId,
                                        filePath: song?.filePath,
                                      ),
                                      builder: (context, artSnapshot) {
                                        if (artSnapshot.hasData && artSnapshot.data != null) {
                                          return Image.memory(
                                            artSnapshot.data!,
                                            fit: BoxFit.cover,
                                            gaplessPlayback: true,
                                          );
                                        }
                                        return const Icon(
                                          Icons.music_note_rounded,
                                          color: Colors.white24,
                                          size: 96,
                                        );
                                      },
                                    )
                                  : const Icon(Icons.music_note_rounded, color: Colors.white24, size: 96),
                            ),
                          ),
                        ),

                  const Spacer(flex: 2),

                  // 2. KLUSTER INFORMASI: METADATA + LIRIK KARAOKE + PROGRESS BAR (DIRAPATKAN & SEIMBANG)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              mediaItem?.title ?? 'Tidak Ada Judul',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              mediaItem?.artist ?? 'Unknown Artist',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 14, color: Colors.white60),
                            ),
                          ],
                        ),
                      ),
                      StreamBuilder<bool>(
                        stream: audioHandler.currentFavoriteStream,
                        initialData: audioHandler.isCurrentFavorite,
                        builder: (context, favSnap) {
                          return Hearts2HeartsButton(
                            isFavorite: favSnap.data ?? false,
                            onTap: _handleToggleFavorite,
                          );
                        },
                      ),
                    ],
                  ),

                  // Lirik Karaoke Mengalir Halus
                  StreamBuilder<Duration>(
                    stream: audioHandler.player.positionStream,
                    builder: (context, posSnap) {
                      final currentPos = posSnap.data ?? Duration.zero;
                      return _buildInlineKaraokeLyric(currentPos);
                    },
                  ),

                  const SizedBox(height: 8),

                  // Progress Seek Bar
                  StreamBuilder<Duration>(
                    stream: audioHandler.player.positionStream,
                    builder: (context, posSnapshot) {
                      final position = posSnapshot.data ?? Duration.zero;
                      final total = mediaItem?.duration ?? Duration.zero;

                      final currentSeconds = _isDraggingSlider
                          ? _dragValue
                          : position.inMilliseconds.toDouble();
                      final totalSeconds = total.inMilliseconds.toDouble();
                      final maxVal = (totalSeconds > 0) ? totalSeconds : 1.0;
                      final progress = currentSeconds.clamp(0.0, maxVal);

                      return Column(
                        children: [
                          SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              trackHeight: 4,
                              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                              overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
                              activeTrackColor: AppTheme.primaryBlue,
                              inactiveTrackColor: Colors.white12,
                              thumbColor: AppTheme.accentCyan,
                              overlayColor: AppTheme.accentCyan.withAlpha(50),
                            ),
                            child: Slider(
                              value: progress,
                              max: maxVal,
                              onChanged: (val) {
                                setState(() {
                                  _isDraggingSlider = true;
                                  _dragValue = val;
                                });
                              },
                              onChangeEnd: (val) {
                                audioHandler.seek(Duration(milliseconds: val.toInt()));
                                setState(() {
                                  _isDraggingSlider = false;
                                });
                              },
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16.0),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  _formatDuration(_isDraggingSlider
                                      ? Duration(milliseconds: _dragValue.toInt())
                                      : position),
                                  style: const TextStyle(fontSize: 12, color: Colors.white38),
                                ),
                                Text(
                                  _formatDuration(total),
                                  style: const TextStyle(fontSize: 12, color: Colors.white38),
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),

                  const Spacer(flex: 1),

                  // 3. KONTROL PLAYBACK UTAMA
                  StreamBuilder<PlaybackState>(
                    stream: audioHandler.playbackState,
                    builder: (context, playSnapshot) {
                      final isPlaying = playSnapshot.data?.playing ?? false;

                      return Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          StreamBuilder<PlaybackMode>(
                            stream: audioHandler.playbackModeStream,
                            builder: (context, modeSnapshot) {
                              final mode = modeSnapshot.data ?? PlaybackMode.repeatAll;
                              final (icon, color, label) = switch (mode) {
                                PlaybackMode.repeatAll => (Icons.repeat_rounded, AppTheme.accentCyan, 'Ulangi Semua'),
                                PlaybackMode.repeatOne => (Icons.repeat_one_rounded, AppTheme.accentCyan, 'Ulangi 1 Lagu'),
                                PlaybackMode.shuffle => (Icons.shuffle_rounded, AppTheme.accentCyan, 'Acak Lagu'),
                                PlaybackMode.sequential => (Icons.arrow_forward_rounded, Colors.white38, 'Putar Urut'),
                              };

                              return IconButton(
                                tooltip: label,
                                icon: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 250),
                                  transitionBuilder: (child, anim) => ScaleTransition(scale: anim, child: child),
                                  child: Icon(icon, key: ValueKey(mode), color: color, size: 26),
                                ),
                                onPressed: () {
                                  final newMode = audioHandler.cyclePlaybackMode();
                                  final (msg, nIcon) = switch (newMode) {
                                    PlaybackMode.repeatAll => ('Ulangi Semua Lagu', Icons.repeat_rounded),
                                    PlaybackMode.repeatOne => ('Ulangi Lagu Ini', Icons.repeat_one_rounded),
                                    PlaybackMode.shuffle => ('Acak Lagu', Icons.shuffle_rounded),
                                    PlaybackMode.sequential => ('Putar Berurutan', Icons.arrow_forward_rounded),
                                  };
                                  ScaffoldMessenger.of(context).hideCurrentSnackBar();
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      duration: const Duration(milliseconds: 1000),
                                      behavior: SnackBarBehavior.floating,
                                      backgroundColor: AppTheme.surfaceLightDark,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                        side: const BorderSide(color: Colors.white12),
                                      ),
                                      content: Row(
                                        children: [
                                          Icon(nIcon, color: AppTheme.accentCyan, size: 20),
                                          const SizedBox(width: 12),
                                          Text(
                                            msg,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                              letterSpacing: 0.3,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              );
                            },
                          ),

                          IconButton(
                            icon: const Icon(Icons.skip_previous_rounded, color: Colors.white, size: 38),
                            onPressed: () {
                              audioHandler.skipToPrevious();
                              _loadLyricsForCurrentSong();
                            },
                          ),

                          GestureDetector(
                            onTapDown: (_) => setState(() => _isPlayBtnPressed = true),
                            onTapUp: (_) => setState(() => _isPlayBtnPressed = false),
                            onTapCancel: () => setState(() => _isPlayBtnPressed = false),
                            onTap: () {
                              if (isPlaying) {
                                audioHandler.pause();
                              } else {
                                audioHandler.play();
                              }
                            },
                            child: AnimatedScale(
                              scale: _isPlayBtnPressed ? 0.90 : 1.0,
                              duration: const Duration(milliseconds: 120),
                              curve: Curves.easeOutCubic,
                              child: Container(
                                width: 74,
                                height: 74,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: const LinearGradient(
                                    colors: [AppTheme.primaryBlue, AppTheme.accentCyan],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppTheme.primaryBlue.withAlpha(100),
                                      blurRadius: 22,
                                      offset: const Offset(0, 6),
                                    ),
                                  ],
                                ),
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 200),
                                  child: Icon(
                                    isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                    key: ValueKey(isPlaying),
                                    color: Colors.black,
                                    size: 42,
                                  ),
                                ),
                              ),
                            ),
                          ),

                          IconButton(
                            icon: const Icon(Icons.skip_next_rounded, color: Colors.white, size: 38),
                            onPressed: () {
                              audioHandler.skipToNext();
                              _loadLyricsForCurrentSong();
                            },
                          ),

                          IconButton(
                            tooltip: _showLyrics ? 'Tampilkan Sampul' : 'Tampilkan Lirik',
                            icon: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 200),
                              child: Icon(
                                _showLyrics ? Icons.music_note_rounded : Icons.lyrics_outlined,
                                key: ValueKey(_showLyrics),
                                color: _showLyrics ? AppTheme.accentCyan : Colors.white60,
                                size: 26,
                              ),
                            ),
                            onPressed: () {
                              setState(() {
                                _showLyrics = !_showLyrics;
                              });
                              if (_showLyrics) {
                                _loadLyricsForCurrentSong();
                              }
                            },
                          ),
                        ],
                      );
                    },
                  ),

                  const Spacer(flex: 1),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}