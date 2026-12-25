import 'package:flutter/material.dart';
import 'package:reumenka/core/theme/app_theme.dart';
import 'package:reumenka/core/utils/reumenka_stats_engine.dart';
import 'package:reumenka/data/repositories/entity_cover_repository.dart';
import 'package:reumenka/data/repositories/stats_repository.dart';
import 'package:reumenka/presentation/screens/reumenka_stats_story_screen.dart';
import 'package:reumenka/presentation/widgets/reumenka_mini_player.dart';
import 'package:reumenka/presentation/widgets/reumenka_stats_cover.dart';
import 'package:reumenka/presentation/widgets/user_profile_dialog.dart';

enum _StatsTabKind { topSongs, topArtists, historyLogs }

class FullHistoryScreen extends StatefulWidget {
  const FullHistoryScreen({super.key});

  @override
  State<FullHistoryScreen> createState() => _FullHistoryScreenState();
}

class _FullHistoryScreenState extends State<FullHistoryScreen> {
  StatsPeriod _selectedPeriod = StatsPeriod.month1;
  StatsSortOption _sortOption = StatsSortOption.mostPlays;
  _StatsTabKind _activeTab = _StatsTabKind.topSongs;

  bool _isLoading = true;
  String? _loadError;
  StatsSummary? _summary;
  String _userName = '';
  StatsLanguage _language = StatsLanguage.id;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final results = await Future.wait([
        StatsRepository.instance.getStatsSummary(
          period: _selectedPeriod,
          sortOption: _sortOption,
        ),
        StatsRepository.instance.getUserDisplayName(),
        StatsRepository.instance.getStatsLanguage(),
      ]);
      if (!mounted) return;
      setState(() {
        _summary = results[0] as StatsSummary;
        _userName = results[1] as String;
        _language = results[2] as StatsLanguage;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = 'Gagal memuat data statistik.';
        _isLoading = false;
      });
    }
  }

  Future<void> _toggleLanguage() async {
    final next = _language == StatsLanguage.id
        ? StatsLanguage.en
        : StatsLanguage.id;
    await StatsRepository.instance.setStatsLanguage(next);
    if (!mounted) return;
    setState(() => _language = next);
  }

  Future<void> _handleEditName() async {
    final updated = await showUserNameEditDialog(
      context,
      currentName: _userName,
    );
    if (!mounted || updated == null) return;
    setState(() => _userName = updated);
  }

  Future<void> _openReumenkaStatsStory() async {
    final summary = _summary;
    if (summary == null || !summary.hasData) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Belum ada data pemutaran pada periode ini untuk diputar di Reumenka Stats.',
          ),
        ),
      );
      return;
    }

    var selectedLang = _language;
    final shouldStart = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: const Color(0xFF0A1020),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final isEn = selectedLang == StatsLanguage.en;
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          colors: [Color(0xFF1D4ED8), Color(0xFF00E5FF)],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppTheme.accentCyan.withValues(alpha: 0.35),
                            blurRadius: 22,
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.auto_awesome_rounded,
                        color: Colors.white,
                        size: 28,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      isEn
                          ? 'Preparing Your Recap...'
                          : 'Menyiapkan Kilas Balik Kamu...',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${summary.period.fullLabelFor(selectedLang)} • ${summary.period.dateRangeTextFor(selectedLang)}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white60,
                        fontSize: 12.5,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceDark,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                      child: Row(
                        children: StatsLanguage.values.map((lang) {
                          final active = selectedLang == lang;
                          return Expanded(
                            child: GestureDetector(
                              onTap: () => setSheetState(() => selectedLang = lang),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 220),
                                padding: const EdgeInsets.symmetric(vertical: 11),
                                decoration: BoxDecoration(
                                  color: active
                                      ? AppTheme.primaryBlue
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  lang == StatsLanguage.id
                                      ? 'Bahasa Indonesia'
                                      : 'English',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: active ? Colors.white : Colors.white60,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () => Navigator.pop(ctx, true),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.accentCyan,
                          foregroundColor: AppTheme.bgDark,
                          padding: const EdgeInsets.symmetric(vertical: 15),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        icon: const Icon(Icons.play_arrow_rounded, size: 22),
                        label: Text(
                          isEn ? 'Start Recap' : 'Mulai Kilas Balik',
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (shouldStart != true || !mounted) return;
    if (selectedLang != _language) {
      await StatsRepository.instance.setStatsLanguage(selectedLang);
      if (mounted) setState(() => _language = selectedLang);
    }

    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ReumenkaStatsStoryScreen(
          summary: summary,
          userName: _userName,
          initialLanguage: selectedLang,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final summary = _summary;
    final hasName = _userName.trim().isNotEmpty;

    return Scaffold(
      backgroundColor: AppTheme.bgDark,
      appBar: AppBar(
        backgroundColor: AppTheme.bgDark,
        elevation: 0,
        title: const Text(
          'Statistik',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: InkWell(
              onTap: _toggleLanguage,
              borderRadius: BorderRadius.circular(18),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceDark,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.14),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.translate_rounded,
                      size: 14,
                      color: AppTheme.accentCyan,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _language.shortCode,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: InkWell(
              onTap: _handleEditName,
              borderRadius: BorderRadius.circular(18),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceDark,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: AppTheme.accentCyan.withValues(alpha: 0.30),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.person_outline_rounded,
                      size: 15,
                      color: AppTheme.accentCyan,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      hasName ? _userName : 'Isi Nama',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          Column(
            children: [
              // Filter Periode Rolling
              SizedBox(
                height: 44,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: StatsPeriod.values.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final period = StatsPeriod.values[index];
                    final selected = period == _selectedPeriod;
                    return ChoiceChip(
                      label: Text(period.shortLabel),
                      selected: selected,
                      onSelected: (_) {
                        if (selected) return;
                        setState(() => _selectedPeriod = period);
                        _loadData();
                      },
                      selectedColor: AppTheme.accentCyan,
                      backgroundColor: AppTheme.surfaceDark,
                      labelStyle: TextStyle(
                        color: selected ? AppTheme.bgDark : Colors.white70,
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                      side: BorderSide(
                        color: selected
                            ? AppTheme.accentCyan
                            : Colors.white.withValues(alpha: 0.08),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      showCheckmark: false,
                    );
                  },
                ),
              ),
              const SizedBox(height: 10),

              Expanded(
                child: _isLoading
                    ? const Center(
                        child: CircularProgressIndicator(
                          color: AppTheme.accentCyan,
                        ),
                      )
                    : _loadError != null
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.error_outline_rounded,
                                    color: Colors.redAccent,
                                    size: 42,
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    _loadError!,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(color: Colors.white70),
                                  ),
                                  const SizedBox(height: 14),
                                  ElevatedButton.icon(
                                    onPressed: _loadData,
                                    icon: const Icon(Icons.refresh_rounded),
                                    label: const Text('Coba Lagi'),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : RefreshIndicator(
                        color: AppTheme.accentCyan,
                        backgroundColor: AppTheme.surfaceDark,
                        onRefresh: _loadData,
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
                          children: [
                            if (summary != null) ...[
                              _buildReumenkaStatsBanner(summary),
                              const SizedBox(height: 14),
                              _buildMetricsGrid(summary),
                              const SizedBox(height: 16),
                              _buildTabAndSortHeader(),
                              const SizedBox(height: 12),
                              _buildActiveTabContent(summary),
                            ],
                          ],
                        ),
                      ),
              ),
            ],
          ),
          const Align(
            alignment: Alignment.bottomCenter,
            child: ReumenkaMiniPlayer(),
          ),
        ],
      ),
    );
  }

  Widget _buildReumenkaStatsBanner(StatsSummary summary) {
    final canPlay = summary.hasData;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0E2954), Color(0xFF1B4B91), Color(0xFF0891B2)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFF38BDF8).withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.auto_awesome_rounded,
              color: Colors.white,
              size: 26,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'REUMENKA STATS • ${_selectedPeriod.shortLabel.toUpperCase()}',
                  style: const TextStyle(
                    color: Color(0xFFBAE6FD),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                  ),
                ),
                const SizedBox(height: 3),
                const Text(
                  'Kilas Balik Visual Kamu',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  canPlay
                      ? 'Story animatif & kartu siap bagikan ke InstaStory'
                      : 'Putar lagu minimal 30 detik agar data mulai terekam',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.8),
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton.icon(
            onPressed: _openReumenkaStatsStory,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: const Color(0xFF071327),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
            ),
            icon: const Icon(Icons.play_arrow_rounded, size: 20),
            label: const Text(
              'Putar',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricsGrid(StatsSummary summary) {
    return Row(
      children: [
        Expanded(
          child: _MetricCard(
            label: 'Total Dengar',
            value: ReumenkaStatsEngine.formatDurationCompact(
              summary.totalDurationMs,
            ),
            sub: summary.period.dateRangeText,
            icon: Icons.schedule_rounded,
            accent: AppTheme.accentCyan,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _MetricCard(
            label: 'Total Putar',
            value: '${summary.totalPlayCount}x',
            sub: 'Hari ini: ${summary.todayMinutes} mnt',
            icon: Icons.play_circle_outline_rounded,
            accent: const Color(0xFF60A5FA),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _MetricCard(
            label: 'Variasi',
            value: '${summary.uniqueSongsCount}',
            sub: '${summary.uniqueArtistsCount} artis unik',
            icon: Icons.library_music_outlined,
            accent: const Color(0xFF34D399),
          ),
        ),
      ],
    );
  }

  Widget _buildTabAndSortHeader() {
    return Row(
      children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _tabPill(_StatsTabKind.topSongs, 'Top Lagu'),
                const SizedBox(width: 6),
                _tabPill(_StatsTabKind.topArtists, 'Top Artis'),
                const SizedBox(width: 6),
                _tabPill(_StatsTabKind.historyLogs, 'Riwayat'),
              ],
            ),
          ),
        ),
        if (_activeTab != _StatsTabKind.historyLogs)
          PopupMenuButton<StatsSortOption>(
            color: AppTheme.surfaceDark,
            initialValue: _sortOption,
            onSelected: (opt) {
              if (opt == _sortOption) return;
              setState(() => _sortOption = opt);
              _loadData();
            },
            itemBuilder: (_) => StatsSortOption.values
                .map(
                  (opt) => PopupMenuItem(
                    value: opt,
                    child: Row(
                      children: [
                        Icon(
                          opt == _sortOption
                              ? Icons.check_rounded
                              : Icons.sort_rounded,
                          size: 17,
                          color: opt == _sortOption
                              ? AppTheme.accentCyan
                              : Colors.white54,
                        ),
                        const SizedBox(width: 8),
                        Text(opt.label),
                      ],
                    ),
                  ),
                )
                .toList(),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: AppTheme.surfaceDark,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.sort_rounded, size: 16, color: AppTheme.accentCyan),
                  SizedBox(width: 4),
                  Text(
                    'Urutkan',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _tabPill(_StatsTabKind kind, String label) {
    final active = _activeTab == kind;
    return GestureDetector(
      onTap: () => setState(() => _activeTab = kind),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          color: active
              ? AppTheme.primaryBlue.withValues(alpha: 0.35)
              : AppTheme.surfaceDark,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: active
                ? AppTheme.accentCyan
                : Colors.white.withValues(alpha: 0.07),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? Colors.white : Colors.white70,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _buildActiveTabContent(StatsSummary summary) {
    if (!summary.hasData) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 48),
        child: Column(
          children: [
            Icon(
              Icons.insights_rounded,
              size: 56,
              color: Colors.white.withValues(alpha: 0.22),
            ),
            const SizedBox(height: 14),
            const Text(
              'Belum ada data di periode ini',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Putar lagu minimal 30 detik agar statistiknya mulai dicatat di sini.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white70,
                fontSize: 13,
              ),
            ),
          ],
        ),
      );
    }

    switch (_activeTab) {
      case _StatsTabKind.topSongs:
        return _buildTopSongsList(summary.topSongs);
      case _StatsTabKind.topArtists:
        return _buildTopArtistsList(summary.topArtists);
      case _StatsTabKind.historyLogs:
        return _buildHistoryLogsList(summary.recentLogs);
    }
  }

  Widget _buildTopSongsList(List<SongStatItem> songs) {
    if (songs.isEmpty) {
      return const _EmptySectionHint(text: 'Belum ada data lagu untuk periode ini.');
    }

    final maxMetric = songs.fold<int>(1, (prev, item) {
      final val = _sortOption == StatsSortOption.mostPlays
          ? item.playCount
          : item.totalDurationMs;
      return val > prev ? val : prev;
    });

    return Column(
      children: List.generate(songs.length, (i) {
        final item = songs[i];
        final metricVal = _sortOption == StatsSortOption.mostPlays
            ? item.playCount
            : item.totalDurationMs;
        final ratio = (metricVal / maxMetric).clamp(0.06, 1.0);

        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppTheme.surfaceDark,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 28,
                child: Text(
                  '#${i + 1}',
                  style: TextStyle(
                    color: i == 0
                        ? AppTheme.accentCyan
                        : (i < 3 ? Colors.white : Colors.white54),
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                  ),
                ),
              ),
              ReumenkaStatsCover(
                kind: StatsCoverKind.song,
                label: item.title,
                artwork: item.artworkRef,
                size: 46,
                borderRadius: BorderRadius.circular(10),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white60,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 7),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: ratio,
                        minHeight: 5,
                        backgroundColor: Colors.white.withValues(alpha: 0.08),
                        valueColor: AlwaysStoppedAnimation<Color>(
                          i == 0 ? AppTheme.accentCyan : AppTheme.primaryBlue,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${item.playCount}x',
                    style: const TextStyle(
                      color: AppTheme.accentCyan,
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    ReumenkaStatsEngine.formatDurationCompact(
                      item.totalDurationMs,
                    ),
                    style: const TextStyle(
                      color: Colors.white60,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      }),
    );
  }

  Widget _buildTopArtistsList(List<ArtistStatItem> artists) {
    if (artists.isEmpty) {
      return const _EmptySectionHint(text: 'Belum ada data artis untuk periode ini.');
    }

    final maxMetric = artists.fold<int>(1, (prev, item) {
      final val = _sortOption == StatsSortOption.mostPlays
          ? item.playCount
          : item.totalDurationMs;
      return val > prev ? val : prev;
    });

    return Column(
      children: List.generate(artists.length, (i) {
        final item = artists[i];
        final metricVal = _sortOption == StatsSortOption.mostPlays
            ? item.playCount
            : item.totalDurationMs;
        final ratio = (metricVal / maxMetric).clamp(0.06, 1.0);

        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppTheme.surfaceDark,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 28,
                child: Text(
                  '#${i + 1}',
                  style: TextStyle(
                    color: i == 0
                        ? AppTheme.accentCyan
                        : (i < 3 ? Colors.white : Colors.white54),
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                  ),
                ),
              ),
              ReumenkaStatsCover(
                kind: StatsCoverKind.artist,
                label: item.artist,
                entityKey: EntityCoverRepository.artistKey(item.artist),
                artwork: item.representativeArtwork,
                size: 46,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${item.uniqueSongCount} lagu didengar',
                      style: const TextStyle(
                        color: Colors.white60,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 7),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: ratio,
                        minHeight: 5,
                        backgroundColor: Colors.white.withValues(alpha: 0.08),
                        valueColor: AlwaysStoppedAnimation<Color>(
                          i == 0 ? const Color(0xFF38BDF8) : const Color(0xFF6366F1),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    ReumenkaStatsEngine.formatDurationCompact(
                      item.totalDurationMs,
                    ),
                    style: const TextStyle(
                      color: AppTheme.accentCyan,
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${item.playCount}x putar',
                    style: const TextStyle(
                      color: Colors.white60,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      }),
    );
  }

  Widget _buildHistoryLogsList(List<StatsLogEntry> logs) {
    if (logs.isEmpty) {
      return const _EmptySectionHint(text: 'Belum ada catatan pemutaran pada periode ini.');
    }

    return Column(
      children: logs.map((entry) {
        final dt = DateTime.fromMillisecondsSinceEpoch(entry.startedAt * 1000);
        final timeStr =
            '${dt.day}/${dt.month} • ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            color: AppTheme.surfaceDark,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withValues(alpha: 0.04)),
          ),
          child: Row(
            children: [
              ReumenkaStatsCover(
                kind: StatsCoverKind.song,
                label: entry.title,
                artwork: SongArtworkRef(
                  songId: entry.songId,
                  mediaStoreId: entry.mediaStoreId,
                  filePath: entry.filePath,
                ),
                size: 42,
                borderRadius: BorderRadius.circular(9),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${entry.artist} • $timeStr',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white60,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    ReumenkaStatsEngine.formatDurationCompact(
                      entry.durationPlayedMs,
                    ),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: (entry.isCompleted
                              ? const Color(0xFF10B981)
                              : Colors.amber)
                          .withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      entry.isCompleted ? 'Tuntas' : 'Sebagian',
                      style: TextStyle(
                        color: entry.isCompleted
                            ? const Color(0xFF34D399)
                            : Colors.amberAccent,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

class _MetricCard extends StatelessWidget {
  final String label;
  final String value;
  final String sub;
  final IconData icon;
  final Color accent;

  const _MetricCard({
    required this.label,
    required this.value,
    required this.sub,
    required this.icon,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.surfaceDark,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: accent, size: 17),
          const SizedBox(height: 8),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white54,
              fontSize: 9.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptySectionHint extends StatelessWidget {
  final String text;
  const _EmptySectionHint({required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Center(
        child: Text(
          text,
          style: const TextStyle(color: Colors.white70, fontSize: 13),
        ),
      ),
    );
  }
}
