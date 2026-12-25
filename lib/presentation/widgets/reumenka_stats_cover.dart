import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:reumenka/data/repositories/entity_cover_repository.dart';
import 'package:reumenka/data/repositories/stats_repository.dart';
import 'package:reumenka/services/music_scanner_service.dart';

enum StatsCoverKind {
  song,
  artist,
  album,
  playlist,
}

class ReumenkaStatsCover extends StatelessWidget {
  final StatsCoverKind kind;
  final String label;
  final String? entityKey;
  final SongArtworkRef? artwork;
  final List<SongArtworkRef>? playlistArtworks;
  final double size;
  final BorderRadius? borderRadius;

  const ReumenkaStatsCover({
    super.key,
    required this.kind,
    required this.label,
    this.entityKey,
    this.artwork,
    this.playlistArtworks,
    this.size = 120,
    this.borderRadius,
  });

  EntityCoverType? get _entityCoverType => switch (kind) {
        StatsCoverKind.artist => EntityCoverType.artist,
        StatsCoverKind.album => EntityCoverType.album,
        StatsCoverKind.playlist => EntityCoverType.playlist,
        StatsCoverKind.song => null,
      };

  String get _resolvedEntityKey => switch (kind) {
        StatsCoverKind.artist =>
          entityKey ?? EntityCoverRepository.artistKey(label),
        StatsCoverKind.album =>
          entityKey ?? EntityCoverRepository.albumKey(label),
        StatsCoverKind.playlist => entityKey ?? label,
        StatsCoverKind.song => label,
      };

  @override
  Widget build(BuildContext context) {
    final radius = borderRadius ??
        BorderRadius.circular(
          kind == StatsCoverKind.artist ? size * 0.5 : (size >= 100 ? 18 : 12),
        );

    final entityType = _entityCoverType;
    if (entityType != null) {
      return ClipRRect(
        borderRadius: radius,
        child: SizedBox(
          width: size,
          height: size,
          child: ValueListenableBuilder<int>(
            valueListenable: EntityCoverRepository.instance.coverRevision,
            builder: (context, _, _) {
              final syncPath = EntityCoverRepository.instance
                  .getCachedCoverPathSync(entityType, _resolvedEntityKey);
              if (syncPath != null) {
                return _buildCustomImage(syncPath);
              }
              return FutureBuilder<String?>(
                future: EntityCoverRepository.instance.getCoverPath(
                  entityType,
                  _resolvedEntityKey,
                ),
                builder: (context, snap) {
                  final customPath = snap.data;
                  if (customPath != null && customPath.isNotEmpty) {
                    return _buildCustomImage(customPath);
                  }
                  return _buildBody();
                },
              );
            },
          ),
        ),
      );
    }

    return ClipRRect(
      borderRadius: radius,
      child: SizedBox(
        width: size,
        height: size,
        child: _buildBody(),
      ),
    );
  }

  Widget _buildCustomImage(String path) {
    final decodePx = (size * 3).round().clamp(140, 900);
    return Image.file(
      File(path),
      width: size,
      height: size,
      fit: BoxFit.cover,
      cacheWidth: decodePx,
      cacheHeight: decodePx,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => _buildBody(),
    );
  }

  Widget _buildBody() {
    if (kind == StatsCoverKind.playlist &&
        playlistArtworks != null &&
        playlistArtworks!.length >= 2) {
      return _PlaylistCollageCover(
        artworks: playlistArtworks!,
        label: label,
        size: size,
      );
    }

    final targetRef = artwork ??
        ((playlistArtworks != null && playlistArtworks!.isNotEmpty)
            ? playlistArtworks!.first
            : null);

    if (targetRef == null || targetRef.mediaStoreId <= 0) {
      return _BespokeStatsDefaultCover(
        kind: kind,
        label: label,
        size: size,
      );
    }

    return _ArtworkWithStatsFallback(
      artworkRef: targetRef,
      kind: kind,
      label: label,
      size: size,
    );
  }
}

class _ArtworkWithStatsFallback extends StatefulWidget {
  final SongArtworkRef artworkRef;
  final StatsCoverKind kind;
  final String label;
  final double size;

  const _ArtworkWithStatsFallback({
    required this.artworkRef,
    required this.kind,
    required this.label,
    required this.size,
  });

  @override
  State<_ArtworkWithStatsFallback> createState() =>
      _ArtworkWithStatsFallbackState();
}

class _ArtworkWithStatsFallbackState extends State<_ArtworkWithStatsFallback> {
  Uint8List? _bytes;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant _ArtworkWithStatsFallback oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.artworkRef.mediaStoreId != widget.artworkRef.mediaStoreId ||
        oldWidget.artworkRef.filePath != widget.artworkRef.filePath) {
      _load();
    }
  }

  Future<void> _load() async {
    final highRes = widget.size >= 100;
    final scanner = MusicScannerService.instance;
    if (!highRes) {
      final syncCached = scanner.getCachedThumbnailSync(
        widget.artworkRef.mediaStoreId,
        filePath: widget.artworkRef.filePath,
      );
      if (syncCached != null) {
        if (mounted) {
          setState(() {
            _bytes = syncCached;
            _loaded = true;
          });
        }
        return;
      }
    }

    final fetched = highRes
        ? await scanner.getSongArtwork(
            widget.artworkRef.mediaStoreId,
            filePath: widget.artworkRef.filePath,
          )
        : await scanner.getSongThumbnail(
            widget.artworkRef.mediaStoreId,
            filePath: widget.artworkRef.filePath,
          );
    if (!mounted) return;
    setState(() {
      _bytes = fetched;
      _loaded = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loaded && _bytes != null && _bytes!.isNotEmpty) {
      return Image.memory(
        _bytes!,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => _BespokeStatsDefaultCover(
          kind: widget.kind,
          label: widget.label,
          size: widget.size,
        ),
      );
    }

    return _BespokeStatsDefaultCover(
      kind: widget.kind,
      label: widget.label,
      size: widget.size,
    );
  }
}

