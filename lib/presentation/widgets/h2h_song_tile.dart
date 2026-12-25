import 'package:flutter/material.dart';
import 'package:reumenka/core/theme/app_theme.dart';
import 'package:reumenka/core/utils/h2h_identity_helper.dart';
import 'package:reumenka/data/models/song_model.dart';
import 'package:reumenka/presentation/widgets/h2h_emblem.dart';
import 'package:reumenka/presentation/widgets/song_artwork_thumbnail.dart';

class H2HSongTile extends StatelessWidget {
  final SongModel song;
  final bool isPlaying;
  final VoidCallback onTap;
  final VoidCallback onOptionsTap;
  final String durationText;

  const H2HSongTile({
    super.key,
    required this.song,
    required this.isPlaying,
    required this.onTap,
    required this.onOptionsTap,
    required this.durationText,
  });

  static bool isH2H(SongModel s) => H2HIdentityHelper.isH2HSong(s);

  @override
  Widget build(BuildContext context) {
    final isSpecial = isH2H(song);

    return Container(
      margin: isSpecial ? const EdgeInsets.symmetric(horizontal: 14, vertical: 3) : EdgeInsets.zero,
      decoration: isSpecial
          ? BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF14244A), Color(0xFF0F1626)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppTheme.accentCyan.withAlpha(115),
                width: 1.1,
              ),
            )
          : null,
      child: ListTile(
        contentPadding: EdgeInsets.only(
          left: isSpecial ? 12 : 20,
          right: isSpecial ? 12 : 32,
          top: 2,
          bottom: 2,
        ),
        leading: Stack(
          alignment: Alignment.bottomRight,
          children: [
            SongArtworkThumbnail(
              mediaStoreId: song.mediaStoreId,
              filePath: song.filePath,
              dateModified: song.dateModified,
              size: 48,
              borderRadius: 10,
              fallbackColor: isPlaying ? AppTheme.accentCyan : Colors.white38,
            ),
            if (isSpecial)
              Container(
                padding: const EdgeInsets.all(2),
                decoration: const BoxDecoration(
                  color: AppTheme.surfaceDark,
                  shape: BoxShape.circle,
                ),
                child: CustomPaint(
                  size: const Size(14, 14),
                  painter: H2HEmblemPainter(strokeColor: AppTheme.accentCyan, strokeWidth: 1.2),
                ),
              ),
          ],
        ),
        title: Row(
          children: [
            Flexible(
              child: Text(
                song.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: isPlaying ? AppTheme.accentCyan : Colors.white,
                ),
              ),
            ),
            if (isSpecial) ...[
              const SizedBox(width: 6),
              const Icon(Icons.verified_rounded, size: 14, color: AppTheme.accentCyan),
            ],
          ],
        ),
        subtitle: Text(
          '${song.artist} • $durationText',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 13,
            color: isPlaying ? Colors.white70 : (isSpecial ? AppTheme.accentCyan.withAlpha(200) : Colors.white54),
          ),
        ),
        trailing: IconButton(
          icon: const Icon(Icons.more_vert_rounded, color: Colors.white38, size: 20),
          onPressed: onOptionsTap,
        ),
        onTap: onTap,
      ),
    );
  }
}
