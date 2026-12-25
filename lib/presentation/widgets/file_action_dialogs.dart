import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:reumenka/core/theme/app_theme.dart';
import 'package:reumenka/data/models/song_model.dart';
import 'package:reumenka/main.dart';
import 'package:reumenka/services/file_operation_service.dart';
import 'package:reumenka/services/music_scanner_service.dart';
import 'package:reumenka/services/permission_service.dart';

class FileActionDialogs {
  static Future<bool> _ensureStoragePermission(BuildContext context) async {
    final hasPermission = await PermissionService.instance.hasManageStoragePermission();
    if (hasPermission) return true;

    if (!context.mounted) return false;

    final proceed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceDark,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Colors.white12),
        ),
        title: const Text('Izin Pengelolaan File', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        content: const Text(
          'Untuk mengubah nama, metadata, sampul fisik, memindahkan, atau menghapus file lagu di penyimpanan internal, Android memerlukan Izin Akses Semua File.\n\nAktifkan tombol izin untuk Reumenka di halaman setelan yang akan terbuka?',
          style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal', style: TextStyle(color: Colors.white60)),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppTheme.primaryBlue),
            child: const Text('Buka Setelan'),
          ),
        ],
      ),
    );

    if (proceed == true) {
      await PermissionService.instance.requestManageStoragePermission();
      return await PermissionService.instance.hasManageStoragePermission();
    }

    return false;
  }

  static Future<void> _showUnsupportedFormatDialog(BuildContext context, String ext) async {
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceDark,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Colors.white12),
        ),
        title: const Text('Format Tidak Didukung', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        content: Text(
          'Penulisan metadata dan sampul permanen ke dalam file fisik saat ini hanya mendukung format .mp3.\n\nFile ini berformat ${ext.isEmpty ? "tidak diketahui" : ext.toUpperCase()}. Anda tetap dapat mengubah nama file, memindahkan folder, atau menghapusnya.',
          style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.45),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            style: FilledButton.styleFrom(backgroundColor: AppTheme.primaryBlue),
            child: const Text('Mengerti'),
          ),
        ],
      ),
    );
  }

  static void _showSnackBar(BuildContext context, String message, {bool isError = false}) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: isError ? Colors.red.shade900 : AppTheme.surfaceLightDark,
        behavior: SnackBarBehavior.floating,
        content: Text(message, style: const TextStyle(color: Colors.white)),
      ),
    );
  }

  static Future<void> showRenameDialog({
    required BuildContext context,
    required SongModel song,
    required VoidCallback onRefresh,
  }) async {
    final canProceed = await _ensureStoragePermission(context);
    if (!canProceed || !context.mounted) return;

    final currentBaseName = p.basenameWithoutExtension(song.filePath);
    final ext = p.extension(song.filePath);
    final controller = TextEditingController(text: currentBaseName);

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceDark,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Colors.white12),
        ),
        title: const Text('Ubah Nama File Fisik', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: controller,
              autofocus: true,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                filled: true,
                fillColor: AppTheme.surfaceLightDark,
                suffixText: ext,
                suffixStyle: const TextStyle(color: AppTheme.accentCyan, fontWeight: FontWeight.bold),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Mengubah nama file di penyimpanan internal (termasuk file lirik .lrc pendamping jika ada). Metadata Judul/Artis tetap terpisah.',
              style: TextStyle(fontSize: 11, color: Colors.white.withAlpha(140), height: 1.35),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal', style: TextStyle(color: Colors.white60)),
          ),
          FilledButton(
            onPressed: () async {
              final newName = controller.text.trim();
              if (newName.isNotEmpty) {
                final result = await FileOperationService.instance.renameSong(
                  song: song,
                  newNameWithoutExt: newName,
                );

                if (ctx.mounted) Navigator.pop(ctx);

                if (result.isSuccess && result.updatedSong != null) {
                  audioHandler.updateSongInQueue(result.updatedSong!);
                }
                if (context.mounted) {
                  _showSnackBar(context, result.message, isError: !result.isSuccess);
                }

                if (result.isSuccess) {
                  onRefresh();
                }
              }
            },
            style: FilledButton.styleFrom(backgroundColor: AppTheme.primaryBlue),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }

  static Future<void> showMoveDialog({
    required BuildContext context,
    required SongModel song,
    required VoidCallback onRefresh,
  }) async {
    final canProceed = await _ensureStoragePermission(context);
    if (!canProceed || !context.mounted) return;

    final musicRoot = await FileOperationService.instance.getMusicRootDirectory();
    if (!context.mounted) return;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surfaceDark,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => _MusicFolderBrowserSheet(
        song: song,
        musicRootPath: musicRoot,
        onMoveCompleted: (result) {
          if (result.isSuccess && result.updatedSong != null) {
            audioHandler.updateSongInQueue(result.updatedSong!);
          }
          if (context.mounted) {
            _showSnackBar(context, result.message, isError: !result.isSuccess);
          }
          if (result.isSuccess) {
            onRefresh();
          }
        },
      ),
    );
  }

  static Future<void> showDeleteDialog({
    required BuildContext context,
    required SongModel song,
    required VoidCallback onRefresh,
  }) async {
    final canProceed = await _ensureStoragePermission(context);
    if (!canProceed || !context.mounted) return;

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceDark,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Colors.white12),
        ),
        title: const Text('Hapus Lagu Fisik', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        content: Text(
          'File "${song.fileName}" akan dihapus permanen dari penyimpanan perangkat Anda.',
          style: const TextStyle(color: Colors.white70, fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal', style: TextStyle(color: Colors.white60)),
          ),
          FilledButton(
            onPressed: () async {
              final result = await FileOperationService.instance.deleteSong(song);

              if (ctx.mounted) Navigator.pop(ctx);

              if (context.mounted) {
                _showSnackBar(context, result.message, isError: !result.isSuccess);
              }

              if (result.isSuccess) {
                onRefresh();
              }
            },
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            child: const Text('Hapus Permanen'),
          ),
        ],
      ),
    );
  }

  static Future<void> showEditMetadataDialog({
    required BuildContext context,
    required SongModel song,
    required VoidCallback onRefresh,
  }) async {
    if (song.id == null) return;

    final ext = p.extension(song.filePath).toLowerCase();
    if (ext != '.mp3') {
      await _showUnsupportedFormatDialog(context, ext);
      return;
    }

    final canProceed = await _ensureStoragePermission(context);
    if (!canProceed || !context.mounted) return;

    final titleController = TextEditingController(text: song.title);
    final artistController = TextEditingController(text: song.artist == 'Unknown Artist' ? '' : song.artist);
    final albumController = TextEditingController(text: song.album == 'Unknown Album' ? '' : song.album);
    final genreController = TextEditingController(text: song.genre ?? '');
    final yearController = TextEditingController(text: song.year != null && song.year! > 1900 ? '${song.year}' : '');
    bool isSaving = false;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: AppTheme.surfaceDark,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Colors.white12),
          ),
          title: const Text('Edit Metadata MP3', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildEditField('Judul Lagu', titleController),
                const SizedBox(height: 12),
                _buildEditField('Artis / Penyanyi', artistController, hint: 'Unknown Artist'),
                const SizedBox(height: 12),
                _buildEditField('Nama Album', albumController, hint: 'Unknown Album'),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: _buildEditField('Genre', genreController, hint: 'Contoh: K-Pop'),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: yearController,
                        keyboardType: TextInputType.number,
                        maxLength: 4,
                        style: const TextStyle(color: Colors.white, fontSize: 14),
                        decoration: InputDecoration(
                          labelText: 'Tahun Rilis',
                          hintText: '2025',
                          counterText: '',
                          labelStyle: const TextStyle(color: Colors.white60, fontSize: 13),
                          hintStyle: const TextStyle(color: Colors.white24),
                          filled: true,
                          fillColor: AppTheme.bgDark,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: AppTheme.accentCyan),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'Perubahan ditulis langsung ke tag file .mp3 fisik agar permanen di penyimpanan internal.',
                  style: TextStyle(fontSize: 11, color: Colors.white.withAlpha(140), height: 1.35),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: isSaving ? null : () => Navigator.pop(ctx),
              child: const Text('Batal', style: TextStyle(color: Colors.white60)),
            ),
            FilledButton(
              onPressed: isSaving
                  ? null
                  : () async {
                      final newTitle = titleController.text.trim();
                      if (newTitle.isEmpty) return;

                      final rawYear = yearController.text.trim();
                      final parsedYear = int.tryParse(rawYear);

                      setDialogState(() => isSaving = true);
                      final result = await FileOperationService.instance.updateMp3Metadata(
                        song: song,
                        newTitle: newTitle,
                        newArtist: artistController.text.trim(),
                        newAlbum: albumController.text.trim(),
                        newGenre: genreController.text.trim(),
                        newYear: parsedYear,
                        clearYear: rawYear.isEmpty && song.year != null,
                      );

                      if (ctx.mounted) Navigator.pop(ctx);

                      if (result.isSuccess && result.updatedSong != null) {
                        audioHandler.updateSongInQueue(result.updatedSong!);
                      }
                      if (context.mounted) {
                        _showSnackBar(context, result.message, isError: !result.isSuccess);
                      }
                      if (result.isSuccess) {
                        onRefresh();
                      }
                    },
              style: FilledButton.styleFrom(backgroundColor: AppTheme.primaryBlue),
              child: isSaving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Simpan Permanen'),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _buildEditField(String label, TextEditingController controller, {String? hint}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.white54, fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        TextField(
          controller: controller,
          style: const TextStyle(color: Colors.white, fontSize: 14),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: Colors.white24, fontSize: 13),
            filled: true,
            fillColor: AppTheme.surfaceLightDark,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
          ),
        ),
      ],
    );
  }

  static Future<void> showArtworkEditorDialog({
    required BuildContext context,
    required SongModel song,
    required VoidCallback onRefresh,
  }) async {
    if (song.id == null) return;

    final ext = p.extension(song.filePath).toLowerCase();
    if (ext != '.mp3') {
      await _showUnsupportedFormatDialog(context, ext);
      return;
    }

    final canProceed = await _ensureStoragePermission(context);
    if (!canProceed || !context.mounted) return;

    final currentArtwork = await MusicScannerService.instance.getSongArtwork(
      song.mediaStoreId,
      filePath: song.filePath,
    );
    if (!context.mounted) return;

    final hasAnyCover = currentArtwork != null;
    final String statusText;
    if (song.hasCustomCover && hasAnyCover) {
      statusText = 'Sampul Kustom (Tertanam permanen di MP3)';
    } else if (hasAnyCover) {
      statusText = 'Sampul Bawaan Tertanam di File MP3';
    } else {
      statusText = 'Sampul Default Reumenka (Tanpa gambar)';
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surfaceDark,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 6.0),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        width: 56,
                        height: 56,
                        color: AppTheme.surfaceLightDark,
                        child: hasAnyCover
                            ? Image.memory(currentArtwork, fit: BoxFit.cover)
                            : const Icon(Icons.music_note_rounded, color: Colors.white38, size: 28),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Editor Sampul MP3',
                            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Colors.white),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: (song.hasCustomCover || hasAnyCover)
                                  ? AppTheme.primaryBlue.withAlpha(45)
                                  : Colors.white10,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              statusText,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: (song.hasCustomCover || hasAnyCover) ? AppTheme.accentCyan : Colors.white60,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              ListTile(
                leading: const Icon(Icons.photo_library_rounded, color: AppTheme.accentCyan, size: 26),
                title: const Text('Pilih dari Galeri', style: TextStyle(fontWeight: FontWeight.w600, color: Colors.white)),
                subtitle: const Text(
                  'Tanamkan foto dari galeri secara permanen ke dalam file .mp3',
                  style: TextStyle(fontSize: 11, color: Colors.white54),
                ),
                onTap: () async {
                  Navigator.pop(ctx);
                  final picker = ImagePicker();
                  final picked = await picker.pickImage(source: ImageSource.gallery);
                  if (picked != null) {
                    final bytes = await picked.readAsBytes();
                    final result = await MusicScannerService.instance.setCustomCover(song, bytes);
                    if (context.mounted) {
                      _showSnackBar(context, result.message, isError: !result.isSuccess);
                    }
                    if (result.isSuccess) {
                      final updated = SongModel(
                        id: song.id,
                        mediaStoreId: song.mediaStoreId,
                        title: song.title,
                        artist: song.artist,
                        album: song.album,
                        albumArtist: song.albumArtist,
                        genre: song.genre,
                        year: song.year,
                        trackNumber: song.trackNumber,
                        durationMs: song.durationMs,
                        fileSize: result.newFileSize > 0 ? result.newFileSize : song.fileSize,
                        filePath: song.filePath,
                        fileName: song.fileName,
                        folderPath: song.folderPath,
                        contentUri: song.contentUri,
                        dateAdded: song.dateAdded,
                        dateModified: result.newDateModified > 0 ? result.newDateModified : song.dateModified,
                        fingerprint: song.fingerprint,
                        hasCustomCover: true,
                      );
                      audioHandler.updateSongInQueue(updated);
                      onRefresh();
                    }
                  }
                },
              ),
              ListTile(
                enabled: hasAnyCover || song.hasCustomCover,
                leading: Icon(
                  Icons.delete_outline_rounded,
                  color: (hasAnyCover || song.hasCustomCover) ? Colors.redAccent : Colors.white24,
                  size: 26,
                ),
                title: Text(
                  'Hapus Sampul & Pakai Default',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: (hasAnyCover || song.hasCustomCover) ? Colors.redAccent : Colors.white24,
                  ),
                ),
                subtitle: Text(
                  'Hapus gambar dari file .mp3 agar kembali ke sampul default Reumenka',
                  style: TextStyle(
                    fontSize: 11,
                    color: (hasAnyCover || song.hasCustomCover) ? Colors.white54 : Colors.white24,
                  ),
                ),
                onTap: (hasAnyCover || song.hasCustomCover)
                    ? () async {
                        Navigator.pop(ctx);
                        final result = await MusicScannerService.instance.removeCustomCover(song);
                        if (context.mounted) {
                          _showSnackBar(context, result.message, isError: !result.isSuccess);
                        }
                        if (result.isSuccess) {
                          final updated = SongModel(
                            id: song.id,
                            mediaStoreId: song.mediaStoreId,
                            title: song.title,
                            artist: song.artist,
                            album: song.album,
                            albumArtist: song.albumArtist,
                            genre: song.genre,
                            year: song.year,
                            trackNumber: song.trackNumber,
                            durationMs: song.durationMs,
                            fileSize: result.newFileSize > 0 ? result.newFileSize : song.fileSize,
                            filePath: song.filePath,
                            fileName: song.fileName,
                            folderPath: song.folderPath,
                            contentUri: song.contentUri,
                            dateAdded: song.dateAdded,
                            dateModified: result.newDateModified > 0 ? result.newDateModified : song.dateModified,
                            fingerprint: song.fingerprint,
                            hasCustomCover: false,
                          );
                          audioHandler.updateSongInQueue(updated);
                          onRefresh();
                        }
                      }
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MusicFolderBrowserSheet extends StatefulWidget {
  final SongModel song;
  final String musicRootPath;
  final ValueChanged<FileOperationResult> onMoveCompleted;

  const _MusicFolderBrowserSheet({
    required this.song,
    required this.musicRootPath,
    required this.onMoveCompleted,
  });

  @override
  State<_MusicFolderBrowserSheet> createState() => _MusicFolderBrowserSheetState();
}

