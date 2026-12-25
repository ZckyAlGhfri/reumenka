import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:reumenka/core/theme/app_theme.dart';
import 'package:reumenka/data/models/song_model.dart';
import 'package:reumenka/data/repositories/lyric_skip_repository.dart';
import 'package:reumenka/main.dart';
import 'package:reumenka/presentation/widgets/h2h_emblem.dart';
import 'package:reumenka/presentation/widgets/lyric_quote_selector_screen.dart';
import 'package:reumenka/services/lrc_service.dart';
import 'package:reumenka/services/music_scanner_service.dart';
import 'package:reumenka/services/social_share_service.dart';

enum ThemeStyleType { gradient, ornate }

enum ShareCardTheme {
  // KATEGORI GRADIEN
  sapphire(
    'Sapphire Neon',
    ThemeStyleType.gradient,
    Color(0xFF090E1A),
    Color(0xFF142038),
    AppTheme.accentCyan,
    false,
  ),
  midnight(
    'Midnight Black',
    ThemeStyleType.gradient,
    Color(0xFF000000),
    Color(0xFF0E0E0E),
    Colors.white,
    false,
  ),
  aurora(
    'Aurora Teal',
    ThemeStyleType.gradient,
    Color(0xFF061A19),
    Color(0xFF0C2B27),
    Color(0xFF00E676),
    false,
  ),
  sunset(
    'Sunset Velvet',
    ThemeStyleType.gradient,
    Color(0xFF240A1A),
    Color(0xFF130924),
    Color(0xFFFF4081),
    false,
  ),
  oceanic(
    'Oceanic Mist',
    ThemeStyleType.gradient,
    Color(0xFF051937),
    Color(0xFF004D7A),
    Color(0xFF38BDF8),
    false,
  ),
  lavender(
    'Lavender Haze',
    ThemeStyleType.gradient,
    Color(0xFF1F1135),
    Color(0xFF3B1F5E),
    Color(0xFFD8B4FE),
    false,
  ),
  crimson(
    'Crimson Stage',
    ThemeStyleType.gradient,
    Color(0xFF2B0912),
    Color(0xFF0F070D),
    Color(0xFFFDA4AF),
    false,
  ),
  ivory(
    'Ivory Minimal',
    ThemeStyleType.gradient,
    Color(0xFFF8FAFC),
    Color(0xFFE2E8F0),
    Color(0xFF0F172A),
    true,
  ),

  // KATEGORI ORNAMEN & ELEMEN
  scrapbook(
    'Scrapbook Journal',
    ThemeStyleType.ornate,
    Color(0xFFFBF7EE),
    Color(0xFFEDE3D0),
    Color(0xFF1E293B),
    true,
  ),
  celestial(
    'Celestial Hearts',
    ThemeStyleType.ornate,
    Color(0xFF130A24),
    Color(0xFF0B1636),
    AppTheme.accentCyan,
    false,
  ),
  musicFlow(
    'Music Notes',
    ThemeStyleType.ornate,
    Color(0xFF0A1324),
    Color(0xFF070B16),
    Color(0xFF64B5F6),
    false,
  ),
  polaroid(
    'Polaroid Cream',
    ThemeStyleType.ornate,
    Color(0xFFF5EFE6),
    Color(0xFFE8DFCA),
    Color(0xFF334155),
    true,
  ),
  vinylGroove(
    'Vinyl Groove',
    ThemeStyleType.ornate,
    Color(0xFF111318),
    Color(0xFF050608),
    Color(0xFFFBBF24),
    false,
  ),
  retroGrid(
    'Synthwave Grid',
    ThemeStyleType.ornate,
    Color(0xFF190B33),
    Color(0xFF090517),
    Color(0xFFF472B6),
    false,
  ),
  botanical(
    'Botanical Sage',
    ThemeStyleType.ornate,
    Color(0xFF0D231C),
    Color(0xFF07130F),
    Color(0xFF6EE7B7),
    false,
  ),
  kpopTicket(
    'Concert Pass',
    ThemeStyleType.ornate,
    Color(0xFF0A192F),
    Color(0xFF172A45),
    AppTheme.accentCyan,
    false,
  );

  final String label;
  final ThemeStyleType styleType;
  final Color bg1;
  final Color bg2;
  final Color accent;
  final bool isLight;

