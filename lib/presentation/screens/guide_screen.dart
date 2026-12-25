import 'package:flutter/material.dart';
import 'package:reumenka/core/theme/app_theme.dart';

class GuideScreen extends StatelessWidget {
  const GuideScreen({super.key});

  static const List<_GuideSection> _sections = [
    _GuideSection(
      icon: Icons.edit_note_rounded,
      accent: AppTheme.accentCyan,
      title: 'Merapikan Metadata & Tahun Rilis (.mp3)',
      summary: 'Agar tab Artis, Album, Genre Explorer & Listening Age akurat.',
      points: [
        'Tekan ikon ⋮ pada lagu lalu pilih "Edit Metadata Musik" untuk menulis Judul, Artis, Album, Genre, dan Tahun Rilis secara permanen ke dalam file .mp3 fisik.',
        'Isi Tahun Rilis sesuai kapan lagu tersebut dirilis (bukan kapan diunduh) agar Babak "Usia Jiwa Musik" di Reumenka Stats menampilkan era musikmu dengan tepat.',
        'Isi kolom Genre secara konsisten (misal: K-Pop, R&B, Ballad) untuk mengaktifkan Babak "Eksplorasi Genre Interaktif".',
        'Saat menamai file lewat "Ubah Nama File", cukup pakai judul lagunya saja agar rapi, lalu masukkan nama penyanyi/grup di kolom Artis.',
      ],
    ),
    _GuideSection(
      icon: Icons.folder_copy_rounded,
      accent: Color(0xFF60A5FA),
      title: 'Mengelola Folder & Smart Sync',
      summary: 'Pindahkan file tanpa takut favorit, playlist, atau editan hilang.',
      points: [
        'Gunakan menu "Pindahkan File" untuk merapikan lagu ke direktori Music atau subfolder pilihanmu langsung dari Reumenka.',
        'Jika kamu memindahkan atau mengganti nama file dari File Manager luar, tekan tombol Refresh di pojok kanan atas—Reumenka akan menyambungkannya kembali lewat sidik jari audio.',
      ],
    ),
    _GuideSection(
      icon: Icons.image_rounded,
      accent: Color(0xFFF472B6),
      title: 'Sampul Lagu, Artis, Album & Playlist',
      summary: 'Personalisasi tampilan visual pemutar & Reumenka Stats.',
      points: [
        'Lagu (.mp3) mendukung tanam sampul permanen ke file atau kembali ke sampul default.',
        'Artis, Album, dan Playlist kini memiliki sampul kustom tersendiri: ketuk ikon gambar di pojok kanan halaman detailnya, atau tekan-tahan / menu ⋮ pada daftar.',
        'Playlist tanpa sampul kustom otomatis menampilkan kolase 4 sampul lagu di Reumenka Stats.',
      ],
    ),
    _GuideSection(
      icon: Icons.lyrics_rounded,
      accent: Color(0xFF34D399),
      title: 'LRC Studio & Penandaan Awal Reff',
      summary: 'Buat lirik sinkron dan atur cuplikan Reff untuk Reumenka Stats.',
      points: [
        'Di layar Now Playing, buka menu LRC Studio untuk menandai waktu lirik (.lrc) dengan tombol MARK.',
        'Tekan titik 3 di sebelah kanan baris lirik untuk Edit Teks, Insert Baris (atas/bawah), Hapus Baris, atau "Tandai Awal Reff".',
        'Kamu juga bisa mengatur detik Reff lagu apa pun lewat menu ⋮ lagu → "Atur Detik Reff (Stats)". Jika dikosongkan, sistem otomatis mencari bait berulang dari .lrc atau melompat ke 35% durasi lagu.',
      ],
    ),
    _GuideSection(
      icon: Icons.ios_share_rounded,
      accent: Color(0xFFFBBF24),
      title: 'Bagikan Lagu & Lirik ke InstaStory',
      summary: 'Pilih baris berurutan, lewati non-lirik, dan pilih 16 tema.',
      points: [
        'Di pemilih lirik, pilih baris pertama lalu baris akhir untuk menandai hingga 8 baris berurutan.',
        'Gunakan tombol "Skip / Non-Lirik" pada baris seperti "..." atau intro agar tidak ikut terhitung kuota baris.',
        'Tersedia 16 tema (8 Gradien & 8 Ornamen/Tekstur) yang bisa digeser pada layar pratinjau.',
      ],
    ),
    _GuideSection(
      icon: Icons.auto_awesome_rounded,
      accent: AppTheme.accentCyan,
      title: 'Menjelajahi Reumenka Stats (15 Babak)',
      summary: 'Kendali penuh tanpa terburu-buru.',
      points: [
        'Pilih periode (7 Hari, 1 Bulan, 3 Bulan, 6 Bulan, 1 Tahun, Semua) di halaman Statistik lalu tekan "Putar".',
        'Ketuk sisi kanan layar untuk lanjut ke babak berikutnya, sisi kiri untuk mundur, atau tahan layar untuk menyembunyikan teks HUD.',
        'Tombol "Bagikan Slide Ini" muncul otomatis setelah animasi babak selesai agar layar tetap bersih.',
      ],
    ),
    _GuideSection(
      icon: Icons.widgets_rounded,
      accent: Color(0xFFA78BFA),
      title: 'Widget Layar Utama Android (4×1 & 4×2)',
      summary: 'Putar lagu & akses cepat langsung dari beranda HP.',
      points: [
        'Tekan-tahan ruang kosong di layar beranda Android → pilih Widget → cari Reumenka.',
        'Widget 4×1 berisi mini player ringkas; Widget 4×2 menambahkan pintasan cepat ke Acak Semua, Favorit, Riwayat, dan Statistik.',
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bgDark,
      appBar: AppBar(
        backgroundColor: AppTheme.bgDark,
        elevation: 0,
        title: const Text(
          'Panduan Reumenka',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 19),
        ),
      ),
      body: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        physics: const BouncingScrollPhysics(),
        itemCount: _sections.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final section = _sections[index];
          return Container(
            decoration: BoxDecoration(
              color: AppTheme.surfaceDark,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
            ),
            child: Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                initiallyExpanded: index == 0,
                tilePadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                leading: Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: section.accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(section.icon, color: section.accent, size: 20),
                ),
                title: Text(
                  section.title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  section.summary,
                  style: const TextStyle(
                    color: Colors.white54,
                    fontSize: 11.5,
                  ),
                ),
                iconColor: AppTheme.accentCyan,
                collapsedIconColor: Colors.white54,
                children: section.points
                    .map(
                      (pt) => Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Container(
                                width: 5,
                                height: 5,
                                decoration: BoxDecoration(
                                  color: section.accent,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                pt,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12.8,
                                  height: 1.45,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _GuideSection {
  final IconData icon;
  final Color accent;
  final String title;
  final String summary;
  final List<String> points;

  const _GuideSection({
    required this.icon,
    required this.accent,
    required this.title,
    required this.summary,
    required this.points,
  });
}
