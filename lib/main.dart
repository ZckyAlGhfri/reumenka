import 'dart:async';
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:reumenka/core/theme/app_theme.dart';
import 'package:reumenka/core/utils/h2h_identity_helper.dart';
import 'package:reumenka/data/models/song_model.dart';
import 'package:reumenka/data/repositories/entity_cover_repository.dart';
import 'package:reumenka/data/repositories/favorite_repository.dart';
import 'package:reumenka/data/repositories/metadata_repository.dart';
import 'package:reumenka/data/repositories/playback_log_repository.dart';
import 'package:reumenka/data/repositories/playlist_repository.dart';
import 'package:reumenka/data/repositories/song_repository.dart';
import 'package:reumenka/presentation/screens/album_detail_screen.dart';
import 'package:reumenka/presentation/screens/artist_detail_screen.dart';
import 'package:reumenka/presentation/screens/favorites_screen.dart';
import 'package:reumenka/presentation/screens/full_history_screen.dart';
import 'package:reumenka/presentation/screens/playlist_detail_screen.dart';
import 'package:reumenka/presentation/screens/recently_played_screen.dart';
import 'package:reumenka/presentation/widgets/alphabet_scrollbar.dart';
import 'package:reumenka/presentation/widgets/draggable_fast_scrollbar.dart';
import 'package:reumenka/presentation/widgets/entity_artwork_thumbnail.dart';
import 'package:reumenka/presentation/widgets/entity_cover_picker_sheet.dart';
import 'package:reumenka/presentation/widgets/h2h_emblem.dart';
import 'package:reumenka/presentation/widgets/h2h_song_tile.dart';
import 'package:reumenka/presentation/widgets/more_tab_view.dart';
import 'package:reumenka/presentation/widgets/reumenka_curved_nav_bar.dart';
import 'package:reumenka/presentation/widgets/reumenka_mini_player.dart';
import 'package:reumenka/presentation/widgets/song_artwork_thumbnail.dart';
import 'package:reumenka/presentation/widgets/song_options_sheet.dart';
import 'package:reumenka/presentation/widgets/song_sort_modal.dart';
import 'package:reumenka/services/audio_handler.dart';
import 'package:reumenka/services/music_scanner_service.dart';

late ReumenkaAudioHandler audioHandler;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    audioHandler = await AudioService.init(
      builder: () => ReumenkaAudioHandler(),
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'com.reumenka.player.channel.audio',
        androidNotificationChannelName: 'Reumenka Playback',
        androidNotificationOngoing: true,
        androidStopForegroundOnPause: true,
        androidNotificationIcon: 'drawable/ic_stat_reumenka',
      ),
    );
  } catch (e) {
    debugPrint('[AUDIO_INIT] Error: $e');
  }

  runApp(const ReumenkaApp());
}

class ReumenkaApp extends StatelessWidget {
  const ReumenkaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Reumenka',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark,
      darkTheme: AppTheme.darkTheme,
      home: const MainHomeScreen(),
    );
  }
}

class MainHomeScreen extends StatefulWidget {
  const MainHomeScreen({super.key});

  @override
  State<MainHomeScreen> createState() => _MainHomeScreenState();
}

class _MainHomeScreenState extends State<MainHomeScreen> {
  final ScrollController _songScrollController = ScrollController();
  int _currentNavIndex = 0;

  // Data State
  List<SongModel> _songs = [];
  List<ArtistEntity> _artists = [];
  List<AlbumEntity> _albums = [];
  List<PlaylistEntity> _playlists = [];
  int _favoriteCount = 0;
  int _todayMinutes = 0;
  bool _isLoading = true;
  bool _isScanning = false;

  // Search & Filter State
  String _searchQuery = '';
  SongSortCriteria _sortCriteria = SongSortCriteria.title;
  bool _isAscending = true;
  ArtistSortCriteria _artistSortCriteria = ArtistSortCriteria.name;
  bool _isArtistAscending = true;
  AlbumSortCriteria _albumSortCriteria = AlbumSortCriteria.name;
  bool _isAlbumAscending = true;
  bool _isSearchOpen = false;
  Timer? _searchDebounce;

