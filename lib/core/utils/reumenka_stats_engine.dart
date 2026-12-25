import 'package:flutter/material.dart';
import 'package:reumenka/core/utils/h2h_identity_helper.dart';
import 'package:reumenka/data/repositories/stats_repository.dart';

class AdaptiveGreeting {
  final String eyebrow;
  final String headline;
  final String subheadline;
  final String periodBadge;

  const AdaptiveGreeting({
    required this.eyebrow,
    required this.headline,
    required this.subheadline,
    required this.periodBadge,
  });
}

class ListenerPersona {
  final String title;
  final String subtitle;
  final String description;
  final IconData icon;
  final List<Color> gradientColors;

  const ListenerPersona({
    required this.title,
    required this.subtitle,
    required this.description,
    required this.icon,
    required this.gradientColors,
  });
}

class TimeWindowSummary {
  final String label;
  final String shortTag;
  final String description;
  final IconData icon;
  final Color accentColor;

  const TimeWindowSummary({
    required this.label,
    required this.shortTag,
    required this.description,
    required this.icon,
    required this.accentColor,
  });
}

class ListeningAgeSummary {
  final int averageYear;
  final int musicalAge;
  final String eraTitle;
  final String description;

  const ListeningAgeSummary({
    required this.averageYear,
    required this.musicalAge,
    required this.eraTitle,
    required this.description,
  });
}

class ReumenkaStatsEngine {
  static AdaptiveGreeting buildAdaptiveGreeting({
    required String userName,
    required StatsSummary summary,
    StatsLanguage language = StatsLanguage.id,
    DateTime? nowOverride,
  }) {
    final now = nowOverride ?? DateTime.now();
    final hour = now.hour;
    final cleanName = userName.trim();
    final hasName = cleanName.isNotEmpty;
    final isEn = language == StatsLanguage.en;

    String eyebrow;
    if (hour >= 4 && hour < 11) {
      eyebrow = 'MORNING RECAP';
    } else if (hour >= 11 && hour < 15) {
      eyebrow = 'MIDDAY VIBE';
    } else if (hour >= 15 && hour < 19) {
      eyebrow = 'GOLDEN HOUR';
    } else if (hour >= 19 && hour < 23) {
      eyebrow = 'NIGHT SESSION';
    } else {
      eyebrow = 'LATE NIGHT ECHOES';
    }

    final periodShort = summary.period.fullLabelFor(language).toLowerCase();
    final topArtist =
        summary.topArtists.isNotEmpty ? summary.topArtists.first.artist : '';
    final isH2H = topArtist.isNotEmpty && H2HIdentityHelper.matchesText(topArtist);

    final String headline;
    if (isEn) {
      headline = hasName
          ? 'Buckle up, $cleanName.'
          : 'Ready to rewind?';
    } else {
      headline = hasName
          ? 'Siap-siap, $cleanName.'
          : 'Siap lihat kilas balikmu?';
    }

    final String subheadline;
    if (!summary.hasData) {
      subheadline = isEn
          ? 'Play a few tracks first, then come back to unwrap your story.'
          : 'Putar beberapa lagu dulu, lalu balik lagi ke sini untuk melihat ceritamu.';
    } else if (isH2H) {
      subheadline = isEn
          ? 'Across the $periodShort, $topArtist quietly became the soundtrack of your days.'
          : 'Selama $periodShort, lagu-lagu $topArtist jadi teman setia yang paling sering nemenin hari-harimu.';
    } else {
      subheadline = isEn
          ? 'Over the $periodShort, your music left a trail worth replaying.'
          : 'Selama $periodShort, tiap lagu yang kamu putar punya cerita tersendiri.';
    }

    return AdaptiveGreeting(
      eyebrow: eyebrow,
      headline: headline,
      subheadline: subheadline,
      periodBadge: summary.period.dateRangeTextFor(language),
    );
  }

