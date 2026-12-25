import 'package:flutter/material.dart';
import 'package:reumenka/core/theme/app_theme.dart';
import 'package:reumenka/data/repositories/stats_repository.dart';
import 'package:reumenka/presentation/screens/favorites_screen.dart';
import 'package:reumenka/presentation/screens/full_history_screen.dart';
import 'package:reumenka/presentation/screens/guide_screen.dart';
import 'package:reumenka/presentation/screens/recently_played_screen.dart';
import 'package:reumenka/presentation/screens/settings_screen.dart';
import 'package:reumenka/presentation/widgets/user_profile_dialog.dart';

class MoreTabView extends StatefulWidget {
  final int totalSongs;
  final int totalPlaylists;
  final int favoriteCount;
  final int todayMinutes;
  final VoidCallback onRefreshSummary;

  const MoreTabView({
    super.key,
    required this.totalSongs,
    required this.totalPlaylists,
    required this.favoriteCount,
    required this.todayMinutes,
    required this.onRefreshSummary,
  });

  @override
  State<MoreTabView> createState() => _MoreTabViewState();
}

class _MoreTabViewState extends State<MoreTabView> {
  String _userName = '';

  @override
  void initState() {
    super.initState();
    _loadUserName();
  }

  Future<void> _loadUserName() async {
    final name = await StatsRepository.instance.getUserDisplayName();
    if (!mounted) return;
    setState(() => _userName = name);
  }

  Future<void> _editUserName() async {
    final updated = await showUserNameEditDialog(
      context,
      currentName: _userName,
    );
    if (!mounted || updated == null) return;
    setState(() => _userName = updated);
  }

  @override
  Widget build(BuildContext context) {
    final hasName = _userName.trim().isNotEmpty;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 140),
      children: [
        // Kartu Identitas Reumenka & Profil Singkat
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF0E1D38), Color(0xFF132D58)],
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: AppTheme.accentCyan.withValues(alpha: 0.22),
            ),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.asset(
                  'assets/images/logo_reumenka.png',
                  width: 52,
                  height: 52,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(
                    width: 52,
                    height: 52,
                    color: AppTheme.primaryBlue,
                    child: const Icon(Icons.music_note_rounded, color: Colors.white),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hasName ? 'Hai, $_userName' : 'Reumenka',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${widget.totalSongs} lagu • ${widget.totalPlaylists} playlist',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              InkWell(
                onTap: _editUserName,
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.accentCyan.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: AppTheme.accentCyan.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.edit_rounded,
                        size: 14,
                        color: AppTheme.accentCyan,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        hasName ? 'Profil' : 'Isi Nama',
                        style: const TextStyle(
                          color: AppTheme.accentCyan,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // 1. Menu Favorit
        _buildMenuCard(
          context: context,
          icon: Icons.favorite_rounded,
          iconColor: Colors.pinkAccent,
          title: 'Favorit',
          subtitle: widget.favoriteCount > 0
              ? '${widget.favoriteCount} lagu tersimpan'
              : 'Lagu-lagu kesukaan Anda',
          onTap: () async {
            await Navigator.push(
              context,
              MaterialPageRoute(builder: (ctx) => const FavoritesScreen()),
            );
            widget.onRefreshSummary();
          },
        ),
        const SizedBox(height: 12),

        // 2. Menu Terakhir Diputar
        _buildMenuCard(
          context: context,
          icon: Icons.history_rounded,
          iconColor: AppTheme.accentCyan,
          title: 'Terakhir Diputar',
          subtitle: '10 lagu yang terakhir Anda dengarkan',
          onTap: () async {
            await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (ctx) => const RecentlyPlayedScreen(),
              ),
            );
            widget.onRefreshSummary();
          },
        ),
        const SizedBox(height: 12),

        // 3. Menu Statistik (Rumah Data Mentah & Reumenka Stats)
        _buildMenuCard(
          context: context,
          icon: Icons.bar_chart_rounded,
          iconColor: const Color(0xFF38BDF8),
          title: 'Statistik',
          subtitle:
              'Hari ini: ${widget.todayMinutes} menit • Data & Reumenka Stats',
          badgeText: 'Reumenka Stats',
          onTap: () async {
            await Navigator.push(
              context,
              MaterialPageRoute(builder: (ctx) => const FullHistoryScreen()),
            );
            await _loadUserName();
            widget.onRefreshSummary();
          },
        ),
        const SizedBox(height: 12),

        // 4. Menu Panduan Penggunaan
        _buildMenuCard(
          context: context,
          icon: Icons.menu_book_rounded,
          iconColor: const Color(0xFF34D399),
          title: 'Panduan',
          subtitle: 'Tips rapikan MP3, detik Reff, lirik & widget HP',
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (ctx) => const GuideScreen()),
            );
          },
        ),
        const SizedBox(height: 12),

        // 5. Menu Pengaturan Ringkas
        _buildMenuCard(
          context: context,
          icon: Icons.tune_rounded,
          iconColor: Colors.amberAccent,
          title: 'Pengaturan',
          subtitle: 'Profil, bahasa Stats & durasi catat statistik',
          onTap: () async {
            await Navigator.push(
              context,
              MaterialPageRoute(builder: (ctx) => const SettingsScreen()),
            );
            await _loadUserName();
            widget.onRefreshSummary();
          },
        ),
      ],
    );
  }

  Widget _buildMenuCard({
    required BuildContext context,
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    String? badgeText,
    required VoidCallback onTap,
  }) {
    return Material(
      color: AppTheme.surfaceDark,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.06),
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: iconColor, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (badgeText != null) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF1D4ED8), Color(0xFF06B6D4)],
                              ),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              badgeText,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: Colors.white54,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
