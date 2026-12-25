import 'package:flutter/material.dart';
import 'package:reumenka/core/theme/app_theme.dart';
import 'package:reumenka/data/repositories/history_repository.dart';
import 'package:reumenka/main.dart';
import 'package:reumenka/presentation/screens/full_history_screen.dart';
import 'package:reumenka/presentation/widgets/reumenka_mini_player.dart';
import 'package:reumenka/presentation/widgets/song_artwork_thumbnail.dart';
import 'package:reumenka/presentation/widgets/song_options_sheet.dart';
import 'package:reumenka/services/music_scanner_service.dart';

class RecentlyPlayedScreen extends StatefulWidget {
  const RecentlyPlayedScreen({super.key});

  @override
  State<RecentlyPlayedScreen> createState() => _RecentlyPlayedScreenState();
}

class _RecentlyPlayedScreenState extends State<RecentlyPlayedScreen> {
  List<RecentlyPlayedItem> _historyItems = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadHistory(showLoading: true);
  }

  Future<void> _loadHistory({bool showLoading = false}) async {
    if (showLoading) setState(() => _isLoading = true);
    final items = await HistoryRepository.instance.getRecentlyPlayed();
    MusicScannerService.instance.registerSongPaths(items.map((e) => e.song).toList());
    if (mounted) {
      setState(() {
        _historyItems = items;
        _isLoading = false;
      });
    }
  }

  String _formatTimeAgo(int timestampSec) {
    final nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final diff = nowSec - timestampSec;

    if (diff < 60) return 'Baru saja';
    if (diff < 3600) return '${diff ~/ 60} mnt lalu';
    if (diff < 86400) return '${diff ~/ 3600} jam lalu';
    return '${diff ~/ 86400} hari lalu';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bgDark,
      appBar: AppBar(
        title: const Text('Terakhir Diputar'),
        actions: [
          IconButton(
            tooltip: 'Lihat Statistik & Riwayat',
            icon: const Icon(Icons.bar_chart_rounded, color: AppTheme.accentCyan),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (ctx) => const FullHistoryScreen()),
              );
            },
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              children: [
                _historyItems.isEmpty
                    ? _buildEmptyState()
                    : ListView.separated(
                        padding: const EdgeInsets.only(top: 8, bottom: 100),
                        physics: const BouncingScrollPhysics(),
                        itemCount: _historyItems.length,
                        separatorBuilder: (context, index) => const Divider(
                          height: 1,
                          thickness: 0.5,
                          indent: 76,
                          color: Colors.white10,
                        ),
                        itemBuilder: (context, index) {
                          final item = _historyItems[index];
                          final song = item.song;

                          return ListTile(
                            contentPadding: const EdgeInsets.only(left: 20, right: 8, top: 4, bottom: 4),
                            leading: SongArtworkThumbnail(
                              mediaStoreId: song.mediaStoreId,
                              filePath: song.filePath,
                              dateModified: song.dateModified,
                              size: 48,
                              borderRadius: 10,
                            ),
                            title: Text(
                              song.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Colors.white),
                            ),
                            subtitle: Text(
                              '${song.artist} • ${_formatTimeAgo(item.playedAt)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13, color: Colors.white54),
                            ),
                            trailing: IconButton(
                              icon: const Icon(Icons.more_vert_rounded, color: Colors.white38, size: 20),
                              onPressed: () => SongOptionsSheet.show(
                                context: context,
                                song: song,
                                onRefresh: _loadHistory,
                              ),
                            ),
                            onTap: () {
                              final songs = _historyItems.map((e) => e.song).toList();
                              audioHandler.playSongList(songs, index);
                            },
                          );
                        },
                      ),
                const Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: ReumenkaMiniPlayer(),
                ),
              ],
            ),
    );
  }

  Widget _buildEmptyState() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.history_rounded, size: 64, color: Colors.white24),
          SizedBox(height: 16),
          Text('Belum Ada Riwayat Pemutaran', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          SizedBox(height: 8),
          Text(
            'Lagu yang Anda putar akan otomatis tercatat di sini.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: Colors.white54),
          ),
        ],
      ),
    );
  }
}