  static TimeWindowSummary describePeakHour(
    int peakHour, {
    StatsLanguage language = StatsLanguage.id,
  }) {
    final isEn = language == StatsLanguage.en;
    if (peakHour >= 5 && peakHour < 11) {
      return TimeWindowSummary(
        label: isEn ? 'Morning (05:00 – 10:59)' : 'Pagi Hari (05.00 – 10.59)',
        shortTag: 'Morning Booster',
        description: isEn
            ? 'You love kickstarting the morning with tracks that set your mood right.'
            : 'Kamu paling suka buka pagi dengan lagu yang bikin semangat langsung naik.',
        icon: Icons.wb_sunny_rounded,
        accentColor: const Color(0xFFFBBF24),
      );
    }
    if (peakHour >= 11 && peakHour < 15) {
      return TimeWindowSummary(
        label: isEn ? 'Midday (11:00 – 14:59)' : 'Siang Hari (11.00 – 14.59)',
        shortTag: 'Midday Focus',
        description: isEn
            ? 'Right in the middle of the day, music kept your flow steady.'
            : 'Di tengah padatnya siang, musik jaga ritmemu tetap jalan.',
        icon: Icons.light_mode_rounded,
        accentColor: const Color(0xFF38BDF8),
      );
    }
    if (peakHour >= 15 && peakHour < 19) {
      return TimeWindowSummary(
        label: isEn ? 'Golden Hour (15:00 – 18:59)' : 'Sore Hari (15.00 – 18.59)',
        shortTag: 'Golden Hour Cruiser',
        description: isEn
            ? 'Late afternoon skies and your favorite tracks made an effortless pair.'
            : 'Sore menjelang senja jadi momen favoritmu buat santai bareng lagu pilihan.',
        icon: Icons.wb_twilight_rounded,
        accentColor: const Color(0xFFFB7185),
      );
    }
    if (peakHour >= 19 && peakHour < 23) {
      return TimeWindowSummary(
        label: isEn ? 'Evening (19:00 – 22:59)' : 'Malam Hari (19.00 – 22.59)',
        shortTag: 'Evening Chill',
        description: isEn
            ? 'Evenings always hit differently when your go-to playlist starts rolling.'
            : 'Malam yang tenang terasa jauh lebih pas saat playlist andalanmu mulai berputar.',
        icon: Icons.nights_stay_rounded,
        accentColor: const Color(0xFF818CF8),
      );
    }
    return TimeWindowSummary(
      label: isEn ? 'Late Night (23:00 – 04:59)' : 'Tengah Malam (23.00 – 04.59)',
      shortTag: 'Midnight Owl',
      description: isEn
          ? 'When the world goes quiet, your headphones turn all the way up.'
          : 'Saat dunia mulai sepi, kamu justru paling sering tenggelam dalam musik.',
      icon: Icons.bedtime_rounded,
      accentColor: const Color(0xFFC084FC),
    );
  }

