import 'dart:async';
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:reumenka/core/theme/app_theme.dart';
import 'package:reumenka/data/models/song_model.dart';
import 'package:reumenka/data/repositories/song_hook_repository.dart';
import 'package:reumenka/main.dart';
import 'package:reumenka/services/lrc_service.dart';

class LyricDraftItem {
  Duration? timestamp;
  String text;

  LyricDraftItem({this.timestamp, required this.text});
}

class LrcStudioScreen extends StatefulWidget {
  final SongModel song;
  final VoidCallback onSaved;

  const LrcStudioScreen({
    super.key,
    required this.song,
    required this.onSaved,
  });

  @override
  State<LrcStudioScreen> createState() => _LrcStudioScreenState();
}

class _LrcStudioScreenState extends State<LrcStudioScreen> {
  final ScrollController _scrollController = ScrollController();
  List<LyricDraftItem> _draftLines = [];
  List<GlobalKey> _itemKeys = [];
  int _focusedIndex = 0;
  bool _isLoading = true;
  double _playbackSpeed = 1.0;

  @override
  void initState() {
    super.initState();
    _loadInitialLrcData();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    audioHandler.player.setSpeed(1.0);
    super.dispose();
  }

  void _rebuildKeys() {
    _itemKeys = List.generate(_draftLines.length, (_) => GlobalKey());
  }

