import 'package:reumenka/data/repositories/song_hook_repository.dart';
import 'package:reumenka/services/lrc_service.dart';

enum AudioHookTier {
  manualAnchor,
  lrcChorusDetection,
  heuristic35Percent,
}

class ResolvedAudioHook {
  final Duration startPosition;
  final AudioHookTier tier;

  const ResolvedAudioHook({
    required this.startPosition,
    required this.tier,
  });
}

class AudioHookResolver {
  static final RegExp _normalizeRegex = RegExp(r'[^a-z0-9\s]');

  /// Tri-Tier Audio Hook Detection:
  /// 1. Manual Anchor (song_hooks table)
  /// 2. Repeated lyric line detection from local .lrc
  /// 3. Heuristic fallback at 35% of song duration
  static Future<ResolvedAudioHook> resolveHook({
    required int songId,
    required String filePath,
    required int durationMs,
  }) async {
    final safeDurationMs = durationMs > 0 ? durationMs : 180000;
    final maxAllowedMs = (safeDurationMs * 0.85).round();

    // Tier 1: Manual Anchor
    final manualMs = await SongHookRepository.instance.getManualReffStartMs(songId);
    if (manualMs != null && manualMs >= 0 && manualMs < maxAllowedMs) {
      return ResolvedAudioHook(
        startPosition: Duration(milliseconds: manualMs),
        tier: AudioHookTier.manualAnchor,
      );
    }

    // Tier 2: LRC Repeated Chorus Line Detection
    if (filePath.isNotEmpty) {
      final lines = await LrcService.instance.loadLyricsForSong(filePath);
      final detected = detectChorusTimestampFromLrc(lines, durationMs: safeDurationMs);
      if (detected != null) {
        return ResolvedAudioHook(
          startPosition: detected,
          tier: AudioHookTier.lrcChorusDetection,
        );
      }
    }

    // Tier 3: Heuristic fallback (35% of duration)
    final fallbackMs = (safeDurationMs * 0.35).round().clamp(0, maxAllowedMs);
    return ResolvedAudioHook(
      startPosition: Duration(milliseconds: fallbackMs),
      tier: AudioHookTier.heuristic35Percent,
    );
  }

  static Duration? detectChorusTimestampFromLrc(
    List<LyricLine> lines, {
    int? durationMs,
  }) {
    if (lines.length < 4) return null;

    final normalizedOccurrences = <String, List<Duration>>{};
    for (final line in lines) {
      final norm = _normalizeLine(line.text);
      if (norm.length < 6) continue;
      if (_isNonChorusMarker(norm)) continue;
      normalizedOccurrences.putIfAbsent(norm, () => []).add(line.timestamp);
    }

    Duration? earliestChorusStart;
    for (final timestamps in normalizedOccurrences.values) {
      if (timestamps.length < 2) continue;
      // Verify the repetition happens at least 20 seconds apart (true chorus, not immediate ad-lib echo)
      final spanMs = timestamps.last.inMilliseconds - timestamps.first.inMilliseconds;
      if (spanMs < 20000) continue;

      final candidate = timestamps.first;
      if (durationMs != null && durationMs > 0) {
        if (candidate.inMilliseconds > (durationMs * 0.85)) continue;
      }
      if (earliestChorusStart == null || candidate < earliestChorusStart) {
        earliestChorusStart = candidate;
      }
    }
    return earliestChorusStart;
  }

  static String _normalizeLine(String raw) {
    return raw
        .toLowerCase()
        .replaceAll(_normalizeRegex, ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static bool _isNonChorusMarker(String norm) {
    return norm == '...' ||
        norm.startsWith('lrc ') ||
        norm.startsWith('lyric ') ||
        norm == 'intro' ||
        norm == 'outro' ||
        norm == 'instrumental';
  }
}