  const ShareCardTheme(
    this.label,
    this.styleType,
    this.bg1,
    this.bg2,
    this.accent,
    this.isLight,
  );
}

class StoryCardShareModal extends StatefulWidget {
  final SongModel song;
  final List<LyricLine> lyrics;

  const StoryCardShareModal({
    super.key,
    required this.song,
    required this.lyrics,
  });

  @override
  State<StoryCardShareModal> createState() => _StoryCardShareModalState();
}

class _StoryCardShareModalState extends State<StoryCardShareModal> {
  static const int _maxLyricQuota = 8;

  final GlobalKey _cardRepaintKey = GlobalKey();
  bool _isSongCard = true;
  ShareCardTheme _activeTheme = ShareCardTheme.scrapbook;
  ThemeStyleType _selectedCategory = ThemeStyleType.ornate;

  List<int> _selectedIndices = [];
  final Map<int, bool> _userSkipOverrides = {};

  Uint8List? _artworkBytes;
  bool _isGenerating = false;

  @override
  void initState() {
    super.initState();
    _loadArtworkOnce();
    _initDefaultSelection();
  }

  Future<void> _loadArtworkOnce() async {
    final bytes = await MusicScannerService.instance.getSongArtwork(
      widget.song.mediaStoreId,
      filePath: widget.song.filePath,
    );
    if (mounted) {
      setState(() => _artworkBytes = bytes);
    }
  }

  bool _isLineSkipped(int index) {
    if (index < 0 || index >= widget.lyrics.length) return true;
    if (_userSkipOverrides.containsKey(index)) {
      return _userSkipOverrides[index]!;
    }
    return LyricQuoteSelectorScreen.isDefaultNonLyric(widget.lyrics[index].text);
  }

  Future<void> _initDefaultSelection() async {
    if (widget.lyrics.isEmpty) return;

    final texts = widget.lyrics.map((e) => e.text).toList();
    final savedOverrides = await LyricSkipRepository.instance.getSkipOverrides(widget.song, texts);
    if (!mounted) return;

    _userSkipOverrides.addAll(savedOverrides);

    int initialTarget = 0;
    final currentSong = audioHandler.currentSong;
    final isSameSong = currentSong != null &&
        ((currentSong.id != null && currentSong.id == widget.song.id) ||
            currentSong.filePath == widget.song.filePath);

    if (isSameSong) {
      final pos = audioHandler.player.position;
      for (int i = 0; i < widget.lyrics.length; i++) {
        if (pos >= widget.lyrics[i].timestamp) {
          initialTarget = i;
        } else {
          break;
        }
      }
    }

    final initialPicked = <int>[];
    for (int i = initialTarget; i < widget.lyrics.length && initialPicked.length < 3; i++) {
      if (!_isLineSkipped(i)) {
        initialPicked.add(i);
      }
    }
    if (initialPicked.isEmpty) {
      for (int i = 0; i < widget.lyrics.length && initialPicked.length < 3; i++) {
        if (!_isLineSkipped(i)) {
          initialPicked.add(i);
        }
      }
    }

    if (mounted) {
      setState(() => _selectedIndices = initialPicked);
    }
  }

  Future<void> _openLyricSelector() async {
    if (widget.lyrics.isEmpty) {
      _showTopSnackBar('Lagu ini belum memiliki file lirik .lrc.');
      return;
    }

    final result = await Navigator.push<LyricQuoteSelectorResult>(
      context,
      MaterialPageRoute(
        builder: (ctx) => LyricQuoteSelectorScreen(
          song: widget.song,
          lyrics: widget.lyrics,
          initialSelectedIndices: _selectedIndices,
          initialSkipOverrides: _userSkipOverrides,
          maxLines: _maxLyricQuota,
        ),
      ),
    );

    if (result != null && mounted) {
      setState(() {
        _userSkipOverrides
          ..clear()
          ..addAll(result.updatedOverrides);
        _selectedIndices = result.selectedIndices;
        _isSongCard = false;
      });
    }
  }