  static const List<ReumenkaNavItem> _navItems = [
    ReumenkaNavItem(
      label: 'Semua Lagu',
      icon: Icons.music_note_outlined,
      activeIcon: Icons.music_note_rounded,
    ),
    ReumenkaNavItem(
      label: 'Artis',
      icon: Icons.person_outline_rounded,
      activeIcon: Icons.person_rounded,
    ),
    ReumenkaNavItem(
      label: 'Album',
      icon: Icons.album_outlined,
      activeIcon: Icons.album_rounded,
    ),
    ReumenkaNavItem(
      label: 'Playlist',
      icon: Icons.queue_music_outlined,
      activeIcon: Icons.queue_music_rounded,
    ),
    ReumenkaNavItem(
      label: 'Lainnya',
      icon: Icons.grid_view_outlined,
      activeIcon: Icons.grid_view_rounded,
    ),
  ];

  static const MethodChannel _widgetRouteChannel = MethodChannel('com.reumenka.player/media_store');

  @override
  void initState() {
    super.initState();
    _initWidgetRouteListener();
    _loadInitialData(showLoading: true).then((_) => _consumeInitialWidgetRoute());
  }

  void _initWidgetRouteListener() {
    _widgetRouteChannel.setMethodCallHandler((call) async {
      if (call.method == 'onWidgetRoute') {
        final route = call.arguments as String?;
        if (route != null && route.isNotEmpty) {
          _handleWidgetRoute(route);
        }
      }
    });
  }

  Future<void> _consumeInitialWidgetRoute() async {
    try {
      final route = await _widgetRouteChannel.invokeMethod<String>('consumePendingWidgetRoute');
      if (route != null && route.isNotEmpty && mounted) {
        _handleWidgetRoute(route);
      }
    } catch (_) {}
  }