  static ListeningAgeSummary describeListeningAge(
    int averageYear, {
    StatsLanguage language = StatsLanguage.id,
    int? currentYearOverride,
  }) {
    final isEn = language == StatsLanguage.en;
    final currentYear = currentYearOverride ?? DateTime.now().year;
    final age = (currentYear - averageYear + 18).clamp(16, 75);

    if (averageYear <= 2005) {
      return ListeningAgeSummary(
        averageYear: averageYear,
        musicalAge: age,
        eraTitle: isEn ? 'Timeless Classic Soul' : 'Jiwa Klasik Abadi',
        description: isEn
            ? 'Your library leans toward nostalgic classics—proof that great songs never fade.'
            : 'Seleramu akrab dengan rilisan klasik—bukti kalau lagu bagus nggak pernah lekang oleh waktu.',
      );
    }
    if (averageYear <= 2016) {
      return ListeningAgeSummary(
        averageYear: averageYear,
        musicalAge: age,
        eraTitle: isEn ? 'Golden Era Nostalgic' : 'Penikmat Era Keemasan',
        description: isEn
            ? 'You gravitate toward iconic 2010s anthems that still sound fresh today.'
            : 'Kamu sering kembali ke lagu-lagu ikonik dekade 2010-an yang masih asyik sampai sekarang.',
      );
    }
    if (averageYear <= 2022) {
      return ListeningAgeSummary(
        averageYear: averageYear,
        musicalAge: age,
        eraTitle: isEn ? 'Modern Wave Explorer' : 'Penjelajah Gelombang Modern',
        description: isEn
            ? 'Balanced right in the sweet spot of recent hits and contemporary favorites.'
            : 'Pas di tengah gelombang musik modern—selalu punya lagu favorit yang masih hangat.',
      );
    }
    return ListeningAgeSummary(
      averageYear: averageYear,
      musicalAge: age,
      eraTitle: isEn ? 'Fresh-Drop Trendsetter' : 'Selalu Up-to-Date',
      description: isEn
          ? 'Your ears stay locked onto fresh releases—always ahead of the current wave.'
          : 'Telingamu selalu nempel ke rilisan-rilisan terbaru, nggak pernah ketinggalan tren.',
    );
  }

  static ListenerPersona resolvePersona(
    StatsSummary summary, {
    StatsLanguage language = StatsLanguage.id,
  }) {
    final isEn = language == StatsLanguage.en;
    final peak = summary.peakHour;
    final topSong = summary.topSongs.isNotEmpty ? summary.topSongs.first : null;
    final topShare = (topSong != null && summary.totalPlayCount > 0)
        ? topSong.playCount / summary.totalPlayCount
        : 0.0;

    if ((peak >= 23 || peak < 4) && (topSong?.playCount ?? 0) >= 3) {
      return ListenerPersona(
        title: 'The Midnight Repeater',
        subtitle: isEn ? 'Late-Night Comfort Seeker' : 'Pencari Tenang di Larut Malam',
        description: isEn
            ? 'Your listening spikes after dark, orbiting the comfort tracks you never get tired of replaying.'
            : 'Jam putarmu memuncak saat malam larut, ditemani lagu-lagu yang sanggup diputar berulang kali.',
        icon: Icons.auto_awesome_rounded,
        gradientColors: const [Color(0xFF1E1B4B), Color(0xFF6D28D9), Color(0xFF0EA5E9)],
      );
    }

    if (peak >= 5 && peak < 11) {
      return ListenerPersona(
        title: 'Morning Energizer',
        subtitle: isEn ? 'Daybreak Rhythm Maker' : 'Penggerak Irama Pagi',
        description: isEn
            ? 'Almost every morning begins with a track—turning ordinary starts into electric energy.'
            : 'Pagimu hampir selalu dibuka dengan musik—mengubah rutinitas biasa jadi lebih bertenaga.',
        icon: Icons.bolt_rounded,
        gradientColors: const [Color(0xFF92400E), Color(0xFFF59E0B), Color(0xFF0284C7)],
      );
    }

    if (topShare >= 0.22 ||
        ((topSong?.completionRate ?? 0) >= 0.85 && (topSong?.playCount ?? 0) >= 4)) {
      return ListenerPersona(
        title: 'The Loyal Stan',
        subtitle: isEn ? 'Devoted Replay Champion' : 'Pendengar Paling Setia',
        description: isEn
            ? 'Once a song wins your heart, you stay faithful—letting almost every play run to the very last beat.'
            : 'Sekali jatuh cinta pada satu lagu, kamu tidak mudah berpaling. Lagu favoritmu hampir selalu didengar sampai tuntas.',
        icon: Icons.favorite_rounded,
        gradientColors: const [Color(0xFF831843), Color(0xFFEC4899), Color(0xFF2563EB)],
      );
    }

    if (summary.uniqueSongsCount >= 20 && summary.uniqueArtistsCount >= 6) {
      return ListenerPersona(
        title: 'Sound Explorer',
        subtitle: isEn ? 'Local Vault Adventurer' : 'Penjelajah Koleksi Lokal',
        description: isEn
            ? 'You move effortlessly between artists and moods—keeping your entire offline library alive.'
            : 'Kamu aktif memutar banyak lagu dan artis berbeda—koleksi musik di perangkatmu benar-benar hidup.',
        icon: Icons.explore_rounded,
        gradientColors: const [Color(0xFF0F766E), Color(0xFF14B8A6), Color(0xFF3B82F6)],
      );
    }

    if (summary.topPlaylists.isNotEmpty && summary.topPlaylists.first.playCount >= 4) {
      return ListenerPersona(
        title: 'Playlist Architect',
        subtitle: isEn ? 'Curator of Atmosphere' : 'Kurator Suasana Hati',
        description: isEn
            ? 'You know exactly which tracks belong together—turning handpicked playlists into your daily soundtrack.'
            : 'Kamu tahu persis lagu mana yang cocok dipadukan. Playlist buatanmu jadi pusat kendali mood harian.',
        icon: Icons.queue_music_rounded,
        gradientColors: const [Color(0xFF1D4ED8), Color(0xFF06B6D4), Color(0xFF6366F1)],
      );
    }

    if (peak >= 15 && peak < 19) {
      return ListenerPersona(
        title: 'Golden Hour Listener',
        subtitle: isEn ? 'Sunset Melody Chaser' : 'Penikmat Senja',
        description: isEn
            ? 'Late afternoon is your signature sanctuary—made brighter by the songs you keep close.'
            : 'Sore hari adalah waktu terbaik bagimu untuk melepas penat sambil menikmati lagu pilihan.',
        icon: Icons.wb_twilight_rounded,
        gradientColors: const [Color(0xFF9F1239), Color(0xFFF97316), Color(0xFF1E3A8A)],
      );
    }

    return ListenerPersona(
      title: 'Steady Groove',
      subtitle: isEn ? 'Balanced Rhythm Keeper' : 'Penjaga Ritme Seimbang',
      description: isEn
          ? 'Calm, consistent, and grounded—you always find the right melody for every chapter of the day.'
          : 'Gaya mendengarkanmu tenang dan konsisten—selalu ada lagu yang tepat untuk setiap momen harimu.',
      icon: Icons.graphic_eq_rounded,
      gradientColors: const [Color(0xFF0F172A), Color(0xFF1D4ED8), Color(0xFF00D2FF)],
    );
  }

