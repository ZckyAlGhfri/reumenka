import 'package:flutter/material.dart';
import 'package:reumenka/core/theme/app_theme.dart';
import 'package:reumenka/data/repositories/stats_repository.dart';
import 'package:reumenka/presentation/widgets/user_profile_dialog.dart';
import 'package:reumenka/services/backup_service.dart';
import 'package:reumenka/services/music_scanner_service.dart';
import 'package:reumenka/services/session_tracking_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String _userName = '';
  StatsLanguage _statsLanguage = StatsLanguage.id;
  int _minDurationMs = 30000;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final results = await Future.wait([
      StatsRepository.instance.getUserDisplayName(),
      StatsRepository.instance.getStatsLanguage(),
      SessionTrackingService.instance.getMinDurationMs(),
    ]);
    if (!mounted) return;
    setState(() {
      _userName = results[0] as String;
      _statsLanguage = results[1] as StatsLanguage;
      _minDurationMs = results[2] as int;
      _isLoading = false;
    });
  }

  Future<void> _editName() async {
    final updated = await showUserNameEditDialog(
      context,
      currentName: _userName,
    );
    if (!mounted || updated == null) return;
    setState(() => _userName = updated);
  }

  Future<void> _setLanguage(StatsLanguage lang) async {
    await StatsRepository.instance.setStatsLanguage(lang);
    if (!mounted) return;
    setState(() => _statsLanguage = lang);
  }

  Future<void> _setMinDuration(int ms) async {
    await SessionTrackingService.instance.setMinDurationMs(ms);
    if (!mounted) return;
    setState(() => _minDurationMs = ms);
  }

  void _clearImageCache() {
    MusicScannerService.instance.clearArtworkCache();
    PaintingBinding.instance.imageCache.clear();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Cache sampul memori berhasil dibersihkan.'),
      ),
    );
  }

  Future<void> _exportBackup() async {
    final res = await BackupService.instance.exportBackup();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(res.message)),
    );
  }

  Future<void> _restoreBackup() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceDark,
        title: const Text('Pulihkan Data Backup?'),
        content: const Text(
          'Statistik, Playlist, Favorit, Profil, dan Sampul Kustom akan dipulihkan dari file backup di Music/Reumenka/Backup.',
          style: TextStyle(color: Colors.white70, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal', style: TextStyle(color: Colors.white60)),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppTheme.primaryBlue),
            child: const Text('Pulihkan'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    final res = await BackupService.instance.restoreBackup();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(res.message)),
    );
    if (res.isSuccess) {
      await _loadSettings();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bgDark,
      appBar: AppBar(
        backgroundColor: AppTheme.bgDark,
        elevation: 0,
        title: const Text(
          'Pengaturan',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 19),
        ),
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppTheme.accentCyan),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
              children: [
                _buildCard(
                  icon: Icons.person_outline_rounded,
                  iconColor: AppTheme.accentCyan,
                  title: 'Nama Profil Pendengar',
                  subtitle: _userName.isEmpty
                      ? 'Belum diisi (sapaan tampil netral)'
                      : _userName,
                  trailing: const Icon(
                    Icons.edit_rounded,
                    size: 18,
                    color: Colors.white54,
                  ),
                  onTap: _editName,
                ),
                const SizedBox(height: 12),

                // Bahasa Default Reumenka Stats
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceDark,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.06),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.translate_rounded,
                            color: Color(0xFF60A5FA),
                            size: 20,
                          ),
                          SizedBox(width: 10),
                          Text(
                            'Bahasa Default Reumenka Stats',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 14.5,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: StatsLanguage.values.map((lang) {
                          final active = lang == _statsLanguage;
                          return Expanded(
                            child: Padding(
                              padding: EdgeInsets.only(
                                right: lang == StatsLanguage.id ? 6 : 0,
                                left: lang == StatsLanguage.en ? 6 : 0,
                              ),
                              child: OutlinedButton(
                                onPressed: () => _setLanguage(lang),
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: active
                                      ? AppTheme.primaryBlue.withValues(alpha: 0.30)
                                      : Colors.transparent,
                                  side: BorderSide(
                                    color: active
                                        ? AppTheme.accentCyan
                                        : Colors.white12,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                child: Text(
                                  lang.displayName,
                                  style: TextStyle(
                                    color: active ? Colors.white : Colors.white60,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Batas Minimum Durasi Catat Statistik
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceDark,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.06),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.timer_outlined,
                            color: Color(0xFF34D399),
                            size: 20,
                          ),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Minimal Durasi Catat Statistik',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 14.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Lagu hanya masuk jurnal Statistik jika didengar minimal selama durasi ini (agar skip cepat tidak mengotori data).',
                        style: TextStyle(
                          color: Colors.white54,
                          fontSize: 11.5,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        children: [15000, 30000, 45000, 60000].map((ms) {
                          final active = _minDurationMs == ms;
                          return ChoiceChip(
                            label: Text('${ms ~/ 1000} detik'),
                            selected: active,
                            onSelected: (_) => _setMinDuration(ms),
                            selectedColor: AppTheme.accentCyan,
                            backgroundColor: AppTheme.bgDark,
                            labelStyle: TextStyle(
                              color: active ? AppTheme.bgDark : Colors.white70,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                            showCheckmark: false,
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                _buildCard(
                  icon: Icons.cleaning_services_outlined,
                  iconColor: Colors.amberAccent,
                  title: 'Bersihkan Cache Sampul Memori',
                  subtitle: 'Segarkan tampilan thumbnail jika ada sampul yang belum berubah',
                  onTap: _clearImageCache,
                ),
                const SizedBox(height: 12),

                _buildCard(
                  icon: Icons.backup_outlined,
                  iconColor: AppTheme.accentCyan,
                  title: 'Backup Data Statistik & Playlist',
                  subtitle: 'Simpan salinan aman ke Music/Reumenka/Backup',
                  onTap: _exportBackup,
                ),
                const SizedBox(height: 12),

                _buildCard(
                  icon: Icons.restore_page_outlined,
                  iconColor: const Color(0xFF34D399),
                  title: 'Pulihkan Data dari Backup',
                  subtitle: 'Muat ulang Statistik, Playlist & Favorit setelah install ulang',
                  onTap: _restoreBackup,
                ),
              ],
            ),
    );
  }

  Widget _buildCard({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    Widget? trailing,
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
            border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: iconColor, size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
        ),
      ),
    );
  }
}