class _PlaylistCollageCover extends StatelessWidget {
  final List<SongArtworkRef> artworks;
  final String label;
  final double size;

  const _PlaylistCollageCover({
    required this.artworks,
    required this.label,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    final items = List<SongArtworkRef?>.generate(
      4,
      (i) => i < artworks.length ? artworks[i] : null,
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        Column(
          children: [
            Expanded(
              child: Row(
                children: [
                  Expanded(child: _tile(items[0], 0)),
                  const SizedBox(width: 1.5),
                  Expanded(child: _tile(items[1], 1)),
                ],
              ),
            ),
            const SizedBox(height: 1.5),
            Expanded(
              child: Row(
                children: [
                  Expanded(child: _tile(items[2], 2)),
                  const SizedBox(width: 1.5),
                  Expanded(child: _tile(items[3], 3)),
                ],
              ),
            ),
          ],
        ),
        Positioned(
          right: 6,
          bottom: 6,
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.22),
              ),
            ),
            child: Icon(
              Icons.queue_music_rounded,
              color: Colors.white,
              size: size >= 100 ? 15 : 10,
            ),
          ),
        ),
      ],
    );
  }

  Widget _tile(SongArtworkRef? ref, int index) {
    if (ref == null) {
      return _BespokeStatsDefaultCover(
        kind: StatsCoverKind.playlist,
        label: '$label#$index',
        size: size / 2,
        compact: true,
      );
    }
    return _ArtworkWithStatsFallback(
      artworkRef: ref,
      kind: StatsCoverKind.playlist,
      label: '$label#$index',
      size: size / 2,
    );
  }
}

class _BespokeStatsDefaultCover extends StatelessWidget {
  final StatsCoverKind kind;
  final String label;
  final double size;
  final bool compact;

  const _BespokeStatsDefaultCover({
    required this.kind,
    required this.label,
    required this.size,
    this.compact = false,
  });

  static const List<List<Color>> _palettes = [
    [Color(0xFF0EA5E9), Color(0xFF1E3A8A)],
    [Color(0xFFEC4899), Color(0xFF6D28D9)],
    [Color(0xFF14B8A6), Color(0xFF0F172A)],
    [Color(0xFFF59E0B), Color(0xFFBE123C)],
    [Color(0xFF6366F1), Color(0xFF06B6D4)],
    [Color(0xFF8B5CF6), Color(0xFF1D4ED8)],
  ];

  @override
  Widget build(BuildContext context) {
    final seed = label.trim().isEmpty ? kind.index : label.trim().hashCode.abs();
    final palette = _palettes[(seed + kind.index) % _palettes.length];
    final initial = label.trim().isEmpty
        ? 'R'
        : label.trim().characters.first.toUpperCase();

    final iconData = switch (kind) {
      StatsCoverKind.song => Icons.music_note_rounded,
      StatsCoverKind.artist => Icons.mic_external_on_rounded,
      StatsCoverKind.album => Icons.album_rounded,
      StatsCoverKind.playlist => Icons.queue_music_rounded,
    };

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: palette,
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(
            painter: _StatsCoverMotifPainter(kind: kind),
          ),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: EdgeInsets.all(size * (compact ? 0.14 : 0.16)),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.16),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.35),
                      width: 1.2,
                    ),
                  ),
                  child: Icon(
                    iconData,
                    color: Colors.white,
                    size: size * (compact ? 0.28 : 0.27),
                  ),
                ),
                if (!compact && size >= 76) ...[
                  SizedBox(height: size * 0.06),
                  Text(
                    initial,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.9),
                      fontSize: size * 0.15,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (!compact && size >= 110)
            Positioned(
              left: 10,
              bottom: 8,
              child: Text(
                switch (kind) {
                  StatsCoverKind.song => 'TRACK',
                  StatsCoverKind.artist => 'ARTIST',
                  StatsCoverKind.album => 'ALBUM',
                  StatsCoverKind.playlist => 'MIX',
                },
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.72),
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.4,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _StatsCoverMotifPainter extends CustomPainter {
  final StatsCoverKind kind;

  const _StatsCoverMotifPainter({required this.kind});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.10)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;

    final center = Offset(size.width * 0.5, size.height * 0.5);
    switch (kind) {
      case StatsCoverKind.song:
        canvas.drawCircle(center, size.width * 0.44, paint);
        canvas.drawCircle(center, size.width * 0.32, paint);
        break;
      case StatsCoverKind.artist:
        canvas.drawCircle(
          Offset(size.width * 0.18, size.height * 0.2),
          size.width * 0.26,
          paint,
        );
        canvas.drawCircle(
          Offset(size.width * 0.84, size.height * 0.82),
          size.width * 0.34,
          paint,
        );
        break;
      case StatsCoverKind.album:
        final rect = Rect.fromCenter(
          center: center,
          width: size.width * 0.78,
          height: size.height * 0.78,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, Radius.circular(size.width * 0.12)),
          paint,
        );
        break;
      case StatsCoverKind.playlist:
        for (int i = 1; i <= 3; i++) {
          final y = size.height * (0.22 * i);
          canvas.drawLine(
            Offset(size.width * 0.1, y),
            Offset(size.width * 0.9, y),
            paint,
          );
        }
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _StatsCoverMotifPainter oldDelegate) =>
      oldDelegate.kind != kind;
}
