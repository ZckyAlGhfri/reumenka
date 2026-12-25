import 'package:flutter/material.dart';
import 'package:reumenka/core/theme/app_theme.dart';
import 'package:reumenka/data/models/song_model.dart';
import 'package:reumenka/data/repositories/lyric_skip_repository.dart';
import 'package:reumenka/services/lrc_service.dart';

class LyricQuoteSelectorResult {
  final List<int> selectedIndices;
  final Map<int, bool> updatedOverrides;

  const LyricQuoteSelectorResult({
    required this.selectedIndices,
    required this.updatedOverrides,
  });
}

class LyricQuoteSelectorScreen extends StatefulWidget {
  final SongModel song;
  final List<LyricLine> lyrics;
  final List<int> initialSelectedIndices;
  final Map<int, bool> initialSkipOverrides;
  final int maxLines;

  const LyricQuoteSelectorScreen({
    super.key,
    required this.song,
    required this.lyrics,
    required this.initialSelectedIndices,
    required this.initialSkipOverrides,
    this.maxLines = 8,
  });

  static final RegExp _symbolOnlyRegex = RegExp(r'^[\p{P}\p{S}\s]+$', unicode: true);
  static final RegExp _bracketHeaderRegex = RegExp(r'^\[[^\]]+\]$');
  static final RegExp _creditLabelRegex = RegExp(r'^[A-Za-z][A-Za-z0-9._-]{0,14}(?:\s+[A-Za-z0-9._-]{1,12}){0,2}:\s+\S+');

  static bool isDefaultNonLyric(String rawText) {
    final t = rawText.trim();
    if (t.isEmpty) return true;
    if (_symbolOnlyRegex.hasMatch(t)) return true;
    if (_bracketHeaderRegex.hasMatch(t)) return true;
    if (_creditLabelRegex.hasMatch(t)) return true;
    return false;
  }

  @override
  State<LyricQuoteSelectorScreen> createState() => _LyricQuoteSelectorScreenState();
}

class _LyricQuoteSelectorScreenState extends State<LyricQuoteSelectorScreen> {
  late ScrollController _scrollController;
  late List<int> _selectedIndices;
  late Map<int, bool> _skipOverrides;