class _MusicFolderBrowserSheetState extends State<_MusicFolderBrowserSheet> {
  late String _currentDirPath;
  List<Directory> _subfolders = [];
  bool _isLoading = true;
  bool _isMoving = false;

  @override
  void initState() {
    super.initState();
    // Mulai dari folder Music (atau jika lagu sudah berada di subfolder Music, bisa mulai dari root Music agar rapi)
    _currentDirPath = widget.musicRootPath;
    _loadSubfolders();
  }

  Future<void> _loadSubfolders() async {
    setState(() => _isLoading = true);
    final dir = Directory(_currentDirPath);
    final List<Directory> folders = [];

    if (dir.existsSync()) {
      try {
        for (final entity in dir.listSync()) {
          if (entity is Directory) {
            final name = p.basename(entity.path);
            if (!name.startsWith('.')) {
              folders.add(entity);
            }
          }
        }
        folders.sort((a, b) => p.basename(a.path).toLowerCase().compareTo(p.basename(b.path).toLowerCase()));
      } catch (_) {}
    }

    if (mounted) {
      setState(() {
        _subfolders = folders;
        _isLoading = false;
      });
    }
  }

  bool get _isAtMusicRoot => p.equals(_currentDirPath, widget.musicRootPath);

  String get _relativePathLabel {
    if (_isAtMusicRoot) return 'Music';
    final rel = p.relative(_currentDirPath, from: widget.musicRootPath);
    return 'Music / ${rel.replaceAll(Platform.pathSeparator, ' / ')}';
  }