  Future<void> _loadInitialLrcData() async {
    setState(() => _isLoading = true);

    final existingLines = await LrcService.instance.loadLyricsForSong(widget.song.filePath);

    if (existingLines.isNotEmpty) {
      _draftLines = existingLines.map((e) {
        return LyricDraftItem(timestamp: e.timestamp, text: e.text);
      }).toList();
    }

    _rebuildKeys();
    setState(() => _isLoading = false);

    if (_draftLines.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _showRawTextInputDialog();
      });
    }
  }

  Future<void> _showRawTextInputDialog() async {
    final textController = TextEditingController();

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceDark,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Colors.white12),
        ),
        title: const Text('Tempel Teks Lirik', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Tempelkan teks lirik lagu di bawah ini. Setiap baris kalimat akan otomatis dipisahkan.',
                style: TextStyle(fontSize: 12, color: Colors.white54),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: textController,
                autofocus: true,
                maxLines: 8,
                style: const TextStyle(color: Colors.white, fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'Tempel teks lirik di sini...',
                  hintStyle: const TextStyle(color: Colors.white30),
                  filled: true,
                  fillColor: AppTheme.surfaceLightDark,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal', style: TextStyle(color: Colors.white60)),
          ),
          FilledButton(
            onPressed: () {
              final raw = textController.text.trim();
              if (raw.isNotEmpty) {
                final split = raw.split('\n');
                setState(() {
                  _draftLines = split
                      .map((line) => line.trim())
                      .where((line) => line.isNotEmpty)
                      .map((line) => LyricDraftItem(text: line))
                      .toList();
                  _rebuildKeys();
                  _focusedIndex = 0;
                });
                Navigator.pop(ctx);
              }
            },
            style: FilledButton.styleFrom(backgroundColor: AppTheme.primaryBlue),
            child: const Text('Mulai Sinkronkan'),
          ),
        ],
      ),
    );
  }

  /// AKSI UTAMA TOMBOL MARK DENGAN AUTO-SCROLL PRESISI
  void _handleMarkCurrentLine() {
    if (_draftLines.isEmpty || _focusedIndex >= _draftLines.length) return;

    HapticFeedback.lightImpact();
    final currentPos = audioHandler.player.position;

    setState(() {
      _draftLines[_focusedIndex].timestamp = currentPos;
      if (_focusedIndex + 1 < _draftLines.length) {
        _focusedIndex++;
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToLine(_focusedIndex);
    });
  }

  /// AUTO-SCROLL HALUS & PRESISI TANPA DRIFT (MENGUKUR TINGGI FISIK WIDGET)
  void _scrollToLine(int index) {
    if (index < 0 || index >= _itemKeys.length) return;

    final keyContext = _itemKeys[index].currentContext;
    if (keyContext != null) {
      Scrollable.ensureVisible(
        keyContext,
        alignment: 0.38, // Menempatkan baris fokus sedikit di atas tengah agar pandangan mata leluasa
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _adjustTimestamp(int index, int deltaMillis) {
    final current = _draftLines[index].timestamp;
    if (current == null) return;

    final newMillis = (current.inMilliseconds + deltaMillis).clamp(0, 3600000);
    setState(() {
      _draftLines[index].timestamp = Duration(milliseconds: newMillis);
    });
  }

  Future<void> _editLineText(int index) async {
    final controller = TextEditingController(text: _draftLines[index].text);

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceDark,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Koreksi Teks Baris', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            filled: true,
            fillColor: AppTheme.surfaceLightDark,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal', style: TextStyle(color: Colors.white60))),
          FilledButton(
            onPressed: () {
              final newText = controller.text.trim();
              if (newText.isNotEmpty) {
                setState(() => _draftLines[index].text = newText);
                Navigator.pop(ctx);
              }
            },
            style: FilledButton.styleFrom(backgroundColor: AppTheme.primaryBlue),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }

  Future<void> _showInsertLineDialog(int anchorIndex) async {
    final controller = TextEditingController();
    final anchorText = _draftLines[anchorIndex].text;

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceDark,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Colors.white12),
        ),
        title: const Text('Sisipkan Baris Lirik', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Acuan: "$anchorText"',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11.5, color: AppTheme.accentCyan),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: controller,
              autofocus: true,
              maxLines: 2,
              style: const TextStyle(color: Colors.white, fontSize: 14),
              decoration: InputDecoration(
                hintText: 'Ketik teks baris lirik baru...',
                hintStyle: const TextStyle(color: Colors.white30),
                filled: true,
                fillColor: AppTheme.surfaceLightDark,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      final text = controller.text.trim();
                      if (text.isEmpty) return;
                      Navigator.pop(ctx);
                      _insertLineAt(anchorIndex, text);
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.accentCyan,
                      side: const BorderSide(color: AppTheme.accentCyan),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.arrow_upward_rounded, size: 16),
                    label: const Text('Ke Atas', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () {
                      final text = controller.text.trim();
                      if (text.isEmpty) return;
                      Navigator.pop(ctx);
                      _insertLineAt(anchorIndex + 1, text);
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.primaryBlue,
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.arrow_downward_rounded, size: 16),
                    label: const Text('Ke Bawah', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal', style: TextStyle(color: Colors.white60)),
          ),
        ],
      ),
    );
  }

  void _insertLineAt(int insertIndex, String text) {
    final safeIndex = insertIndex.clamp(0, _draftLines.length);
    setState(() {
      _draftLines.insert(safeIndex, LyricDraftItem(text: text));
      _rebuildKeys();
      _focusedIndex = safeIndex;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToLine(safeIndex);
    });
  }

  Future<void> _handleDeleteLine(int index) async {
    if (index < 0 || index >= _draftLines.length) return;
    final item = _draftLines[index];

    if (item.timestamp != null) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppTheme.surfaceDark,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: Colors.white12),
          ),
          title: const Text('Hapus Baris Lirik?', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          content: Text(
            'Baris "${item.text}" sudah memiliki waktu [${_formatDisplayTimestamp(item.timestamp)}]. Yakin ingin menghapusnya?',
            style: const TextStyle(fontSize: 13, color: Colors.white70),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal', style: TextStyle(color: Colors.white60)),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
              child: const Text('Hapus'),
            ),
          ],
        ),
      );
      if (confirm != true || !mounted) return;
    }

    final removedItem = _draftLines[index];
    setState(() {
      _draftLines.removeAt(index);
      _rebuildKeys();
      if (_draftLines.isEmpty) {
        _focusedIndex = 0;
      } else if (_focusedIndex >= _draftLines.length) {
        _focusedIndex = _draftLines.length - 1;
      } else if (_focusedIndex > index) {
        _focusedIndex--;
      }
    });

    if (removedItem.timestamp == null && mounted) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 3),
          backgroundColor: AppTheme.surfaceLightDark,
          behavior: SnackBarBehavior.floating,
          content: const Text('Baris dihapus', style: TextStyle(color: Colors.white)),
          action: SnackBarAction(
            label: 'Urungkan',
            textColor: AppTheme.accentCyan,
            onPressed: () {
              if (!mounted) return;
              final restoreAt = index.clamp(0, _draftLines.length);
              setState(() {
                _draftLines.insert(restoreAt, removedItem);
                _rebuildKeys();
                _focusedIndex = restoreAt;
              });
            },
          ),
        ),
      );
    }
  }

  void _togglePlaybackSpeed() {
    double nextSpeed = 1.0;
    if (_playbackSpeed == 1.0) {
      nextSpeed = 0.75;
    } else if (_playbackSpeed == 0.75) {
      nextSpeed = 0.50;
    } else {
      nextSpeed = 1.0;
    }

    setState(() => _playbackSpeed = nextSpeed);
    audioHandler.player.setSpeed(nextSpeed);
  }

  Future<void> _saveLyricsToFile() async {
    if (_draftLines.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppTheme.surfaceLightDark,
          behavior: SnackBarBehavior.floating,
          content: Text('Belum ada baris lirik untuk disimpan.', style: TextStyle(color: Colors.white)),
        ),
      );
      return;
    }

    // WAJIB: Semua baris harus sudah memiliki penanda waktu (MARK)
    final unmarkedIndex = _draftLines.indexWhere((l) => l.timestamp == null);
    if (unmarkedIndex != -1) {
      final unmarkedCount = _draftLines.where((l) => l.timestamp == null).length;
      setState(() => _focusedIndex = unmarkedIndex);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToLine(unmarkedIndex);
      });

      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 4),
          backgroundColor: Colors.red.shade900,
          behavior: SnackBarBehavior.floating,
          content: Text(
            'Masih ada $unmarkedCount baris belum di-MARK. Lengkapi semua waktu baris atau hapus baris yang tidak diperlukan.',
            style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
        ),
      );
      return;
    }

    final List<LyricLine> finalLines = _draftLines.map((e) {
      return LyricLine(timestamp: e.timestamp!, text: e.text);
    }).toList()
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));

    final success = await LrcService.instance.saveLrcFile(
      audioFilePath: widget.song.filePath,
      lines: finalLines,
    );

    if (mounted) {
      if (success) {
        widget.onSaved();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.surfaceLightDark,
            behavior: SnackBarBehavior.floating,
            content: const Text('Lirik berhasil disimpan ke file .lrc fisik!', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        );
        Navigator.pop(context);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.red.shade900,
            content: const Text('Gagal menyimpan file lirik fisik.'),
          ),
        );
      }
    }
  }

  String _formatDisplayTimestamp(Duration? d) {
    if (d == null) return '--:--.---';
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    final ms = d.inMilliseconds.remainder(1000).toString().padLeft(3, '0');
    return '$m:$s.$ms';
  }

  String _formatDurationSimple(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bgDark,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('LRC Studio', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            Text(widget.song.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: AppTheme.accentCyan)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Tempel Teks Baru',
            icon: const Icon(Icons.paste_rounded, size: 22),
            onPressed: _showRawTextInputDialog,
          ),
          TextButton(
            onPressed: _saveLyricsToFile,
            child: const Text('Simpan', style: TextStyle(color: AppTheme.accentCyan, fontWeight: FontWeight.bold, fontSize: 15)),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _draftLines.isEmpty
              ? _buildEmptyState()
              : Column(
                  children: [
                    // DAFTAR BARIS LIRIK SINKRONISASI
                    Expanded(
                      child: ListView.builder(
                        controller: _scrollController,
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        itemCount: _draftLines.length,
                        itemBuilder: (context, index) {
                          final item = _draftLines[index];
                          final isFocused = index == _focusedIndex;
                          final hasTimestamp = item.timestamp != null;

                          return AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            curve: Curves.easeOutCubic,
                            key: _itemKeys.length > index ? _itemKeys[index] : null,
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            decoration: BoxDecoration(
                              color: isFocused
                                  ? AppTheme.primaryBlue.withAlpha(45)
                                  : AppTheme.surfaceLightDark.withAlpha(40),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isFocused ? AppTheme.accentCyan : Colors.white10,
                                width: isFocused ? 1.5 : 1.0,
                              ),
                              boxShadow: isFocused
                                  ? [
                                      BoxShadow(
                                        color: AppTheme.accentCyan.withAlpha(40),
                                        blurRadius: 10,
                                      ),
                                    ]
                                  : null,
                            ),
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                              leading: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    icon: const Icon(Icons.chevron_left_rounded, size: 20, color: Colors.white54),
                                    onPressed: hasTimestamp ? () => _adjustTimestamp(index, -100) : null,
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: hasTimestamp ? AppTheme.surfaceDark : Colors.transparent,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: hasTimestamp ? AppTheme.accentCyan.withAlpha(80) : Colors.white12),
                                    ),
                                    child: Text(
                                      _formatDisplayTimestamp(item.timestamp),
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: hasTimestamp ? AppTheme.accentCyan : Colors.white30,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    icon: const Icon(Icons.chevron_right_rounded, size: 20, color: Colors.white54),
                                    onPressed: hasTimestamp ? () => _adjustTimestamp(index, 100) : null,
                                  ),
                                ],
                              ),
                              title: Text(
                                item.text,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: isFocused ? FontWeight.bold : FontWeight.w500,
                                  color: isFocused ? Colors.white : Colors.white70,
                                ),
                              ),
                              trailing: PopupMenuButton<String>(
                                icon: const Icon(Icons.more_vert_rounded, size: 20, color: Colors.white54),
                                color: AppTheme.surfaceDark,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  side: const BorderSide(color: Colors.white12),
                                ),
                                onSelected: (action) async {
                                  if (action == 'edit') {
                                    _editLineText(index);
                                  } else if (action == 'insert') {
                                    _showInsertLineDialog(index);
                                  } else if (action == 'mark_reff') {
                                    final ts = item.timestamp;
                                    final songId = widget.song.id;
                                    if (ts == null) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                          content: Text('Baris ini belum punya timestamp. Tekan MARK dulu.'),
                                        ),
                                      );
                                      return;
                                    }
                                    if (songId != null) {
                                      await SongHookRepository.instance.setManualReffStartMs(
                                        songId,
                                        ts.inMilliseconds,
                                      );
                                      if (context.mounted) {
                                        final mins = ts.inMinutes.toString().padLeft(2, '0');
                                        final secs = (ts.inSeconds % 60).toString().padLeft(2, '0');
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Text('Awal Reff ditandai di $mins:$secs untuk Reumenka Stats.'),
                                          ),
                                        );
                                      }
                                    }
                                  } else if (action == 'delete') {
                                    _handleDeleteLine(index);
                                  }
                                },
                                itemBuilder: (ctx) => const [
                                  PopupMenuItem(
                                    value: 'edit',
                                    child: Row(
                                      children: [
                                        Icon(Icons.edit_outlined, size: 18, color: Colors.white70),
                                        SizedBox(width: 10),
                                        Text('Edit Teks Baris', style: TextStyle(fontSize: 13.5)),
                                      ],
                                    ),
                                  ),
                                  PopupMenuItem(
                                    value: 'insert',
                                    child: Row(
                                      children: [
                                        Icon(Icons.playlist_add_rounded, size: 19, color: AppTheme.accentCyan),
                                        SizedBox(width: 10),
                                        Text('Insert Lirik', style: TextStyle(fontSize: 13.5)),
                                      ],
                                    ),
                                  ),
                                  PopupMenuItem(
                                    value: 'mark_reff',
                                    child: Row(
                                      children: [
                                        Icon(Icons.graphic_eq_rounded, size: 18, color: Colors.amberAccent),
                                        SizedBox(width: 10),
                                        Text('Tandai Awal Reff', style: TextStyle(fontSize: 13.5)),
                                      ],
                                    ),
                                  ),
                                  PopupMenuItem(
                                    value: 'delete',
                                    child: Row(
                                      children: [
                                        Icon(Icons.delete_outline_rounded, size: 18, color: Colors.redAccent),
                                        SizedBox(width: 10),
                                        Text('Hapus Baris', style: TextStyle(fontSize: 13.5, color: Colors.redAccent)),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              // KETUK BARIS: PINDAH FOKUS & LOMPATKAN DETIK AUDIO JIKA SUDAH BER-MARK!
                              onTap: () {
                                setState(() => _focusedIndex = index);
                                _scrollToLine(index);

                                if (item.timestamp != null) {
                                  // Lompatkan audio ke detik baris tersebut (jika memutar tetap memutar, jika pause tetap pause)
                                  audioHandler.seek(item.timestamp!);
                                }
                              },
                            ),
                          );
                        },
                      ),
                    ),

                    // AREA KONTROL BAWAH DENGAN TOMBOL "MARK"
                    _buildBottomControlPanel(),
                  ],
                ),
    );
  }

  Widget _buildBottomControlPanel() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.surfaceDark,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: const Border(top: BorderSide(color: Colors.white12, width: 0.5)),
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // PREVIEW BARIS YANG SEDANG DISOROT
            if (_draftLines.isNotEmpty && _focusedIndex < _draftLines.length)
              Padding(
                padding: const EdgeInsets.only(bottom: 8.0),
                child: Text(
                  _draftLines[_focusedIndex].text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppTheme.accentCyan),
                ),
              ),

            // SEEKBAR & INDIKATOR WAKTU
            StreamBuilder<Duration>(
              stream: audioHandler.player.positionStream,
              builder: (context, posSnap) {
                final current = posSnap.data ?? Duration.zero;
                final total = audioHandler.player.duration ?? Duration.zero;

                return Column(
                  children: [
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 3,
                        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                        activeTrackColor: AppTheme.primaryBlue,
                        inactiveTrackColor: Colors.white12,
                        thumbColor: AppTheme.accentCyan,
                      ),
                      child: Slider(
                        value: current.inMilliseconds.toDouble().clamp(0.0, total.inMilliseconds.toDouble() > 0 ? total.inMilliseconds.toDouble() : 1.0),
                        max: total.inMilliseconds.toDouble() > 0 ? total.inMilliseconds.toDouble() : 1.0,
                        onChanged: (val) {
                          audioHandler.seek(Duration(milliseconds: val.toInt()));
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(_formatDurationSimple(current), style: const TextStyle(fontSize: 11, color: Colors.white38)),
                          Text(_formatDurationSimple(total), style: const TextStyle(fontSize: 11, color: Colors.white38)),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),

            const SizedBox(height: 10),

            // BARIS TOMBOL PEMUTARAN & TOMBOL "MARK"
            Row(
              children: [
                // TOMBOL KECEPATAN (1.00x / 0.75x / 0.50x)
                InkWell(
                  onTap: _togglePlaybackSpeed,
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceLightDark,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _playbackSpeed != 1.0 ? AppTheme.accentCyan : Colors.white12),
                    ),
                    child: Text(
                      '${_playbackSpeed.toStringAsFixed(2)}x',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: _playbackSpeed != 1.0 ? AppTheme.accentCyan : Colors.white70,
                      ),
                    ),
                  ),
                ),

                const SizedBox(width: 8),

                // LOMPAT -5 DETIK
                IconButton(
                  icon: const Icon(Icons.replay_5_rounded, color: Colors.white70, size: 26),
                  onPressed: () {
                    final newPos = audioHandler.player.position - const Duration(seconds: 5);
                    audioHandler.seek(newPos < Duration.zero ? Duration.zero : newPos);
                  },
                ),

                // PLAY / PAUSE
                StreamBuilder<PlaybackState>(
                  stream: audioHandler.playbackState,
                  builder: (context, snap) {
                    final isPlaying = snap.data?.playing ?? false;
                    return IconButton(
                      icon: Icon(
                        isPlaying ? Icons.pause_circle_filled_rounded : Icons.play_circle_filled_rounded,
                        color: Colors.white,
                        size: 38,
                      ),
                      onPressed: () {
                        if (isPlaying) {
                          audioHandler.pause();
                        } else {
                          audioHandler.play();
                        }
                      },
                    );
                  },
                ),

                // LOMPAT +5 DETIK
                IconButton(
                  icon: const Icon(Icons.forward_5_rounded, color: Colors.white70, size: 26),
                  onPressed: () {
                    final newPos = audioHandler.player.position + const Duration(seconds: 5);
                    audioHandler.seek(newPos);
                  },
                ),

                const SizedBox(width: 8),

                // TOMBOL BESAR "MARK" (RESPONSIF TACTILE)
                Expanded(
                  child: FilledButton(
                    onPressed: _handleMarkCurrentLine,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.primaryBlue,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      elevation: 4,
                    ),
                    child: const Text(
                      'MARK',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.5,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.lyrics_outlined, size: 64, color: Colors.white24),
          const SizedBox(height: 16),
          const Text('Belum Ada Baris Lirik', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _showRawTextInputDialog,
            style: FilledButton.styleFrom(backgroundColor: AppTheme.primaryBlue),
            icon: const Icon(Icons.paste_rounded),
            label: const Text('Tempel Teks Lirik Mentah'),
          ),
        ],
      ),
    );
  }
}