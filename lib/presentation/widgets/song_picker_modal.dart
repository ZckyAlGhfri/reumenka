import 'dart:async';
import 'package:flutter/material.dart';
import 'package:reumenka/core/theme/app_theme.dart';
import 'package:reumenka/data/models/song_model.dart';
import 'package:reumenka/data/repositories/playlist_repository.dart';
import 'package:reumenka/data/repositories/song_repository.dart';

class SongPickerModal extends StatefulWidget {
  final int playlistId;
  final String playlistName;
  final VoidCallback onSongsAdded;

  const SongPickerModal({
    super.key,
    required this.playlistId,
    required this.playlistName,
    required this.onSongsAdded,
  });

  @override
  State<SongPickerModal> createState() => _SongPickerModalState();
}

class _SongPickerModalState extends State<SongPickerModal> {
  List<SongModel> _allSongs = [];
  final Set<int> _selectedSongIds = {};
  bool _isLoading = true;
  String _searchQuery = '';
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    _loadAvailableSongs();
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadAvailableSongs([String query = '']) async {
    setState(() => _isLoading = true);

    // Ambil lagu yang belum ada di playlist ini
    final currentPlaylistSongs = await PlaylistRepository.instance.getSongsInPlaylist(widget.playlistId);
    final existingIds = currentPlaylistSongs.map((s) => s.id).toSet();

    final all = await SongRepository.instance.getSongs(searchQuery: query);
    final available = all.where((s) => !existingIds.contains(s.id)).toList();

    setState(() {
      _allSongs = available;
      _isLoading = false;
    });
  }

  void _onSearchChanged(String val) {
    _searchQuery = val;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      _loadAvailableSongs(_searchQuery);
    });
  }

  void _toggleSelectAll() {
    setState(() {
      if (_selectedSongIds.length == _allSongs.length) {
        _selectedSongIds.clear();
      } else {
        _selectedSongIds.clear();
        for (final song in _allSongs) {
          if (song.id != null) _selectedSongIds.add(song.id!);
        }
      }
    });
  }

  Future<void> _addSelectedSongs() async {
    if (_selectedSongIds.isEmpty) return;

    for (final songId in _selectedSongIds) {
      await PlaylistRepository.instance.addSongToPlaylist(widget.playlistId, songId);
    }

    widget.onSongsAdded();
    if (mounted) Navigator.pop(context);
  }

  String _formatDuration(int ms) {
    final d = Duration(milliseconds: ms);
    return '${d.inMinutes.remainder(60).toString().padLeft(2, '0')}:${d.inSeconds.remainder(60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bgDark,
      appBar: AppBar(
        title: Text('Pilih Lagu untuk ${widget.playlistName}'),
        actions: [
          TextButton(
            onPressed: _allSongs.isEmpty ? null : _toggleSelectAll,
            child: Text(
              _selectedSongIds.length == _allSongs.length && _allSongs.isNotEmpty
                  ? 'Batal Pilih'
                  : 'Pilih Semua',
              style: const TextStyle(color: AppTheme.accentCyan, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Kolom Pencarian Cepat
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: TextField(
              onChanged: _onSearchChanged,
              style: const TextStyle(color: Colors.white, fontSize: 14),
              decoration: InputDecoration(
                hintText: 'Cari judul, artis, atau album...',
                hintStyle: const TextStyle(color: Colors.white38, fontSize: 14),
                prefixIcon: const Icon(Icons.search_rounded, color: Colors.white38, size: 20),
                filled: true,
                fillColor: AppTheme.surfaceLightDark,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
              ),
            ),
          ),

          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _allSongs.isEmpty
                    ? const Center(child: Text('Semua lagu sudah ada di playlist ini', style: TextStyle(color: Colors.white38)))
                    : ListView.separated(
                        physics: const BouncingScrollPhysics(),
                        itemCount: _allSongs.length,
                        separatorBuilder: (context, index) => const Divider(height: 1, thickness: 0.5, indent: 64, color: Colors.white10),
                        itemBuilder: (context, index) {
                          final song = _allSongs[index];
                          final isChecked = _selectedSongIds.contains(song.id);

                          return CheckboxListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                            activeColor: AppTheme.primaryBlue,
                            checkColor: Colors.white,
                            value: isChecked,
                            title: Text(
                              song.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.white),
                            ),
                            subtitle: Text(
                              '${song.artist} • ${_formatDuration(song.durationMs)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12, color: Colors.white54),
                            ),
                            onChanged: (bool? val) {
                              setState(() {
                                if (val == true && song.id != null) {
                                  _selectedSongIds.add(song.id!);
                                } else {
                                  _selectedSongIds.remove(song.id);
                                }
                              });
                            },
                          );
                        },
                      ),
          ),

          // Tombol Tambahkan X Lagu
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _selectedSongIds.isEmpty ? null : _addSelectedSongs,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.primaryBlue,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: Text(
                    'Tambahkan (${_selectedSongIds.length}) Lagu',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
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