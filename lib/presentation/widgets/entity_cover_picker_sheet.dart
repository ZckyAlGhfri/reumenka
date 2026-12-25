import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:reumenka/core/theme/app_theme.dart';
import 'package:reumenka/data/repositories/entity_cover_repository.dart';

class EntityCoverPickerSheet {
  static Future<bool> show({
    required BuildContext context,
    required EntityCoverType type,
    required String entityKey,
    required String displayTitle,
  }) async {
    final existingPath = await EntityCoverRepository.instance.getCoverPath(
      type,
      entityKey,
    );
    if (!context.mounted) return false;

    final typeLabel = switch (type) {
      EntityCoverType.artist => 'Artis',
      EntityCoverType.album => 'Album',
      EntityCoverType.playlist => 'Playlist',
    };

    final changed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: AppTheme.surfaceDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    if (existingPath != null)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(
                          type == EntityCoverType.artist ? 22 : 10,
                        ),
                        child: Image.file(
                          File(existingPath),
                          width: 44,
                          height: 44,
                          fit: BoxFit.cover,
                        ),
                      )
                    else
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppTheme.surfaceLightDark,
                          borderRadius: BorderRadius.circular(
                            type == EntityCoverType.artist ? 22 : 10,
                          ),
                        ),
                        child: Icon(
                          switch (type) {
                            EntityCoverType.artist => Icons.person_rounded,
                            EntityCoverType.album => Icons.album_rounded,
                            EntityCoverType.playlist =>
                              Icons.queue_music_rounded,
                          },
                          color: AppTheme.accentCyan,
                        ),
                      ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Sampul $typeLabel',
                            style: const TextStyle(
                              color: AppTheme.accentCyan,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            displayTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                ListTile(
                  leading: const Icon(
                    Icons.photo_library_rounded,
                    color: AppTheme.accentCyan,
                  ),
                  title: const Text(
                    'Pilih Gambar dari Galeri',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    'Tampil di tab $typeLabel, halaman detail, & Reumenka Stats',
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                  onTap: () async {
                    final picker = ImagePicker();
                    final picked = await picker.pickImage(
                      source: ImageSource.gallery,
                      maxWidth: 960,
                      maxHeight: 960,
                      imageQuality: 90,
                    );
                    if (picked == null) {
                      if (sheetCtx.mounted) Navigator.pop(sheetCtx, false);
                      return;
                    }
                    await EntityCoverRepository.instance.saveCustomCover(
                      type: type,
                      key: entityKey,
                      sourceFilePath: picked.path,
                    );
                    if (sheetCtx.mounted) Navigator.pop(sheetCtx, true);
                  },
                ),
                if (existingPath != null)
                  ListTile(
                    leading: const Icon(
                      Icons.restore_rounded,
                      color: Colors.redAccent,
                    ),
                    title: const Text(
                      'Kembalikan ke Sampul Default',
                      style: TextStyle(
                        color: Colors.redAccent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onTap: () async {
                      await EntityCoverRepository.instance.clearCustomCover(
                        type: type,
                        key: entityKey,
                      );
                      if (sheetCtx.mounted) Navigator.pop(sheetCtx, true);
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );

    return changed ?? false;
  }
}
