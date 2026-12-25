import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:reumenka/core/theme/app_theme.dart';
import 'package:reumenka/main.dart';
import 'package:reumenka/services/lrc_service.dart';

class SynchronizedLyricsView extends StatefulWidget {
  final List<LyricLine> lyrics;
  final VoidCallback onOpenLrcStudio;
  final VoidCallback onLyricsUpdated;

  const SynchronizedLyricsView({
    super.key,
    required this.lyrics,
    required this.onOpenLrcStudio,
    required this.onLyricsUpdated,
  });

  @override
  State<SynchronizedLyricsView> createState() => _SynchronizedLyricsViewState();
}

class _SynchronizedLyricsViewState extends State<SynchronizedLyricsView> {
  final ScrollController _scrollController = ScrollController();
  List<GlobalKey> _lineKeys = [];
  int _lastActiveIndex = -1;
  bool _isUserScrolling = false;
  Duration _lastPosition = Duration.zero;

  @override
  void initState() {
    super.initState();
    _initKeys();
  }

  @override
  void didUpdateWidget(covariant SynchronizedLyricsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Jika lirik berganti (ganti lagu), reset scroll ke paling atas
    if (widget.lyrics != oldWidget.lyrics) {
      _initKeys();
      _lastActiveIndex = -1;
      _isUserScrolling = false;
      _lastPosition = Duration.zero;
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(0.0);
      }
    }
  }

  void _initKeys() {
    _lineKeys = List.generate(widget.lyrics.length, (_) => GlobalKey());
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  int _findActiveIndex(Duration currentPos) {
    int active = -1;
    for (int i = 0; i < widget.lyrics.length; i++) {
      if (currentPos >= widget.lyrics[i].timestamp) {
        active = i;
      } else {
        break;
      }
    }
    return active;
  }

  void _scrollToActive(int activeIndex, {bool isSeeking = false}) {
    if (activeIndex < 0 || activeIndex >= _lineKeys.length) return;
    if (_isUserScrolling && !isSeeking) return;

    final keyContext = _lineKeys[activeIndex].currentContext;
    if (keyContext != null) {
      Scrollable.ensureVisible(
        keyContext,
        alignment: 0.45,
        // Durasi 200ms agar sangat lincah mengikuti lagu rap berkecepatan tinggi
        duration: isSeeking ? const Duration(milliseconds: 250) : const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _showSelectLrcModal(BuildContext context) {
    final availableFiles = LrcService.instance.getAvailableLrcFiles();
    final song = audioHandler.currentSong;

    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surfaceDark,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20.0, vertical: 4.0),
                child: Text('Pilih File Lirik .lrc', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Colors.white)),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20.0, vertical: 2.0),
                child: Text('Dari folder /Music/Reumenka/Lyrics atau /Download/src/', style: TextStyle(fontSize: 11, color: Colors.white54)),
              ),
              const SizedBox(height: 12),
              if (availableFiles.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(32.0),
                  child: Center(
                    child: Text('Tidak ada file .lrc ditemukan di folder khusus.', style: TextStyle(color: Colors.white38)),
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: availableFiles.length,
                    separatorBuilder: (context, index) => const Divider(height: 1, thickness: 0.5, color: Colors.white10),
                    itemBuilder: (context, index) {
                      final file = availableFiles[index];
                      final name = p.basename(file.path);

                      return ListTile(
                        leading: const Icon(Icons.description_outlined, color: AppTheme.accentCyan),
                        title: Text(name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.white)),
                        subtitle: Text(p.dirname(file.path), style: const TextStyle(fontSize: 11, color: Colors.white38)),
                        onTap: () async {
                          if (song != null) {
                            final targetLrcPath = p.setExtension(song.filePath, '.lrc');
                            await file.copy(targetLrcPath);
                            widget.onLyricsUpdated();
                            if (ctx.mounted) Navigator.pop(ctx);
                          }
                        },
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.lyrics.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.lyrics_outlined, size: 56, color: Colors.white24),
            const SizedBox(height: 16),
            const Text(
              'Lirik Belum Tersedia',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white70),
            ),
            const SizedBox(height: 6),
            const Text(
              'File .lrc untuk lagu ini belum ditemukan.',
              style: TextStyle(fontSize: 12, color: Colors.white38),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _showSelectLrcModal(context),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.accentCyan,
                    side: const BorderSide(color: AppTheme.accentCyan),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  icon: const Icon(Icons.folder_open_rounded, size: 18),
                  label: const Text('Pilih Lirik'),
                ),
                const SizedBox(width: 12),
                FilledButton.icon(
                  onPressed: widget.onOpenLrcStudio,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.primaryBlue,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  icon: const Icon(Icons.edit_note_rounded, size: 20),
                  label: const Text('Buat Lirik'),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return StreamBuilder<Duration>(
      stream: audioHandler.player.positionStream,
      builder: (context, snapshot) {
        final currentPos = snapshot.data ?? Duration.zero;
        final activeIndex = _findActiveIndex(currentPos);

        // DETEKSI SEEK INSTAN: Jika waktu melompat lebih dari 1.5 detik (pengguna menggeser slider)
        final isSeeking = (currentPos - _lastPosition).inMilliseconds.abs() > 1500;
        _lastPosition = currentPos;

        if (isSeeking) {
          _isUserScrolling = false; // Buka kunci scroll otomatis
        }

        if (activeIndex != _lastActiveIndex || isSeeking) {
          _lastActiveIndex = activeIndex;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _scrollToActive(activeIndex, isSeeking: isSeeking);
          });
        }

        return NotificationListener<ScrollNotification>(
          onNotification: (notification) {
            if (notification is ScrollStartNotification) {
              _isUserScrolling = true;
            } else if (notification is ScrollEndNotification) {
              Future.delayed(const Duration(seconds: 2), () {
                if (mounted) _isUserScrolling = false;
              });
            }
            return false;
          },
          // Menggunakan SingleChildScrollView agar seluruh baris selalu siap di memori
          child: SingleChildScrollView(
            controller: _scrollController,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 120),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: List.generate(widget.lyrics.length, (index) {
                final line = widget.lyrics[index];
                final isActive = index == activeIndex;

                return Container(
                  key: _lineKeys.length > index ? _lineKeys[index] : null,
                  padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 8.0),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      audioHandler.seek(line.timestamp);
                    },
                    child: AnimatedDefaultTextStyle(
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOut,
                      style: TextStyle(
                        fontSize: isActive ? 20 : 16,
                        fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
                        color: isActive ? Colors.white : Colors.white24,
                        height: 1.4,
                        letterSpacing: isActive ? 0.2 : 0.0,
                        shadows: isActive
                            ? [
                                Shadow(
                                  color: AppTheme.accentCyan.withAlpha(160),
                                  blurRadius: 16,
                                ),
                              ]
                            : null,
                      ),
                      child: Text(
                        line.text.isEmpty ? '• • •' : line.text,
                        textAlign: TextAlign.left,
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        );
      },
    );
  }
}