  Future<void> _showCreateFolderDialog() async {
    final controller = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceDark,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Colors.white12),
        ),
        title: const Text('Buat Folder Baru', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Lokasi: $_relativePathLabel',
              style: const TextStyle(fontSize: 11, color: AppTheme.accentCyan),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: controller,
              autofocus: true,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Nama folder...',
                hintStyle: const TextStyle(color: Colors.white38),
                filled: true,
                fillColor: AppTheme.surfaceLightDark,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal', style: TextStyle(color: Colors.white60)),
          ),
          FilledButton(
            onPressed: () async {
              final rawName = controller.text.trim();
              final illegalChars = RegExp(r'[\\/:*?"<>|]');
              if (rawName.isEmpty || illegalChars.hasMatch(rawName)) {
                return;
              }
              final newFolder = Directory(p.join(_currentDirPath, rawName));
              if (!newFolder.existsSync()) {
                newFolder.createSync(recursive: true);
              }
              if (ctx.mounted) Navigator.pop(ctx);
              await _loadSubfolders();
            },
            style: FilledButton.styleFrom(backgroundColor: AppTheme.primaryBlue),
            child: const Text('Buat'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isSameAsCurrentSongFolder = p.equals(_currentDirPath, widget.song.folderPath);

    return SafeArea(
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.68,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 12, 8),
              child: Row(
                children: [
                  if (!_isAtMusicRoot)
                    IconButton(
                      icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                      onPressed: () {
                        setState(() {
                          _currentDirPath = p.dirname(_currentDirPath);
                        });
                        _loadSubfolders();
                      },
                    ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Pindahkan ke Folder Music',
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _relativePathLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, color: AppTheme.accentCyan),
                        ),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _showCreateFolderDialog,
                    icon: const Icon(Icons.create_new_folder_outlined, size: 18, color: AppTheme.accentCyan),
                    label: const Text('Folder Baru', style: TextStyle(color: AppTheme.accentCyan, fontSize: 12.5)),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: Colors.white12),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _subfolders.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.folder_open_rounded, size: 48, color: Colors.white24),
                              const SizedBox(height: 10),
                              const Text(
                                'Belum ada subfolder di sini',
                                style: TextStyle(color: Colors.white54, fontSize: 13),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Anda bisa langsung memindahkan lagu ke folder ini\natau ketuk "Folder Baru" di kanan atas.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: Colors.white.withAlpha(110), fontSize: 11.5),
                              ),
                            ],
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          itemCount: _subfolders.length,
                          separatorBuilder: (_, _) => const Divider(height: 1, indent: 68, color: Colors.white10),
                          itemBuilder: (context, index) {
                            final folder = _subfolders[index];
                            final name = p.basename(folder.path);
                            final isSongHere = p.equals(folder.path, widget.song.folderPath);

                            return ListTile(
                              leading: Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: AppTheme.surfaceLightDark,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  Icons.folder_rounded,
                                  color: isSongHere ? Colors.white38 : AppTheme.accentCyan,
                                ),
                              ),
                              title: Text(
                                name,
                                style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.white, fontSize: 14.5),
                              ),
                              subtitle: isSongHere
                                  ? const Text('Lokasi lagu saat ini', style: TextStyle(fontSize: 11, color: AppTheme.accentCyan))
                                  : null,
                              trailing: const Icon(Icons.chevron_right_rounded, color: Colors.white38),
                              onTap: () {
                                setState(() {
                                  _currentDirPath = folder.path;
                                });
                                _loadSubfolders();
                              },
                            );
                          },
                        ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: Colors.white12, width: 0.5)),
              ),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: (isSameAsCurrentSongFolder || _isMoving)
                      ? null
                      : () async {
                          setState(() => _isMoving = true);
                          final result = await FileOperationService.instance.moveSong(
                            song: widget.song,
                            targetDirectoryPath: _currentDirPath,
                          );
                          if (context.mounted) Navigator.pop(context);
                          widget.onMoveCompleted(result);
                        },
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.primaryBlue,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  icon: _isMoving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.drive_file_move_rounded),
                  label: Text(
                    isSameAsCurrentSongFolder
                        ? 'Lagu Sudah di Folder Ini'
                        : 'Pindahkan ke "${p.basename(_currentDirPath)}"',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