  static String suggestedTopPlaylistName(
    StatsPeriod period, {
    StatsLanguage language = StatsLanguage.id,
  }) {
    final year = DateTime.now().year;
    if (period == StatsPeriod.year1 || period == StatsPeriod.allTime) {
      return language == StatsLanguage.en
          ? 'My Top Songs $year'
          : 'Top Lagu $year';
    }
    return language == StatsLanguage.en
        ? 'Reumenka Top • ${period.shortLabelFor(language)}'
        : 'Top Lagu • ${period.shortLabelFor(language)}';
  }

  static String formatDurationCompact(
    int durationMs, {
    StatsLanguage language = StatsLanguage.id,
  }) {
    final isEn = language == StatsLanguage.en;
    final totalMinutes = (durationMs / 60000).round();
    if (totalMinutes < 1) {
      final secs = (durationMs / 1000).round();
      return isEn ? '$secs sec' : '$secs dtk';
    }
    if (totalMinutes < 60) {
      return isEn ? '$totalMinutes min' : '$totalMinutes mnt';
    }
    final hours = totalMinutes ~/ 60;
    final remMins = totalMinutes % 60;
    if (remMins == 0) return isEn ? '$hours hr' : '$hours jam';
    return isEn ? '$hours hr $remMins min' : '$hours jam $remMins mnt';
  }
}