  @override
  void initState() {
    super.initState();
    _selectedIndices = List<int>.from(widget.initialSelectedIndices);
    _skipOverrides = Map<int, bool>.from(widget.initialSkipOverrides);

    // Estimasi posisi awal scroll ke baris yang sudah terpilih agar langsung nyaman
    final firstIdx = _selectedIndices.isNotEmpty ? _selectedIndices.first : 0;
    final initialOffset = (firstIdx > 2 ? (firstIdx - 2) * 56.0 : 0.0);
    _scrollController = ScrollController(initialScrollOffset: initialOffset);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  bool _isLineSkipped(int index) {
    if (index < 0 || index >= widget.lyrics.length) return true;
    if (_skipOverrides.containsKey(index)) {
      return _skipOverrides[index]!;
    }
    return LyricQuoteSelectorScreen.isDefaultNonLyric(widget.lyrics[index].text);
  }

  int? _findAdjacentNonSkippedBefore(int index) {
    for (int i = index - 1; i >= 0; i--) {
      if (!_isLineSkipped(i)) return i;
    }
    return null;
  }

  int? _findAdjacentNonSkippedAfter(int index) {
    for (int i = index + 1; i < widget.lyrics.length; i++) {
      if (!_isLineSkipped(i)) return i;
    }
    return null;
  }

  List<int> _collectValidRange(int start, int end) {
    final low = start < end ? start : end;
    final high = start > end ? start : end;
    final result = <int>[];
    for (int i = low; i <= high; i++) {
      if (!_isLineSkipped(i)) {
        result.add(i);
      }
    }
    return result;
  }

  void _showLimitSnackBar(String message) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(milliseconds: 1600),
        backgroundColor: AppTheme.surfaceLightDark,
        behavior: SnackBarBehavior.floating,
        content: Text(message, style: const TextStyle(color: Colors.white, fontSize: 12.5)),
      ),
    );
  }

  void _handleLineTap(int index) {
    if (_isLineSkipped(index)) {
      _showLimitSnackBar('Baris ini ditandai Non-Lirik. Ketuk tombol di kanan untuk mengaktifkannya.');
      return;
    }

    setState(() {
      if (_selectedIndices.isEmpty) {
        _selectedIndices = [index];
        return;
      }

      if (_selectedIndices.contains(index)) {
        if (_selectedIndices.length == 1) {
          _selectedIndices = [];
        } else if (index == _selectedIndices.first) {
          _selectedIndices.removeAt(0);
        } else if (index == _selectedIndices.last) {
          _selectedIndices.removeLast();
        } else {
          // Ketuk bagian tengah blok: potong sampai baris yang diketuk
          final cutPos = _selectedIndices.indexOf(index);
          _selectedIndices = _selectedIndices.sublist(0, cutPos + 1);
        }
        return;
      }

      final first = _selectedIndices.first;
      final last = _selectedIndices.last;
      final candidateRange = _collectValidRange(
        index < first ? index : first,
        index > last ? index : last,
      );

      if (candidateRange.length <= widget.maxLines) {
        _selectedIndices = candidateRange;
      } else {
        // Jika tepat mencoba memperluas blok yang sudah penuh, beri peringatan
        final isImmediateBefore = _findAdjacentNonSkippedBefore(first) == index;
        final isImmediateAfter = _findAdjacentNonSkippedAfter(last) == index;
        if (isImmediateBefore || isImmediateAfter) {
          _showLimitSnackBar('Maksimal ${widget.maxLines} baris dapat dipilih.');
        } else {
          // Melompat ke bait lain: mulai pilihan baru dari baris ini
          _selectedIndices = [index];
        }
      }
    });
  }

  Future<void> _toggleSkipLine(int index) async {
    final newSkipped = !_isLineSkipped(index);

    setState(() {
      _skipOverrides[index] = newSkipped;
      if (newSkipped) {
        _selectedIndices.remove(index);
      }
    });

    await LyricSkipRepository.instance.setSkipOverride(
      song: widget.song,
      lineIndex: index,
      lineText: widget.lyrics[index].text,
      isSkipped: newSkipped,
    );
  }

  @override
  Widget build(BuildContext context) {
    final selectedSet = _selectedIndices.toSet();
    final canExtendMore = _selectedIndices.isNotEmpty && _selectedIndices.length < widget.maxLines;
    final hintBefore = canExtendMore ? _findAdjacentNonSkippedBefore(_selectedIndices.first) : null;
    final hintAfter = canExtendMore ? _findAdjacentNonSkippedAfter(_selectedIndices.last) : null;

    return Scaffold(
      backgroundColor: AppTheme.bgDark,
      appBar: AppBar(
        backgroundColor: AppTheme.bgDark,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        centerTitle: true,
        title: Column(
          children: [
            const Text(
              'Pilih Lirik',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
            ),
            const SizedBox(height: 2),
            Text(
              '${_selectedIndices.length} baris dipilih - Maks ${widget.maxLines} baris',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: _selectedIndices.length >= widget.maxLines ? AppTheme.accentCyan : Colors.white54,
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              itemCount: widget.lyrics.length,
              itemBuilder: (context, index) {
                final line = widget.lyrics[index];
                final isSkipped = _isLineSkipped(index);
                final isSelected = !isSkipped && selectedSet.contains(index);
                final isAdjacentHint = !isSkipped && (index == hintBefore || index == hintAfter);

                Color cardBg;
                Color textColor;
                if (isSelected) {
                  cardBg = Colors.white;
                  textColor = Colors.black87;
                } else if (isAdjacentHint) {
                  cardBg = Colors.white.withAlpha(32);
                  textColor = Colors.white70;
                } else if (isSkipped) {
                  cardBg = Colors.white.withAlpha(10);
                  textColor = Colors.white24;
                } else {
                  cardBg = Colors.transparent;
                  textColor = Colors.white70;
                }

                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3.5),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    curve: Curves.easeOutCubic,
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => _handleLineTap(index),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                              child: Text(
                                line.text.trim().isEmpty ? '♪' : line.text,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                                  fontStyle: isSkipped ? FontStyle.italic : FontStyle.normal,
                                  height: 1.35,
                                  color: textColor,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => _toggleSkipLine(index),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                              decoration: BoxDecoration(
                                color: isSkipped
                                    ? Colors.amber.withAlpha(30)
                                    : (isSelected ? Colors.black.withAlpha(18) : Colors.white.withAlpha(10)),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: isSkipped
                                      ? Colors.amber.withAlpha(120)
                                      : (isSelected ? Colors.black12 : Colors.white10),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    isSkipped ? Icons.undo_rounded : Icons.visibility_off_outlined,
                                    size: 13,
                                    color: isSkipped
                                        ? Colors.amberAccent
                                        : (isSelected ? Colors.black45 : Colors.white30),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    isSkipped ? 'Non-Lirik' : 'Skip',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: isSkipped ? FontWeight.bold : FontWeight.w500,
                                      color: isSkipped
                                          ? Colors.amberAccent
                                          : (isSelected ? Colors.black54 : Colors.white30),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          // TOMBOL LANJUTKAN DI BAWAH ALA SPOTIFY
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 10, 24, 16),
              child: SizedBox(
                width: 190,
                child: FilledButton(
                  onPressed: _selectedIndices.isEmpty
                      ? null
                      : () {
                          Navigator.pop(
                            context,
                            LyricQuoteSelectorResult(
                              selectedIndices: _selectedIndices,
                              updatedOverrides: _skipOverrides,
                            ),
                          );
                        },
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.black,
                    disabledBackgroundColor: Colors.white12,
                    disabledForegroundColor: Colors.white38,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
                  ),
                  child: const Text(
                    'Lanjutkan',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