  void _showTopSnackBar(String message) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 2),
        backgroundColor: AppTheme.surfaceLightDark,
        behavior: SnackBarBehavior.floating,
        content: Text(message, style: const TextStyle(color: Colors.white, fontSize: 12.5)),
      ),
    );
  }

  Future<void> _handleShareToInstagram() async {
    setState(() => _isGenerating = true);
    final hasNet = await SocialShareService.instance.hasInternetConnection();

    final imagePath = await SocialShareService.instance.captureWidgetToPng(_cardRepaintKey);
    if (!mounted) return;
    setState(() => _isGenerating = false);

    if (imagePath == null) return;

    if (!hasNet) {
      _showTopSnackBar('Koneksi internet tidak terdeteksi untuk Story. Menampilkan opsi simpan gambar.');
    }

    await SocialShareService.instance.shareToInstagramStory(imagePath);
  }

  Future<void> _handleShareGeneric() async {
    setState(() => _isGenerating = true);
    final imagePath = await SocialShareService.instance.captureWidgetToPng(_cardRepaintKey);
    if (!mounted) return;
    setState(() => _isGenerating = false);

    if (imagePath != null) {
      await SocialShareService.instance.shareToSystemSheet(imagePath);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bgDark,
      appBar: AppBar(
        title: const Text('Bagikan Kartu'),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(top: 6, bottom: 12),
              child: Column(
                children: [
                  Center(
                    child: GestureDetector(
                      onTap: _isSongCard ? null : _openLyricSelector,
                      child: _buildStoryCanvas(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _buildFormatTabSwitcher(),
                  if (!_isSongCard && widget.lyrics.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    FilledButton.tonalIcon(
                      onPressed: _openLyricSelector,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.surfaceLightDark,
                        foregroundColor: AppTheme.accentCyan,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(color: AppTheme.accentCyan.withAlpha(80)),
                        ),
                      ),
                      icon: const Icon(Icons.edit_note_rounded, size: 19),
                      label: Text(
                        'Pilih Baris Lirik (${_selectedIndices.length}/$_maxLyricQuota)',
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  _buildThemePickerSection(),
                ],
              ),
            ),
          ),
          _buildBottomShareActions(),
        ],
      ),
    );
  }

  Widget _buildStoryCanvas() {
    return RepaintBoundary(
      key: _cardRepaintKey,
      child: Container(
        width: 288,
        height: 512,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [_activeTheme.bg1, _activeTheme.bg2],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Stack(
          children: [
            if (_activeTheme == ShareCardTheme.scrapbook)
              Positioned.fill(
                child: CustomPaint(painter: _ScrapbookBackgroundPainter()),
              ),
            if (_activeTheme == ShareCardTheme.celestial)
              Positioned.fill(
                child: CustomPaint(painter: _CelestialBackgroundPainter()),
              ),
            if (_activeTheme == ShareCardTheme.musicFlow)
              Positioned.fill(
                child: CustomPaint(painter: _MusicPatternBackgroundPainter()),
              ),
            if (_activeTheme == ShareCardTheme.polaroid)
              Positioned.fill(
                child: CustomPaint(painter: _PolaroidBackgroundPainter()),
              ),
            if (_activeTheme == ShareCardTheme.vinylGroove)
              Positioned.fill(
                child: CustomPaint(painter: _VinylGrooveBackgroundPainter()),
              ),
            if (_activeTheme == ShareCardTheme.retroGrid)
              Positioned.fill(
                child: CustomPaint(painter: _RetroGridBackgroundPainter()),
              ),
            if (_activeTheme == ShareCardTheme.botanical)
              Positioned.fill(
                child: CustomPaint(painter: _BotanicalBackgroundPainter()),
              ),
            if (_activeTheme == ShareCardTheme.kpopTicket)
              Positioned.fill(
                child: CustomPaint(painter: _ConcertPassBackgroundPainter()),
              ),
            Center(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 246,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                    decoration: BoxDecoration(
                      color: _activeTheme.isLight
                          ? Colors.white.withValues(alpha: 0.96)
                          : AppTheme.surfaceLightDark.withValues(alpha: 0.78),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: _activeTheme.isLight ? Colors.black12 : Colors.white12,
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.40),
                          blurRadius: 22,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: _isSongCard ? _buildSongCardContent() : _buildLyricsCardContent(),
                  ),
                  if (_activeTheme == ShareCardTheme.scrapbook)
                    Positioned(
                      top: -9,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: Container(
                          width: 72,
                          height: 18,
                          decoration: BoxDecoration(
                            color: const Color(0xFFDCC19C).withValues(alpha: 0.85),
                            borderRadius: BorderRadius.circular(2),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.15),
                                blurRadius: 4,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFormatTabSwitcher() {
    return Container(
      width: 210,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppTheme.surfaceLightDark,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: () => setState(() => _isSongCard = true),
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 7),
                decoration: BoxDecoration(
                  color: _isSongCard ? Colors.white : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Center(
                  child: Text(
                    'Lagu',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: _isSongCard ? Colors.black : Colors.white60,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: InkWell(
              onTap: () {
                if (widget.lyrics.isEmpty) {
                  _showTopSnackBar('Lagu ini belum memiliki file lirik .lrc.');
                  return;
                }
                setState(() => _isSongCard = false);
              },
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 7),
                decoration: BoxDecoration(
                  color: !_isSongCard ? Colors.white : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Center(
                  child: Text(
                    'Lirik',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: !_isSongCard
                          ? Colors.black
                          : (widget.lyrics.isEmpty ? Colors.white24 : Colors.white60),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildThemePickerSection() {
    final filteredThemes = ShareCardTheme.values.where((t) => t.styleType == _selectedCategory).toList();
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _buildCategoryChip('Gradien', ThemeStyleType.gradient),
            const SizedBox(width: 8),
            _buildCategoryChip('Ornamen & Tekstur', ThemeStyleType.ornate),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 38,
          child: ListView(
            scrollDirection: Axis.horizontal,
            shrinkWrap: true,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: filteredThemes.map(_buildThemeDot).toList(),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          _activeTheme.label,
          style: const TextStyle(
            fontSize: 11,
            color: Colors.white60,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildThemeDot(ShareCardTheme t) {
    final isSelected = t == _activeTheme;
    return GestureDetector(
      onTap: () => setState(() => _activeTheme = t),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 6),
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [t.bg1, t.bg2],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          shape: BoxShape.circle,
          border: Border.all(
            color: isSelected ? t.accent : Colors.white24,
            width: isSelected ? 2.5 : 1.0,
          ),
        ),
        child: isSelected
            ? Center(
                child: Icon(
                  Icons.check,
                  size: 14,
                  color: t.isLight ? Colors.black87 : t.accent,
                ),
              )
            : null,
      ),
    );
  }

  Widget _buildBottomShareActions() {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 8.0),
        child: Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: _isGenerating ? null : _handleShareToInstagram,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFE1306C),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                icon: const Icon(Icons.camera_alt_outlined, size: 20),
                label: const Text('Instagram Stories', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(width: 12),
            IconButton.filledTonal(
              onPressed: _isGenerating ? null : _handleShareGeneric,
              style: IconButton.styleFrom(
                backgroundColor: AppTheme.surfaceLightDark,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.all(13),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              icon: const Icon(Icons.share_rounded),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryChip(String label, ThemeStyleType type) {
    final isSelected = _selectedCategory == type;

    return InkWell(
      onTap: () {
        setState(() {
          _selectedCategory = type;
          final available = ShareCardTheme.values.where((t) => t.styleType == type).toList();
          if (!available.contains(_activeTheme)) {
            _activeTheme = available.first;
          }
        });
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.primaryBlue.withAlpha(45) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: isSelected ? AppTheme.accentCyan : Colors.white12),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            color: isSelected ? AppTheme.accentCyan : Colors.white54,
          ),
        ),
      ),
    );
  }

  Widget _buildSongCardContent() {
    final textColor = _activeTheme.isLight ? Colors.black87 : Colors.white;
    final subColor = _activeTheme.isLight ? Colors.black54 : Colors.white60;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: 170,
            height: 170,
            color: _activeTheme.isLight ? Colors.grey.shade300 : AppTheme.surfaceDark,
            child: _artworkBytes != null
                ? Image.memory(_artworkBytes!, fit: BoxFit.cover)
                : Center(
                    child: CustomPaint(
                      size: const Size(68, 68),
                      painter: H2HEmblemPainter(
                        strokeColor: _activeTheme.accent,
                        strokeWidth: 2.8,
                      ),
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          widget.song.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: textColor),
        ),
        const SizedBox(height: 2),
        Text(
          widget.song.artist,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12, color: subColor),
        ),
        const SizedBox(height: 12),
        _buildLuxuryWatermark(),
      ],
    );
  }

  Widget _buildLyricsCardContent() {
    final textColor = _activeTheme.isLight ? Colors.black87 : Colors.white;
    final selectedLines = _selectedIndices
        .where((i) => i >= 0 && i < widget.lyrics.length)
        .map((i) => widget.lyrics[i])
        .toList();

    final double lyricFontSize;
    final double verticalPad;
    if (selectedLines.length <= 4) {
      lyricFontSize = 14.5;
      verticalPad = 2.5;
    } else if (selectedLines.length <= 6) {
      lyricFontSize = 12.8;
      verticalPad = 2.0;
    } else {
      lyricFontSize = 11.4;
      verticalPad = 1.5;
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Container(
                width: 30,
                height: 30,
                color: _activeTheme.isLight ? Colors.grey.shade300 : AppTheme.surfaceDark,
                child: _artworkBytes != null
                    ? Image.memory(_artworkBytes!, fit: BoxFit.cover)
                    : const Icon(Icons.music_note_rounded, size: 16, color: Colors.white54),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.song.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: textColor),
                  ),
                  Text(
                    widget.song.artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 10, color: _activeTheme.isLight ? Colors.black54 : Colors.white54),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (selectedLines.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'Ketuk di sini untuk memilih baris lirik.',
              style: TextStyle(fontSize: 12.5, fontStyle: FontStyle.italic, color: textColor.withValues(alpha: 0.6)),
            ),
          )
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: selectedLines.map((l) {
              return Padding(
                padding: EdgeInsets.symmetric(vertical: verticalPad),
                child: Text(
                  l.text.trim(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: lyricFontSize,
                    fontWeight: FontWeight.bold,
                    height: 1.32,
                    color: textColor,
                  ),
                ),
              );
            }).toList(),
          ),
        const SizedBox(height: 10),
        Center(child: _buildLuxuryWatermark()),
      ],
    );
  }

  Widget _buildLuxuryWatermark() {
    final wmColor = _activeTheme.isLight
        ? _activeTheme.accent.withValues(alpha: 0.60)
        : _activeTheme.accent.withValues(alpha: 0.65);

    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CustomPaint(
            size: const Size(11, 11),
            painter: H2HEmblemPainter(strokeColor: wmColor, strokeWidth: 1.3),
          ),
          const SizedBox(width: 5),
          Text(
            'REUMENKA',
            style: TextStyle(
              fontSize: 8.0,
              fontWeight: FontWeight.w700,
              letterSpacing: 2.0,
              color: wmColor,
            ),
          ),
        ],
      ),
    );
  }
}

/// 1. PAINTER TEKSTUR SCRAPBOOK BINDER (GARIS NOTEBOOK, MARGIN MERAH & CORAT-CORET DOODLE)
class _ScrapbookBackgroundPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final linePaint = Paint()
      ..color = const Color(0xFFDED3BF).withValues(alpha: 0.6)
      ..strokeWidth = 0.8;

    for (double y = 30; y < h; y += 22) {
      canvas.drawLine(Offset(0, y), Offset(w, y), linePaint);
    }

    final marginPaint = Paint()
      ..color = const Color(0xFFE5A69B).withValues(alpha: 0.55)
      ..strokeWidth = 1.2;
    canvas.drawLine(Offset(28, 0), Offset(28, h), marginPaint);

    final doodlePaint = Paint()
      ..color = const Color(0xFF8C7A65).withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    _drawDoodleStar(canvas, const Offset(250, 45), 8, doodlePaint);
    _drawDoodleStar(canvas, const Offset(38, 460), 6, doodlePaint);

    final heartPath = Path();
    heartPath.moveTo(240, 470);
    heartPath.cubicTo(230, 460, 220, 475, 240, 490);
    heartPath.cubicTo(260, 475, 250, 460, 240, 470);
    canvas.drawPath(heartPath, doodlePaint);
  }

  void _drawDoodleStar(Canvas canvas, Offset c, double r, Paint paint) {
    for (int i = 0; i < 4; i++) {
      final rad = i * pi / 4;
      canvas.drawLine(
        Offset(c.dx - r * cos(rad), c.dy - r * sin(rad)),
        Offset(c.dx + r * cos(rad), c.dy + r * sin(rad)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 2. PAINTER BINTANG KONSTELASI CELESTIAL
class _CelestialBackgroundPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final dotPaint = Paint()..color = AppTheme.accentCyan.withValues(alpha: 0.35);

    final points = [
      const Offset(40, 60), const Offset(230, 80), const Offset(50, 440),
      const Offset(220, 460), const Offset(140, 40), const Offset(260, 260),
    ];

    for (final p in points) {
      canvas.drawCircle(p, 1.5, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 3. PAINTER POLA NOTASI MUSIK HALUS
class _MusicPatternBackgroundPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final wavePaint = Paint()
      ..color = const Color(0xFF64B5F6).withValues(alpha: 0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    for (double y = 40; y < size.height; y += 45) {
      final path = Path();
      path.moveTo(0, y);
      path.quadraticBezierTo(size.width * 0.5, y + 15, size.width, y);
      canvas.drawPath(path, wavePaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 4. PAINTER POLAROID CREAM (HALFTONE & BINGKAI POLAROID)
class _PolaroidBackgroundPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final dotPaint = Paint()
      ..color = const Color(0xFFB6A68D).withValues(alpha: 0.25);
    for (double y = 18; y < size.height; y += 22) {
      for (double x = 18; x < size.width; x += 22) {
        canvas.drawCircle(Offset(x, y), 1.0, dotPaint);
      }
    }
    final framePaint = Paint()
      ..color = const Color(0xFF9E8C70).withValues(alpha: 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(12, 12, size.width - 24, size.height - 24),
        const Radius.circular(14),
      ),
      framePaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 5. PAINTER VINYL GROOVE (ALUR PIRINGAN HITAM KLASIK)
class _VinylGrooveBackgroundPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.5);
    final groovePaint = Paint()
      ..color = const Color(0xFFFBBF24).withValues(alpha: 0.11)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    for (double r = 40; r < size.height * 0.58; r += 14) {
      canvas.drawCircle(center, r, groovePaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 6. PAINTER SYNTHWAVE RETRO GRID (GARIS PERSPEKTIF NEON)
class _RetroGridBackgroundPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFF472B6).withValues(alpha: 0.16)
      ..strokeWidth = 1.0;
    final horizonY = size.height * 0.52;
    canvas.drawLine(Offset(0, horizonY), Offset(size.width, horizonY), paint);

    for (int i = -5; i <= 5; i++) {
      final topX = size.width * 0.5 + (i * 18);
      final bottomX = size.width * 0.5 + (i * 74);
      canvas.drawLine(Offset(topX, horizonY), Offset(bottomX, size.height), paint);
    }
    for (int j = 1; j <= 6; j++) {
      final y = horizonY + (j * j * 6.5);
      if (y < size.height) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 7. PAINTER BOTANICAL SAGE (SULUR DAUN ORGANIK)
class _BotanicalBackgroundPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final leafPaint = Paint()
      ..color = const Color(0xFF6EE7B7).withValues(alpha: 0.16)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    final vineLeft = Path()
      ..moveTo(20, 0)
      ..quadraticBezierTo(45, size.height * 0.35, 18, size.height * 0.72)
      ..quadraticBezierTo(4, size.height * 0.88, 30, size.height);
    canvas.drawPath(vineLeft, leafPaint);

    final vineRight = Path()
      ..moveTo(size.width - 20, size.height)
      ..quadraticBezierTo(size.width - 48, size.height * 0.65, size.width - 18, size.height * 0.25)
      ..quadraticBezierTo(size.width - 6, size.height * 0.10, size.width - 30, 0);
    canvas.drawPath(vineRight, leafPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 8. PAINTER CONCERT PASS (SOROT LAMPU PANGGUNG & GARIS TIKET)
class _ConcertPassBackgroundPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final beamPaint = Paint()
      ..color = AppTheme.accentCyan.withValues(alpha: 0.09)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;

    canvas.drawLine(const Offset(0, 0), Offset(size.width * 0.8, size.height), beamPaint);
    canvas.drawLine(Offset(size.width, 0), Offset(size.width * 0.2, size.height), beamPaint);

    final borderPaint = Paint()
      ..color = AppTheme.accentCyan.withValues(alpha: 0.24)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(10, 10, size.width - 20, size.height - 20),
        const Radius.circular(18),
      ),
      borderPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
