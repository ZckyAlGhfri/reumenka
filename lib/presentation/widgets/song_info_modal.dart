import 'dart:io';
import 'package:flutter/material.dart';
import 'package:reumenka/core/theme/app_theme.dart';
import 'package:reumenka/data/models/song_model.dart';

class SongInfoModal extends StatelessWidget {
  final SongModel song;

  const SongInfoModal({super.key, required this.song});

  String _formatFileSize(int bytes) {
    if (bytes <= 0) return '0 B';
    const suffixes = ['B', 'KB', 'MB', 'GB'];
    var i = (bytes.bitLength - 1) ~/ 10;
    if (i >= suffixes.length) i = suffixes.length - 1;
    final size = bytes / (1 << (i * 10));
    return '${size.toStringAsFixed(1)} ${suffixes[i]}';
  }

  String _formatDuration(int ms) {
    final d = Duration(milliseconds: ms);
    return '${d.inMinutes.remainder(60).toString().padLeft(2, '0')}:${d.inSeconds.remainder(60).toString().padLeft(2, '0')}';
  }

  String _getFileExtension(String path) {
    final dotIndex = path.lastIndexOf('.');
    if (dotIndex != -1 && dotIndex < path.length - 1) {
      return path.substring(dotIndex + 1).toUpperCase();
    }
    return 'AUDIO';
  }

  @override
  Widget build(BuildContext context) {
    final fileExt = _getFileExtension(song.filePath);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Informasi Lagu',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryBlue.withAlpha(40),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppTheme.accentCyan.withAlpha(80)),
                    ),
                    child: Text(
                      fileExt,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.accentCyan),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // 1. METADATA MUSIK
              const Text(
                'METADATA MUSIK',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.2, color: AppTheme.accentCyan),
              ),
              const SizedBox(height: 8),
              _buildInfoRow('Judul', song.title),
              _buildInfoRow('Artis', song.artist),
              _buildInfoRow('Album', song.album),
              _buildInfoRow('Durasi', _formatDuration(song.durationMs)),

              const Divider(height: 24, thickness: 0.5, color: Colors.white12),

              // 2. INFORMASI FILE FISIK
              const Text(
                'FILE FISIK',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.2, color: AppTheme.accentCyan),
              ),
              const SizedBox(height: 8),
              _buildInfoRow('Nama File', song.fileName),
              _buildInfoRow('Ukuran File', _formatFileSize(song.fileSize)),
              _buildInfoRow('Lokasi Folder', song.folderPath),
              _buildInfoRow('Path Lengkap', song.filePath),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: Colors.white38)),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: Colors.white),
          ),
        ],
      ),
    );
  }
}