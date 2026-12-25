import 'dart:io';
import 'package:flutter/material.dart';
import 'package:reumenka/data/repositories/entity_cover_repository.dart';

class EntityArtworkThumbnail extends StatelessWidget {
  final EntityCoverType type;
  final String entityKey;
  final double size;
  final BorderRadius borderRadius;
  final WidgetBuilder fallbackBuilder;

  const EntityArtworkThumbnail({
    super.key,
    required this.type,
    required this.entityKey,
    required this.size,
    required this.borderRadius,
    required this.fallbackBuilder,
  });

  @override
  Widget build(BuildContext context) {
    final repo = EntityCoverRepository.instance;
    return ValueListenableBuilder<int>(
      valueListenable: repo.coverRevision,
      builder: (context, _, _) {
        final syncPath = repo.getCachedCoverPathSync(type, entityKey);
        if (syncPath != null) {
          return _buildFileImage(syncPath);
        }

        return FutureBuilder<String?>(
          future: repo.getCoverPath(type, entityKey),
          builder: (context, snapshot) {
            final path = snapshot.data;
            if (path != null && path.isNotEmpty) {
              return _buildFileImage(path);
            }
            return fallbackBuilder(context);
          },
        );
      },
    );
  }

  Widget _buildFileImage(String path) {
    final decodePx = (size * 3).round().clamp(120, 900);
    return ClipRRect(
      borderRadius: borderRadius,
      child: Image.file(
        File(path),
        width: size,
        height: size,
        fit: BoxFit.cover,
        cacheWidth: decodePx,
        cacheHeight: decodePx,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => Builder(builder: fallbackBuilder),
      ),
    );
  }
}
