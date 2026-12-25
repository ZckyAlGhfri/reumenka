import 'dart:io';
import 'package:path/path.dart' as p;

class LyricLine {
  final Duration timestamp;
  final String text;

  const LyricLine({required this.timestamp, required this.text});
}

class LrcService {
  LrcService._internal();
  static final LrcService instance = LrcService._internal();

  // FOLDER UTAMA & FOLDER CADANGAN LIRIK
  static const String dedicatedLyricsDir = '/storage/emulated/0/Music/Reumenka/Lyrics';
  static const String legacyDownloadSrcDir = '/storage/emulated/0/Download/src';

  /// Memastikan folder resmi lirik sudah dibuat
  Directory getOrCreateDedicatedFolder() {
    final dir = Directory(dedicatedLyricsDir);
    if (!dir.existsSync()) {
      dir.createSync(recursive: true);
    }
    return dir;
  }

  /// Mencari file .lrc secara pintar berdasarkan prioritas lokasi
  File? findLocalLrcFile(String audioFilePath) {
    if (audioFilePath.isEmpty) return null;

    final songBaseName = p.basenameWithoutExtension(audioFilePath);

    // 1. Prioritas 1: Di folder yang sama dengan file audio
    final sameFolderLrc = p.setExtension(audioFilePath, '.lrc');
    if (File(sameFolderLrc).existsSync()) {
      return File(sameFolderLrc);
    }

    // 2. Prioritas 2: Di folder resmi /Music/Reumenka/Lyrics/
    final dedicatedLrc = p.join(dedicatedLyricsDir, '$songBaseName.lrc');
    if (File(dedicatedLrc).existsSync()) {
      return File(dedicatedLrc);
    }

    // 3. Prioritas 3: Di folder rekap lama /Download/src/
    final legacyLrc = p.join(legacyDownloadSrcDir, '$songBaseName.lrc');
    if (File(legacyLrc).existsSync()) {
      return File(legacyLrc);
    }

    return null;
  }

  /// Membaca dan mengurai lirik lagu
  Future<List<LyricLine>> loadLyricsForSong(String audioFilePath) async {
    final file = findLocalLrcFile(audioFilePath);
    if (file == null) return [];

    try {
      final content = await file.readAsString();
      return parseLrcString(content);
    } catch (_) {
      return [];
    }
  }

  /// Mengambil semua file .lrc yang tersedia di folder khusus & folder rekap lama
  List<File> getAvailableLrcFiles() {
    final List<File> files = [];

    // Folder Resmi
    final dedicated = Directory(dedicatedLyricsDir);
    if (dedicated.existsSync()) {
      files.addAll(
        dedicated.listSync().whereType<File>().where((f) => p.extension(f.path).toLowerCase() == '.lrc'),
      );
    }

    // Folder Download/src
    final legacy = Directory(legacyDownloadSrcDir);
    if (legacy.existsSync()) {
      files.addAll(
        legacy.listSync().whereType<File>().where((f) => p.extension(f.path).toLowerCase() == '.lrc'),
      );
    }

    return files;
  }

  /// Mengurai string format .lrc standar [mm:ss.xx] teks
  List<LyricLine> parseLrcString(String lrcContent) {
    final List<LyricLine> lines = [];
    final rawLines = lrcContent.split('\n');
    final timeRegex = RegExp(r'\[(\d{2}):(\d{2})(?:\.(\d{2,3}))?\]');

    for (final raw in rawLines) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) continue;

      final matches = timeRegex.allMatches(trimmed);
      if (matches.isEmpty) continue;

      final text = trimmed.replaceAll(timeRegex, '').trim();

      for (final match in matches) {
        final minutes = int.parse(match.group(1)!);
        final seconds = int.parse(match.group(2)!);
        final millisStr = match.group(3);

        int millis = 0;
        if (millisStr != null) {
          millis = millisStr.length == 2 ? int.parse(millisStr) * 10 : int.parse(millisStr);
        }

        final duration = Duration(
          minutes: minutes,
          seconds: seconds,
          milliseconds: millis,
        );

        lines.add(LyricLine(timestamp: duration, text: text));
      }
    }

    lines.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    return lines;
  }

  /// Format durasi ke teks tag stempel waktu standar [mm:ss.xxx]
  String formatTimestampToLrcTag(Duration duration) {
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    final millis = duration.inMilliseconds.remainder(1000).toString().padLeft(3, '0');
    return '[$minutes:$seconds.$millis]';
  }

  /// Menyimpan daftar lirik ke file .lrc fisik di penyimpanan HP
  Future<bool> saveLrcFile({
    required String audioFilePath,
    required List<LyricLine> lines,
  }) async {
    try {
      final buffer = StringBuffer();
      for (final line in lines) {
        final tag = formatTimestampToLrcTag(line.timestamp);
        buffer.writeln('$tag ${line.text.trim()}');
      }

      final lrcContent = buffer.toString();

      // 1. Simpan di folder yang sama dengan file audio
      if (audioFilePath.isNotEmpty) {
        final sameFolderLrcPath = p.setExtension(audioFilePath, '.lrc');
        final sameFolderFile = File(sameFolderLrcPath);
        await sameFolderFile.writeAsString(lrcContent);
      }

      // 2. Salin juga ke folder resmi /Music/Reumenka/Lyrics/
      final songBaseName = p.basenameWithoutExtension(audioFilePath);
      final dedicatedDir = getOrCreateDedicatedFolder();
      final dedicatedFilePath = p.join(dedicatedDir.path, '$songBaseName.lrc');
      final dedicatedFile = File(dedicatedFilePath);
      await dedicatedFile.writeAsString(lrcContent);

      return true;
    } catch (_) {
      return false;
    }
  }
}