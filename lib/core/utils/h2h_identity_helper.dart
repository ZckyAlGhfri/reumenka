import 'package:reumenka/data/models/song_model.dart';

class H2HIdentityHelper {
  static final List<RegExp> _h2hRegexes = [
    RegExp(r'\bhearts\s*2\s*hearts\b', caseSensitive: false),
    RegExp(r'\bh2h\b', caseSensitive: false),
    RegExp(r'\bcarmen\b', caseSensitive: false),
    RegExp(r'\bjiwoo\b', caseSensitive: false),
    RegExp(r'\bstella\b', caseSensitive: false),
    RegExp(r'\byuha\b', caseSensitive: false),
    RegExp(r'\ba-?na\b', caseSensitive: false),
    RegExp(r'\bjuun\b', caseSensitive: false),
    RegExp(r'\bian\b', caseSensitive: false),
    RegExp(r'\bye-?on\b', caseSensitive: false),
    RegExp(r'\byeon\b', caseSensitive: false),
  ];

  static bool matchesText(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return false;
    return _h2hRegexes.any((regex) => regex.hasMatch(trimmed));
  }

  static bool isH2HSong(SongModel song) {
    return matchesText(song.artist) || matchesText(song.album);
  }
}
