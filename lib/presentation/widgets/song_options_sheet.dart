import 'package:flutter/material.dart';
import 'package:reumenka/core/theme/app_theme.dart';
import 'package:reumenka/data/models/song_model.dart';
import 'package:reumenka/data/repositories/playlist_repository.dart';
import 'package:reumenka/data/repositories/song_hook_repository.dart';
import 'package:reumenka/main.dart' show audioHandler;
import 'package:reumenka/presentation/widgets/file_action_dialogs.dart';
import 'package:reumenka/presentation/widgets/song_info_modal.dart';

class SongOptionsSheet {
  static void show({
    required BuildContext context,
    required SongModel song,
    required VoidCallback onRefresh,
  }) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surfaceDark,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12.0),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.playlist_add_rounded, color: AppTheme.accentCyan, size: 26),
                  title: const Text('Tambah ke Playlist', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(
                    song.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white54),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    showAddToPlaylistSheet(context: context, song: song, onPlaylistChanged: onRefresh);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.edit_rounded, color: Colors.white70, size: 22),
                  title: const Text('Ubah Nama File', style: TextStyle(fontWeight: FontWeight.w600)),
                  onTap: () {
                    Navigator.pop(ctx);
                    FileActionDialogs.showRenameDialog(
                      context: context,
                      song: song,
                      onRefresh: onRefresh,
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.edit_note_rounded, color: AppTheme.accentCyan, size: 24),
                  title: const Text('Edit Metadata Musik', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: const Text(
                    'Tulis Judul, Artis, atau Album permanen ke MP3',
                    style: TextStyle(fontSize: 11, color: Colors.white38),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    FileActionDialogs.showEditMetadataDialog(
                      context: context,
                      song: song,
                      onRefresh: onRefresh,
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.image_outlined, color: AppTheme.accentCyan, size: 24),
                  title: const Text('Ubah Sampul Lagu', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: const Text(
                    'Tanamkan foto ke MP3 atau pakai sampul default',
                    style: TextStyle(fontSize: 11, color: Colors.white38),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    FileActionDialogs.showArtworkEditorDialog(
                      context: context,
                      song: song,
                      onRefresh: onRefresh,
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.graphic_eq_rounded, color: Colors.amberAccent, size: 22),
                  title: const Text('Atur Detik Reff (Stats)', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: const Text(
                    'Tentukan titik awal cuplikan lagu di Reumenka Stats',
                    style: TextStyle(fontSize: 11, color: Colors.white38),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _showReffHookDialog(context, song);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.drive_file_move_rounded, color: Colors.white70, size: 22),
                  title: const Text('Pindahkan File', style: TextStyle(fontWeight: FontWeight.w600)),
                  onTap: () {
                    Navigator.pop(ctx);
                    FileActionDialogs.showMoveDialog(
                      context: context,
                      song: song,
                      onRefresh: onRefresh,
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.info_outline_rounded, color: Colors.white70, size: 24),
                  title: const Text('Detail Informasi Lagu', style: TextStyle(fontWeight: FontWeight.w600)),
                  onTap: () {
                    Navigator.pop(ctx);
                    showModalBottomSheet(
                      context: context,
                      backgroundColor: AppTheme.surfaceDark,
                      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
                      builder: (modalCtx) => SongInfoModal(song: song),
                    );
                  },
                ),
                const Divider(height: 12, thickness: 0.5, color: Colors.white12),
                ListTile(
                  leading: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 24),
                  title: const Text('Hapus Lagu Fisik', style: TextStyle(fontWeight: FontWeight.w600, color: Colors.redAccent)),
                  onTap: () {
                    Navigator.pop(ctx);
                    FileActionDialogs.showDeleteDialog(
                      context: context,
                      song: song,
                      onRefresh: onRefresh,
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static Future<void> showAddToPlaylistSheet({
    required BuildContext context,
    required SongModel song,
    VoidCallback? onPlaylistChanged,
  }) async {
    if (song.id == null) return;
    final playlists = await PlaylistRepository.instance.getAllPlaylists();
    if (!context.mounted) return;

    await showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surfaceDark,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(20.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Pilih Playlist', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  IconButton(
                    icon: const Icon(Icons.add_rounded, color: AppTheme.accentCyan),
                    onPressed: () async {
                      Navigator.pop(ctx);
                      await showCreatePlaylistDialog(
                        context: context,
                        onCreated: onPlaylistChanged,
                      );
                    },
                  ),
                ],
              ),
            ),
            if (playlists.isEmpty)
              const Padding(
                padding: EdgeInsets.all(32.0),
                child: Text('Belum ada playlist.', style: TextStyle(color: Colors.white54)),
              )
            else
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: playlists.length,
                  itemBuilder: (itemCtx, i) {
                    final pl = playlists[i];
                    return ListTile(
                      leading: const Icon(Icons.queue_music_rounded, color: AppTheme.primaryBlue),
                      title: Text(pl.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text('${pl.songCount} lagu', style: const TextStyle(color: Colors.white38)),
                      onTap: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        final added = await PlaylistRepository.instance.addSongToPlaylist(pl.id, song.id!);
                        onPlaylistChanged?.call();
                        if (ctx.mounted) Navigator.pop(ctx);
                        messenger.showSnackBar(
                          SnackBar(
                            backgroundColor: AppTheme.surfaceLightDark,
                            behavior: SnackBarBehavior.floating,
                            content: Text(
                              added ? 'Ditambahkan ke "${pl.name}"' : 'Lagu sudah ada di playlist ini',
                              style: const TextStyle(color: Colors.white),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  static Future<void> showCreatePlaylistDialog({
    required BuildContext context,
    VoidCallback? onCreated,
  }) async {
    final textController = TextEditingController();

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceDark,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Colors.white12),
        ),
        title: const Text('Playlist Baru', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        content: TextField(
          controller: textController,
          autofocus: true,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: 'Nama Playlist...',
            hintStyle: const TextStyle(color: Colors.white38),
            filled: true,
            fillColor: AppTheme.surfaceLightDark,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal', style: TextStyle(color: Colors.white60)),
          ),
          FilledButton(
            onPressed: () async {
              final name = textController.text.trim();
              if (name.isNotEmpty) {
                await PlaylistRepository.instance.createPlaylist(name);
                onCreated?.call();
                if (ctx.mounted) Navigator.pop(ctx);
              }
            },
            style: FilledButton.styleFrom(backgroundColor: AppTheme.primaryBlue),
            child: const Text('Buat'),
          ),
        ],
      ),
    );
  }

  static Future<String?> showRenamePlaylistDialog({
    required BuildContext context,
    required PlaylistEntity playlist,
    VoidCallback? onRenamed,
  }) async {
    final textController = TextEditingController(text: playlist.name);
    String? updatedName;

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceDark,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Colors.white12),
        ),
        title: const Text('Ganti Nama Playlist', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        content: TextField(
          controller: textController,
          autofocus: true,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: 'Nama Playlist baru...',
            hintStyle: const TextStyle(color: Colors.white38),
            filled: true,
            fillColor: AppTheme.surfaceLightDark,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal', style: TextStyle(color: Colors.white60)),
          ),
          FilledButton(
            onPressed: () async {
              final newName = textController.text.trim();
              if (newName.isNotEmpty) {
                await PlaylistRepository.instance.renamePlaylist(playlist.id, newName);
                updatedName = newName;
                onRenamed?.call();
                if (ctx.mounted) Navigator.pop(ctx);
              }
            },
            style: FilledButton.styleFrom(backgroundColor: AppTheme.primaryBlue),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    return updatedName;
  }

  static Future<void> _showReffHookDialog(
    BuildContext context,
    SongModel song,
  ) async {
    final songId = song.id;
    if (songId == null) return;

    final existingMs = await SongHookRepository.instance.getManualReffStartMs(songId);
    if (!context.mounted) return;

    await showDialog<void>(
      context: context,
      builder: (ctx) => _ReffHookDialog(
        songId: songId,
        existingMs: existingMs,
        initialPositionMs:
            audioHandler.currentSong?.id == songId
                ? audioHandler.playbackState.value.updatePosition.inMilliseconds
                : 0,
      ),
    );
  }
}

class _ReffHookDialog extends StatefulWidget {
  final int songId;
  final int? existingMs;
  final int initialPositionMs;

  const _ReffHookDialog({
    required this.songId,
    required this.existingMs,
    required this.initialPositionMs,
  });

  @override
  State<_ReffHookDialog> createState() => _ReffHookDialogState();
}

class _ReffHookDialogState extends State<_ReffHookDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.existingMs != null ? _formatMmSs(widget.existingMs!) : '',
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  static String _formatMmSs(int ms) {
    final totalSec = (ms / 1000).round();
    final m = (totalSec ~/ 60).toString().padLeft(2, '0');
    final s = (totalSec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  static int? _parseMmSs(String raw) {
    final cleaned = raw.trim();
    if (cleaned.isEmpty) return null;
    final parts = cleaned.split(':');
    if (parts.length == 2) {
      final m = int.tryParse(parts[0]);
      final s = int.tryParse(parts[1]);
      if (m != null && s != null && m >= 0 && s >= 0 && s < 60) {
        return ((m * 60) + s) * 1000;
      }
    } else if (parts.length == 1) {
      final s = int.tryParse(parts[0]);
      if (s != null && s >= 0) return s * 1000;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppTheme.surfaceDark,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Colors.white12),
      ),
      title: const Text(
        'Atur Detik Reff',
        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Format mm:ss (contoh 00:52). Jika dikosongkan, Reumenka Stats otomatis mencari Reff dari lirik .lrc atau titik 35% durasi.',
            style: TextStyle(color: Colors.white60, fontSize: 12, height: 1.4),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            keyboardType: TextInputType.datetime,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: '00:52',
              hintStyle: const TextStyle(color: Colors.white24),
              filled: true,
              fillColor: AppTheme.bgDark,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          if (widget.initialPositionMs > 0) ...[
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () {
                _controller.text = _formatMmSs(widget.initialPositionMs);
              },
              icon: const Icon(Icons.my_location_rounded, size: 16, color: AppTheme.accentCyan),
              label: Text(
                'Gunakan posisi putar (${_formatMmSs(widget.initialPositionMs)})',
                style: const TextStyle(color: AppTheme.accentCyan, fontSize: 12),
              ),
            ),
          ],
        ],
      ),
      actions: [
        if (widget.existingMs != null)
          TextButton(
            onPressed: () async {
              await SongHookRepository.instance.clearManualReffStartMs(widget.songId);
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('Reset Otomatis', style: TextStyle(color: Colors.redAccent)),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal', style: TextStyle(color: Colors.white60)),
        ),
        FilledButton(
          onPressed: () async {
            final ms = _parseMmSs(_controller.text);
            if (_controller.text.trim().isEmpty) {
              await SongHookRepository.instance.clearManualReffStartMs(widget.songId);
            } else if (ms != null) {
              await SongHookRepository.instance.setManualReffStartMs(widget.songId, ms);
            }
            if (context.mounted) Navigator.pop(context);
          },
          style: FilledButton.styleFrom(backgroundColor: AppTheme.primaryBlue),
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
