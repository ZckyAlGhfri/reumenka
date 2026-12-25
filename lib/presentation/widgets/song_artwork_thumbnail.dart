import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:reumenka/core/theme/app_theme.dart';
import 'package:reumenka/services/music_scanner_service.dart';

class SongArtworkThumbnail extends StatefulWidget {
  final int mediaStoreId;
  final String? filePath;
  final int dateModified;
  final double size;
  final double borderRadius;
  final IconData fallbackIcon;
  final Color fallbackColor;
  final double fallbackIconSize;

  const SongArtworkThumbnail({
    super.key,
    required this.mediaStoreId,
    this.filePath,
    this.dateModified = 0,
    this.size = 48,
    this.borderRadius = 10,
    this.fallbackIcon = Icons.music_note_rounded,
    this.fallbackColor = Colors.white38,
    this.fallbackIconSize = 26,
  });

  @override
  State<SongArtworkThumbnail> createState() => _SongArtworkThumbnailState();
}

class _SongArtworkThumbnailState extends State<SongArtworkThumbnail> {
  Future<Uint8List?>? _loadFuture;

  @override
  void initState() {
    super.initState();
    _initIfNeeded();
  }

  @override
  void didUpdateWidget(covariant SongArtworkThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mediaStoreId != widget.mediaStoreId ||
        oldWidget.filePath != widget.filePath ||
        oldWidget.dateModified != widget.dateModified) {
      _loadFuture = null;
      _initIfNeeded();
    }
  }

  void _initIfNeeded() {
    final scanner = MusicScannerService.instance;
    if (!scanner.isThumbnailCached(widget.mediaStoreId, filePath: widget.filePath)) {
      _loadFuture = scanner.getSongThumbnail(
        widget.mediaStoreId,
        filePath: widget.filePath,
      );
    }
  }

  Widget _buildImage(Uint8List? bytes) {
    if (bytes != null && bytes.isNotEmpty) {
      final decodePx = (widget.size * 3).round().clamp(96, 360);
      return Image.memory(
        bytes,
        fit: BoxFit.cover,
        cacheWidth: decodePx,
        cacheHeight: decodePx,
        gaplessPlayback: true,
      );
    }
    return Icon(
      widget.fallbackIcon,
      color: widget.fallbackColor,
      size: widget.fallbackIconSize,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scanner = MusicScannerService.instance;
    final cachedHit = scanner.isThumbnailCached(widget.mediaStoreId, filePath: widget.filePath);

    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.borderRadius),
      child: Container(
        width: widget.size,
        height: widget.size,
        color: AppTheme.surfaceLightDark,
        child: cachedHit
            ? _buildImage(scanner.getCachedThumbnailSync(widget.mediaStoreId, filePath: widget.filePath))
            : FutureBuilder<Uint8List?>(
                future: _loadFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.done) {
                    return _buildImage(snapshot.data);
                  }
                  return Icon(
                    widget.fallbackIcon,
                    color: widget.fallbackColor,
                    size: widget.fallbackIconSize,
                  );
                },
              ),
      ),
    );
  }
}