  void _handleWidgetRoute(String route) {
    if (!mounted) return;
    switch (route) {
      case 'shuffle_all':
        if (_songs.isNotEmpty) {
          audioHandler.shufflePlay(_songs);
        }
        break;
      case 'favorites':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const FavoritesScreen()),
        );
        break;
      case 'recent':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const RecentlyPlayedScreen()),
        );
        break;
      case 'stats':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const FullHistoryScreen()),
        );
        break;
    }
  }

  @override
  void dispose() {
    _songScrollController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  Future<void> _loadInitialData({bool showLoading = false}) async {
    if (showLoading) {
      setState(() => _isLoading = true);
    }
    final songs = await SongRepository.instance.getSongs(
      searchQuery: _searchQuery,
      sortBy: _sortCriteria,
      ascending: _isAscending,
    );
    final artists = await MetadataRepository.instance.getAllArtists(
      searchQuery: _searchQuery,
      sortBy: _artistSortCriteria,
      ascending: _isArtistAscending,
    );
    final albums = await MetadataRepository.instance.getAllAlbums(
      searchQuery: _searchQuery,
      sortBy: _albumSortCriteria,
      ascending: _isAlbumAscending,
    );
    final playlists = await PlaylistRepository.instance.getAllPlaylists();
    final favCount = await FavoriteRepository.instance.getFavoriteCount();
    final todayMs = await PlaybackLogRepository.instance.getTodayListeningDurationMs();

    if (!mounted) return;
    setState(() {
      _songs = songs;
      _artists = artists;
      _albums = albums;
      _playlists = playlists;
      _favoriteCount = favCount;
      _todayMinutes = todayMs ~/ 60000;
      _isLoading = false;
    });

    if (songs.isEmpty && _searchQuery.isEmpty && showLoading) {
      _triggerScan();
    }
  }

  Future<void> _refreshMoreSummary() async {
    final favCount = await FavoriteRepository.instance.getFavoriteCount();
    final todayMs = await PlaybackLogRepository.instance.getTodayListeningDurationMs();
    if (!mounted) return;
    setState(() {
      _favoriteCount = favCount;
      _todayMinutes = todayMs ~/ 60000;
    });
  }

  void _onSearchChanged(String val) {
    _searchQuery = val;
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 260), () async {
      final songs = await SongRepository.instance.getSongs(
        searchQuery: _searchQuery,
        sortBy: _sortCriteria,
        ascending: _isAscending,
      );
      final artists = await MetadataRepository.instance.getAllArtists(
        searchQuery: _searchQuery,
        sortBy: _artistSortCriteria,
        ascending: _isArtistAscending,
      );
      final albums = await MetadataRepository.instance.getAllAlbums(
        searchQuery: _searchQuery,
        sortBy: _albumSortCriteria,
        ascending: _isAlbumAscending,
      );
      if (!mounted) return;
      setState(() {
        _songs = songs;
        _artists = artists;
        _albums = albums;
      });
    });
  }

  void _scrollToLetter(String letter) {
    if (_songs.isEmpty) return;

    int targetIndex = -1;
    for (int i = 0; i < _songs.length; i++) {
      final title = _songs[i].title.trim().toUpperCase();
      if (letter == '#') {
        final code = title.isNotEmpty ? title.codeUnitAt(0) : 0;
        if (code < 65 || code > 90) {
          targetIndex = i;
          break;
        }
      } else {
        if (title.startsWith(letter)) {
          targetIndex = i;
          break;
        }
      }
    }

    if (targetIndex != -1) {
      const headerOffset = 34.0;
      const itemExtent = 72.0;

      final targetOffset = (headerOffset + (targetIndex * itemExtent))
          .clamp(0.0, _songScrollController.position.maxScrollExtent);

      _songScrollController.jumpTo(targetOffset);
    }
  }

  List<String> _getAvailableAlphabets() {
    final Set<String> chars = {};
    for (final song in _songs) {
      final first = song.title.trim().toUpperCase();
      if (first.isNotEmpty) {
        final code = first.codeUnitAt(0);
        if (code >= 65 && code <= 90) {
          chars.add(String.fromCharCode(code));
        } else {
          chars.add('#');
        }
      }
    }
    return chars.toList();
  }

  Future<void> _triggerScan() async {
    setState(() => _isScanning = true);
    try {
      final result = await MusicScannerService.instance.scanAndSyncMusic();
      await _loadInitialData();

      if (mounted) {
        final parts = <String>['${result.totalImported} lagu'];
        if (result.totalMovedRelinked > 0) {
          parts.add('${result.totalMovedRelinked} disambungkan ulang');
        }
        if (result.totalRemoved > 0) {
          parts.add('${result.totalRemoved} dihapus');
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.surfaceLightDark,
            behavior: SnackBarBehavior.floating,
            content: Text('Scan selesai: ${parts.join(' • ')}', style: const TextStyle(color: Colors.white)),
          ),
        );
      }
    } catch (_) {
      // Abaikan error minor saat scan
    } finally {
      // PASTIKAN SPINNER PASTI BERHENTI BERPUTAR
      if (mounted) setState(() => _isScanning = false);
    }
  }

  void _showSortModal() {
    if (_currentNavIndex == 1) {
      _showMetadataSortModal<ArtistSortCriteria>(
        title: 'Urutkan Artis',
        values: ArtistSortCriteria.values,
        currentCriteria: _artistSortCriteria,
        currentAscending: _isArtistAscending,
        labelOf: (c) => c.label,
        isAlphabetical: (c) => c == ArtistSortCriteria.name,
        onApply: (criteria, asc) async {
          setState(() {
            _artistSortCriteria = criteria;
            _isArtistAscending = asc;
          });
          final artists = await MetadataRepository.instance.getAllArtists(
            searchQuery: _searchQuery,
            sortBy: criteria,
            ascending: asc,
          );
          if (mounted) setState(() => _artists = artists);
        },
      );
      return;
    }

    if (_currentNavIndex == 2) {
      _showMetadataSortModal<AlbumSortCriteria>(
        title: 'Urutkan Album',
        values: AlbumSortCriteria.values,
        currentCriteria: _albumSortCriteria,
        currentAscending: _isAlbumAscending,
        labelOf: (c) => c.label,
        isAlphabetical: (c) => c == AlbumSortCriteria.name || c == AlbumSortCriteria.artist,
        onApply: (criteria, asc) async {
          setState(() {
            _albumSortCriteria = criteria;
            _isAlbumAscending = asc;
          });
          final albums = await MetadataRepository.instance.getAllAlbums(
            searchQuery: _searchQuery,
            sortBy: criteria,
            ascending: asc,
          );
          if (mounted) setState(() => _albums = albums);
        },
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surfaceDark,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SongSortModal(
        selectedCriteria: _sortCriteria,
        isAscending: _isAscending,
        onApply: (criteria, ascending) async {
          setState(() {
            _sortCriteria = criteria;
            _isAscending = ascending;
          });
          final songs = await SongRepository.instance.getSongs(
            searchQuery: _searchQuery,
            sortBy: criteria,
            ascending: ascending,
          );
          if (mounted) setState(() => _songs = songs);
        },
      ),
    );
  }

  void _showMetadataSortModal<T>({
    required String title,
    required List<T> values,
    required T currentCriteria,
    required bool currentAscending,
    required String Function(T) labelOf,
    required bool Function(T) isAlphabetical,
    required Future<void> Function(T, bool) onApply,
  }) {
    T selected = currentCriteria;
    bool ascending = currentAscending;

    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surfaceDark,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final orderLabel = isAlphabetical(selected)
              ? (ascending ? 'A ke Z' : 'Z ke A')
              : (ascending ? 'Tersedikit ke Terbanyak' : 'Terbanyak ke Tersedikit');

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
                      TextButton.icon(
                        onPressed: () {
                          setModalState(() => ascending = !ascending);
                          onApply(selected, ascending);
                        },
                        icon: Icon(
                          ascending ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
                          color: AppTheme.accentCyan,
                          size: 18,
                        ),
                        label: Text(orderLabel, style: const TextStyle(color: AppTheme.accentCyan, fontWeight: FontWeight.w600, fontSize: 13)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: values.map((c) {
                      final isSelected = c == selected;
                      return ChoiceChip(
                        label: Text(labelOf(c)),
                        selected: isSelected,
                        selectedColor: AppTheme.primaryBlue,
                        backgroundColor: AppTheme.surfaceLightDark,
                        labelStyle: TextStyle(
                          color: isSelected ? Colors.white : Colors.white70,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                          fontSize: 13,
                        ),
                        side: BorderSide(color: isSelected ? AppTheme.accentCyan : Colors.white12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        onSelected: (_) {
                          setModalState(() => selected = c);
                          onApply(selected, ascending);
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showSongOptions(SongModel song) {
    SongOptionsSheet.show(
      context: context,
      song: song,
      onRefresh: _loadInitialData,
    );
  }

  Future<void> _refreshPlaylistsOnly() async {
    final updated = await PlaylistRepository.instance.getAllPlaylists();
    if (mounted) {
      setState(() => _playlists = updated);
    }
  }

  String _formatDuration(int ms) {
    final d = Duration(milliseconds: ms);
    return '${d.inMinutes.remainder(60).toString().padLeft(2, '0')}:${d.inSeconds.remainder(60).toString().padLeft(2, '0')}';
  }

  Widget _buildAppBarTitle() {
    if (_isSearchOpen && _currentNavIndex != 4) {
      final hint = switch (_currentNavIndex) {
        1 => 'Cari nama artis...',
        2 => 'Cari album atau artis...',
        3 => 'Cari nama playlist...',
        _ => 'Cari judul, artis, album...',
      };
      return TextField(
        autofocus: true,
        onChanged: _onSearchChanged,
        style: const TextStyle(color: Colors.white, fontSize: 16),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(color: Colors.white38),
          border: InputBorder.none,
        ),
      );
    }

    return switch (_currentNavIndex) {
      1 => const Text('Artis'),
      2 => const Text('Album'),
      3 => const Text('Playlist'),
      4 => const Text('Lainnya'),
      _ => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(
                'assets/images/logo_reumenka.png',
                width: 30,
                height: 30,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 10),
            ShaderMask(
              shaderCallback: (bounds) => const LinearGradient(
                colors: [Colors.white, AppTheme.accentCyan],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ).createShader(bounds),
              blendMode: BlendMode.srcIn,
              child: const Text(
                'Reumenka',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.6,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
    };
  }

  List<Widget> _buildAppBarActions() {
    if (_currentNavIndex == 4) return const [];

    return [
      IconButton(
        tooltip: _isSearchOpen ? 'Tutup Pencarian' : 'Cari',
        icon: Icon(_isSearchOpen ? Icons.close_rounded : Icons.search_rounded),
        onPressed: () {
          setState(() {
            _isSearchOpen = !_isSearchOpen;
            if (!_isSearchOpen) {
              _searchQuery = '';
              _loadInitialData();
            }
          });
        },
      ),
      if (!_isSearchOpen && (_currentNavIndex == 0 || _currentNavIndex == 1 || _currentNavIndex == 2))
        IconButton(
          tooltip: 'Urutkan',
          icon: const Icon(Icons.sort_rounded),
          onPressed: _showSortModal,
        ),
      if (!_isSearchOpen && _currentNavIndex == 0)
        IconButton(
          tooltip: 'Pindai Ulang',
          onPressed: _isScanning ? null : _triggerScan,
          icon: _isScanning
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.accentCyan),
                )
              : const Icon(Icons.sync_rounded),
        ),
      if (!_isSearchOpen && _currentNavIndex == 3)
        IconButton(
          tooltip: 'Buat Playlist Baru',
          icon: const Icon(Icons.add_rounded, color: AppTheme.accentCyan),
          onPressed: () => SongOptionsSheet.showCreatePlaylistDialog(
            context: context,
            onCreated: _refreshPlaylistsOnly,
          ),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: _buildAppBarTitle(),
        actions: _buildAppBarActions(),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              children: [
                IndexedStack(
                  index: _currentNavIndex,
                  children: [
                    _buildAnimatedTabPage(0, _buildSongListWithAlphabet()),
                    _buildAnimatedTabPage(1, _buildArtistList()),
                    _buildAnimatedTabPage(2, _buildAlbumList()),
                    _buildAnimatedTabPage(3, _buildPlaylistList()),
                    _buildAnimatedTabPage(
                      4,
                      MoreTabView(
                        totalSongs: _songs.length,
                        totalPlaylists: _playlists.length,
                        favoriteCount: _favoriteCount,
                        todayMinutes: _todayMinutes,
                        onRefreshSummary: _refreshMoreSummary,
                      ),
                    ),
                  ],
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const ReumenkaMiniPlayer(
                        margin: EdgeInsets.fromLTRB(12, 0, 12, 6),
                      ),
                      ReumenkaCurvedNavBar(
                        currentIndex: _currentNavIndex,
                        items: _navItems,
                        onTap: (index) {
                          setState(() {
                            _currentNavIndex = index;
                            if (index == 4 && _isSearchOpen) {
                              _isSearchOpen = false;
                              _searchQuery = '';
                              _loadInitialData();
                            }
                          });
                          if (index == 4) {
                            _refreshMoreSummary();
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildAnimatedTabPage(int tabIndex, Widget child) {
    final isActive = _currentNavIndex == tabIndex;
    return IgnorePointer(
      ignoring: !isActive,
      child: AnimatedOpacity(
        opacity: isActive ? 1.0 : 0.0,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        child: AnimatedSlide(
          offset: isActive ? Offset.zero : const Offset(0, 0.015),
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          child: child,
        ),
      ),
    );
  }

  Widget _buildSongListWithAlphabet() {
    final isAlphabeticalSort = _sortCriteria == SongSortCriteria.title ||
        _sortCriteria == SongSortCriteria.artist ||
        _sortCriteria == SongSortCriteria.album;

    return Stack(
      children: [
        _buildSongList(),
        if (_songs.length > 10 && _searchQuery.isEmpty && isAlphabeticalSort)
          Positioned(
            right: 0,
            top: 8,
            bottom: 168,
            child: AlphabetScrollbar(
              availableAlphabets: _getAvailableAlphabets(),
              isReversed: !_isAscending,
              onLetterSelected: _scrollToLetter,
            ),
          ),
        if (_songs.length > 10 && _searchQuery.isEmpty && !isAlphabeticalSort)
          Positioned(
            right: 0,
            top: 8,
            bottom: 168,
            child: DraggableFastScrollbar(controller: _songScrollController),
          ),
      ],
    );
  }

  Widget _buildSongList() {
    return StreamBuilder<MediaItem?>(
      stream: audioHandler.mediaItem,
      builder: (context, mediaSnapshot) {
        final currentSongId = mediaSnapshot.data?.id;

        return CustomScrollView(
          controller: _songScrollController,
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 8.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${_songs.length} LAGU',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.2, color: AppTheme.accentCyan),
                    ),
                    Text(
                      '${_sortCriteria.label} (${_isAscending ? 'A-Z' : 'Z-A'})',
                      style: const TextStyle(fontSize: 11, color: Colors.white38),
                    ),
                  ],
                ),
              ),
            ),
            SliverFixedExtentList(
              itemExtent: 72.0,
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final song = _songs[index];
                  final isPlaying = currentSongId == song.id.toString();

                  return Column(
                    key: ValueKey('song_${song.id ?? song.mediaStoreId}'),
                    children: [
                      Expanded(
                        child: H2HSongTile(
                          song: song,
                          isPlaying: isPlaying,
                          durationText: _formatDuration(song.durationMs),
                          onOptionsTap: () => _showSongOptions(song),
                          onTap: () => audioHandler.playSongList(_songs, index),
                        ),
                      ),
                      const Divider(height: 1, thickness: 0.5, indent: 76, endIndent: 28, color: Colors.white10),
                    ],
                  );
                },
                childCount: _songs.length,
              ),
            ),
            const SliverPadding(padding: EdgeInsets.only(bottom: 175)),
          ],
        );
      },
    );
  }

  Widget _buildArtistList() {
    return _artists.isEmpty
        ? const Center(child: Text('Belum ada artis ditemukan', style: TextStyle(color: Colors.white38)))
        : ListView.separated(
            padding: const EdgeInsets.only(top: 8, bottom: 175),
            physics: const BouncingScrollPhysics(),
            itemCount: _artists.length,
            separatorBuilder: (context, index) => const Divider(height: 1, thickness: 0.5, indent: 76, color: Colors.white10),
            itemBuilder: (context, index) {
              final artist = _artists[index];
              final isH2H = H2HIdentityHelper.matchesText(artist.name);
              final durationLabel = MetadataRepository.formatTotalDuration(artist.totalDurationMs);

              return ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                leading: Stack(
                  alignment: Alignment.bottomRight,
                  children: [
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isH2H ? AppTheme.accentCyan : Colors.white12,
                          width: isH2H ? 1.5 : 1.0,
                        ),
                      ),
                      child: ClipOval(
                        child: EntityArtworkThumbnail(
                          type: EntityCoverType.artist,
                          entityKey: EntityCoverRepository.artistKey(artist.name),
                          size: 50,
                          borderRadius: BorderRadius.circular(25),
                          fallbackBuilder: (_) => SongArtworkThumbnail(
                            mediaStoreId: artist.representativeMediaStoreId,
                            filePath: artist.representativeFilePath,
                            size: 50,
                            borderRadius: 25,
                            fallbackIcon: Icons.person_rounded,
                            fallbackColor: isH2H ? AppTheme.accentCyan : Colors.white38,
                          ),
                        ),
                      ),
                    ),
                    if (isH2H)
                      Container(
                        padding: const EdgeInsets.all(2),
                        decoration: const BoxDecoration(
                          color: AppTheme.surfaceDark,
                          shape: BoxShape.circle,
                        ),
                        child: CustomPaint(
                          size: const Size(14, 14),
                          painter: H2HEmblemPainter(strokeColor: AppTheme.accentCyan, strokeWidth: 1.3),
                        ),
                      ),
                  ],
                ),
                title: Row(
                  children: [
                    Flexible(
                      child: Text(
                        artist.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: isH2H ? AppTheme.accentCyan : Colors.white,
                        ),
                      ),
                    ),
                    if (isH2H) ...[
                      const SizedBox(width: 6),
                      const Icon(Icons.verified_rounded, size: 14, color: AppTheme.accentCyan),
                    ],
                  ],
                ),
                subtitle: Text(
                  '${artist.songCount} lagu • ${artist.albumCount} album • $durationLabel',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12.5, color: Colors.white54),
                ),
                trailing: PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert_rounded, size: 19, color: Colors.white38),
                  color: AppTheme.surfaceDark,
                  onSelected: (val) async {
                    if (val == 'cover') {
                      await EntityCoverPickerSheet.show(
                        context: context,
                        type: EntityCoverType.artist,
                        entityKey: EntityCoverRepository.artistKey(artist.name),
                        displayTitle: artist.name,
                      );
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'cover',
                      child: Row(
                        children: [
                          Icon(Icons.add_photo_alternate_outlined, size: 18, color: AppTheme.accentCyan),
                          SizedBox(width: 8),
                          Text('Ubah Sampul Artis'),
                        ],
                      ),
                    ),
                  ],
                ),
                onLongPress: () => EntityCoverPickerSheet.show(
                  context: context,
                  type: EntityCoverType.artist,
                  entityKey: EntityCoverRepository.artistKey(artist.name),
                  displayTitle: artist.name,
                ),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (ctx) => ArtistDetailScreen(artist: artist)),
                  );
                },
              );
            },
          );
  }

  Widget _buildAlbumList() {
    return _albums.isEmpty
        ? const Center(child: Text('Belum ada album ditemukan', style: TextStyle(color: Colors.white38)))
        : GridView.builder(
            padding: const EdgeInsets.only(left: 16, right: 16, top: 12, bottom: 175),
            physics: const BouncingScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              childAspectRatio: 0.77,
              crossAxisSpacing: 14,
              mainAxisSpacing: 14,
            ),
            itemCount: _albums.length,
            itemBuilder: (context, index) {
              final album = _albums[index];
              final isH2H = H2HIdentityHelper.matchesText(album.artist) || H2HIdentityHelper.matchesText(album.name);
              final durationLabel = MetadataRepository.formatTotalDuration(album.totalDurationMs);

              return InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (ctx) => AlbumDetailScreen(album: album)),
                  );
                },
                onLongPress: () => EntityCoverPickerSheet.show(
                  context: context,
                  type: EntityCoverType.album,
                  entityKey: EntityCoverRepository.albumKey(album.name, album.artist),
                  displayTitle: album.name,
                ),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceLightDark,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isH2H ? AppTheme.accentCyan.withAlpha(110) : Colors.white12,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            width: double.infinity,
                            color: AppTheme.surfaceDark,
                            child: EntityArtworkThumbnail(
                              type: EntityCoverType.album,
                              entityKey: EntityCoverRepository.albumKey(album.name, album.artist),
                              size: 160,
                              borderRadius: BorderRadius.circular(12),
                              fallbackBuilder: (_) => FutureBuilder<Uint8List?>(
                                future: MusicScannerService.instance.getSongThumbnail(
                                  album.representativeMediaStoreId,
                                  filePath: album.representativeFilePath,
                                ),
                                builder: (context, art) {
                                  if (art.hasData && art.data != null) {
                                    return Image.memory(
                                      art.data!,
                                      fit: BoxFit.cover,
                                      cacheWidth: 320,
                                      cacheHeight: 320,
                                      gaplessPlayback: true,
                                    );
                                  }
                                  return const Icon(Icons.album_rounded, size: 48, color: Colors.white24);
                                },
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        album.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.white),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        album.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11, color: AppTheme.accentCyan),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${album.songCount} lagu • $durationLabel',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11, color: Colors.white38),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
  }

  Widget _buildPlaylistList() {
    final trimmedQuery = _searchQuery.trim().toLowerCase();
    final filteredPlaylists = trimmedQuery.isEmpty
        ? _playlists
        : _playlists.where((pl) => pl.name.toLowerCase().contains(trimmedQuery)).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: InkWell(
            onTap: () => SongOptionsSheet.showCreatePlaylistDialog(
              context: context,
              onCreated: _refreshPlaylistsOnly,
            ),
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: AppTheme.surfaceLightDark,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white12),
              ),
              child: const Row(
                children: [
                  Icon(Icons.add_circle_rounded, color: AppTheme.accentCyan, size: 28),
                  SizedBox(width: 14),
                  Text('Buat Playlist Baru', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white)),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: filteredPlaylists.isEmpty
              ? Center(
                  child: Text(
                    trimmedQuery.isEmpty ? 'Belum ada playlist' : 'Playlist tidak ditemukan',
                    style: const TextStyle(color: Colors.white38),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 175),
                  itemCount: filteredPlaylists.length,
                  itemBuilder: (context, i) {
                    final pl = filteredPlaylists[i];
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                      leading: EntityArtworkThumbnail(
                        type: EntityCoverType.playlist,
                        entityKey: EntityCoverRepository.playlistKey(pl.id),
                        size: 48,
                        borderRadius: BorderRadius.circular(12),
                        fallbackBuilder: (_) => Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: AppTheme.surfaceLightDark,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.queue_music_rounded, color: AppTheme.primaryBlue, size: 26),
                        ),
                      ),
                      title: Text(pl.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                      subtitle: Text('${pl.songCount} lagu', style: const TextStyle(color: Colors.white54, fontSize: 13)),
                      trailing: PopupMenuButton<String>(
                        icon: const Icon(Icons.more_vert_rounded, color: Colors.white38),
                        color: AppTheme.surfaceDark,
                        onSelected: (val) async {
                          if (val == 'cover') {
                            await EntityCoverPickerSheet.show(
                              context: context,
                              type: EntityCoverType.playlist,
                              entityKey: EntityCoverRepository.playlistKey(pl.id),
                              displayTitle: pl.name,
                            );
                            await _refreshPlaylistsOnly();
                          } else if (val == 'rename') {
                            await SongOptionsSheet.showRenamePlaylistDialog(
                              context: context,
                              playlist: pl,
                              onRenamed: _refreshPlaylistsOnly,
                            );
                          } else if (val == 'delete') {
                            await PlaylistRepository.instance.deletePlaylist(pl.id);
                            await _refreshPlaylistsOnly();
                          }
                        },
                        itemBuilder: (ctx) => [
                          const PopupMenuItem(value: 'cover', child: Text('Ubah Sampul Playlist')),
                          const PopupMenuItem(value: 'rename', child: Text('Ganti Nama Playlist')),
                          const PopupMenuItem(value: 'delete', child: Text('Hapus Playlist', style: TextStyle(color: Colors.redAccent))),
                        ],
                      ),
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(builder: (ctx) => PlaylistDetailScreen(playlist: pl)),
                        );
                        await _refreshPlaylistsOnly();
                      },
                    );
                  },
                ),
        ),
      ],
    );
  }
}