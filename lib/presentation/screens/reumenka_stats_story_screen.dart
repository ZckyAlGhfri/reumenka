import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:reumenka/core/theme/app_theme.dart';
import 'package:reumenka/core/utils/audio_hook_resolver.dart';
import 'package:reumenka/core/utils/h2h_identity_helper.dart';
import 'package:reumenka/core/utils/reumenka_stats_engine.dart';
import 'package:reumenka/data/repositories/entity_cover_repository.dart';
import 'package:reumenka/data/repositories/stats_repository.dart';
import 'package:reumenka/main.dart' show audioHandler;
import 'package:reumenka/presentation/screens/revisit_stats_screen.dart';
import 'package:reumenka/presentation/widgets/h2h_emblem.dart';
import 'package:reumenka/presentation/widgets/reumenka_stats_cinematic_widgets.dart';
import 'package:reumenka/presentation/widgets/reumenka_stats_cover.dart';
import 'package:reumenka/services/lrc_service.dart';
import 'package:reumenka/services/social_share_service.dart';

enum _StoryChapter {
  ch01Prolog,
  ch02OpeningChapter,
  ch03TimeOdyssey,
  ch04Chronotype,
  ch05GenreExplorer,
  ch06ListeningAge,
  ch07QuizGuessTop1,
  ch08CrateDiggingAlbums,
  ch09Top5CountdownReel,
  ch10CrownedTrack,
  ch11DualMetricSpotlight,
  ch12FoilCardArtists,
  ch13SpecialArtistTribute,
  ch14MusicalPersona,
  ch15FinalVaultCarousel,
}

class _ChapterConfig {
  final _StoryChapter chapter;
  final List<Color> palette;
  final StoryMotifStyle motif;

  const _ChapterConfig({
    required this.chapter,
    required this.palette,
    required this.motif,
  });
}

class ReumenkaStatsStoryScreen extends StatefulWidget {
  final StatsSummary summary;
  final String userName;
  final StatsLanguage initialLanguage;

  const ReumenkaStatsStoryScreen({
    super.key,
    required this.summary,
    required this.userName,
    this.initialLanguage = StatsLanguage.id,
  });

  @override
  State<ReumenkaStatsStoryScreen> createState() =>
      _ReumenkaStatsStoryScreenState();
}

class _ReumenkaStatsStoryScreenState extends State<ReumenkaStatsStoryScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  static const Duration _choreographyDuration = Duration(milliseconds: 2200);

  late final StatsLanguage _language;
  late final List<_ChapterConfig> _chapters;
  late final AdaptiveGreeting _greeting;
  late final ListenerPersona _persona;
  late final TimeWindowSummary _timeWindow;

  late final AnimationController _ambientController;
  late final AnimationController _choreographyController;
  late final AnimationController _reelController;
  late final AnimationController _snapController;
  Animation<double>? _snapAnim;

  final GlobalKey _shareExportKey = GlobalKey();
  final PageController _albumCrateController = PageController(viewportFraction: 0.78);
  final PageController _artistCardsController = PageController(viewportFraction: 0.80);
  final PageController _vaultCarouselController = PageController(viewportFraction: 0.86);

  AudioPlayer? _bgPlayer;
  Timer? _fadeInTimer;
  String? _currentAudioPath;
  String _currentAudioTitle = '';
  String _currentAudioArtist = '';
  bool _isMuted = false;
  bool _hasAudio = false;

  int _currentIndex = 0;
  double _dragOffsetY = 0.0;
  int _pendingCommitDelta = 0;
  bool _isAnimatingSnap = false;
  bool _choreographyDone = false;
  bool _isHolding = false;
  bool _isSharing = false;
  bool _wasPlayingBeforeBackground = false;

  // Interactive Chapter States
  bool _timeCardFlipped = false;
  late int _selectedChronoHour;
  int _selectedGenreIdx = 0;
  late final List<SongStatItem> _guessCandidates;
  int? _guessedSongId;
  int _focusedAlbumIdx = 0;
  bool _savedTopPlaylist = false;
  bool _savingTopPlaylist = false;
  double _foilTearProgress = 0.0;
  bool _foilTorn = false;
  int _focusedArtistIdx = 0;
  final Set<int> _flippedArtistCards = {};
  String? _tributeLrcQuote;
  int _focusedVaultCardIdx = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _language = widget.initialLanguage;
    _chapters = _buildDynamicChapters();
    _greeting = ReumenkaStatsEngine.buildAdaptiveGreeting(
      userName: widget.userName,
      summary: widget.summary,
      language: _language,
    );
    _persona = ReumenkaStatsEngine.resolvePersona(
      widget.summary,
      language: _language,
    );
    _timeWindow = ReumenkaStatsEngine.describePeakHour(
      widget.summary.peakHour,
      language: _language,
    );
    _selectedChronoHour = widget.summary.peakHour;
    _guessCandidates = _buildGuessCandidates();

    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 26),
    )..repeat();

    _choreographyController = AnimationController(
      vsync: this,
      duration: _choreographyDuration,
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          setState(() => _choreographyDone = true);
        }
      });

    _reelController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    );

    _snapController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    )
      ..addListener(() {
        if (_snapAnim != null && mounted) {
          setState(() => _dragOffsetY = _snapAnim!.value);
        }
      })
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          final delta = _pendingCommitDelta;
          _pendingCommitDelta = 0;
          _isAnimatingSnap = false;
          _snapAnim = null;

          if (delta != 0) {
            final nextIdx = _currentIndex + delta;
            if (nextIdx >= 0 && nextIdx < _chapters.length) {
              setState(() {
                _currentIndex = nextIdx;
                _dragOffsetY = 0.0;
              });
              _startChapterChoreography();
              unawaited(_syncAudioForCurrentChapter());
            } else if (nextIdx >= _chapters.length) {
              setState(() => _dragOffsetY = 0.0);
              _openRevisitScreen();
            } else {
              setState(() => _dragOffsetY = 0.0);
            }
          } else {
            setState(() => _dragOffsetY = 0.0);
          }
        }
      });

    _loadTributeLrcQuote();
    _initAudioPlayer();
    _startChapterChoreography();
  }

  bool get _isEn => _language == StatsLanguage.en;

  List<_ChapterConfig> _buildDynamicChapters() {
    final s = widget.summary;
    final persona = ReumenkaStatsEngine.resolvePersona(s);
    final list = <_ChapterConfig>[
      const _ChapterConfig(
        chapter: _StoryChapter.ch01Prolog,
        palette: [Color(0xFF030712), Color(0xFF0B2545), Color(0xFF1E3A8A)],
        motif: StoryMotifStyle.auroraRibbons,
      ),
    ];

    if (s.firstSong != null) {
      list.add(const _ChapterConfig(
        chapter: _StoryChapter.ch02OpeningChapter,
        palette: [Color(0xFF071124), Color(0xFF1D4ED8), Color(0xFF0891B2)],
        motif: StoryMotifStyle.vinylOrbit,
      ));
    }

    list.add(const _ChapterConfig(
      chapter: _StoryChapter.ch03TimeOdyssey,
      palette: [Color(0xFF061626), Color(0xFF0F766E), Color(0xFF0284C7)],
      motif: StoryMotifStyle.contours,
    ));

    list.add(const _ChapterConfig(
      chapter: _StoryChapter.ch04Chronotype,
      palette: [Color(0xFF08142B), Color(0xFF1E40AF), Color(0xFF0EA5E9)],
      motif: StoryMotifStyle.waveformGrid,
    ));

    // Smart skip: only show Genre Explorer if >= 2 genres exist in local MP3 tags
    if (s.topGenres.length >= 2) {
      list.add(const _ChapterConfig(
        chapter: _StoryChapter.ch05GenreExplorer,
        palette: [Color(0xFF130F40), Color(0xFF30336B), Color(0xFF0097E6)],
        motif: StoryMotifStyle.prismBeams,
      ));
    }

    // Smart skip: only show Listening Age if >= 2 played songs have valid release years
    if (s.averageReleaseYear != null && s.validYearSongsCount >= 2) {
      list.add(const _ChapterConfig(
        chapter: _StoryChapter.ch06ListeningAge,
        palette: [Color(0xFF2B1055), Color(0xFF7597DE), Color(0xFF0F172A)],
        motif: StoryMotifStyle.vinylOrbit,
      ));
    }

    if (s.topSongs.length >= 2) {
      list.add(const _ChapterConfig(
        chapter: _StoryChapter.ch07QuizGuessTop1,
        palette: [Color(0xFF1E1348), Color(0xFF6D28D9), Color(0xFFDB2777)],
        motif: StoryMotifStyle.prismBeams,
      ));
    }

    if (s.topAlbums.isNotEmpty) {
      list.add(const _ChapterConfig(
        chapter: _StoryChapter.ch08CrateDiggingAlbums,
        palette: [Color(0xFF2A0845), Color(0xFF6441A5), Color(0xFF16222A)],
        motif: StoryMotifStyle.spotlightRings,
      ));
    }

    if (s.topSongs.length >= 2) {
      list.add(const _ChapterConfig(
        chapter: _StoryChapter.ch09Top5CountdownReel,
        palette: [Color(0xFF071327), Color(0xFF1E3A8A), Color(0xFF00B4D8)],
        motif: StoryMotifStyle.contours,
      ));
    }

    if (s.topSongs.isNotEmpty) {
      list.add(const _ChapterConfig(
        chapter: _StoryChapter.ch10CrownedTrack,
        palette: [Color(0xFF0F172A), Color(0xFF1D4ED8), Color(0xFF00E5FF)],
        motif: StoryMotifStyle.spotlightRings,
      ));

      list.add(const _ChapterConfig(
        chapter: _StoryChapter.ch11DualMetricSpotlight,
        palette: [Color(0xFF0B132B), Color(0xFF1C2541), Color(0xFF3A506B)],
        motif: StoryMotifStyle.waveformGrid,
      ));
    }

    if (s.topArtists.isNotEmpty) {
      list.add(const _ChapterConfig(
        chapter: _StoryChapter.ch12FoilCardArtists,
        palette: [Color(0xFF0E1428), Color(0xFF312E81), Color(0xFF0284C7)],
        motif: StoryMotifStyle.prismBeams,
      ));

      list.add(const _ChapterConfig(
        chapter: _StoryChapter.ch13SpecialArtistTribute,
        palette: [Color(0xFF090D1A), Color(0xFF162E58), Color(0xFF0077B6)],
        motif: StoryMotifStyle.spotlightRings,
      ));
    }

    list.add(_ChapterConfig(
      chapter: _StoryChapter.ch14MusicalPersona,
      palette: persona.gradientColors,
      motif: StoryMotifStyle.auroraRibbons,
    ));

    list.add(const _ChapterConfig(
      chapter: _StoryChapter.ch15FinalVaultCarousel,
      palette: [Color(0xFF040916), Color(0xFF0F214A), Color(0xFF0E4D7C)],
      motif: StoryMotifStyle.contours,
    ));

    return list;
  }

  List<SongStatItem> _buildGuessCandidates() {
    final source = widget.summary.topSongsRanked;
    final top3 = source.take(3).toList();
    if (top3.length < 2) return top3;
    final rotated = List<SongStatItem>.from(top3);
    final shift =
        (widget.summary.totalPlayCount + DateTime.now().minute) % rotated.length;
    for (int i = 0; i < shift; i++) {
      rotated.add(rotated.removeAt(0));
    }
    return rotated;
  }

  Future<void> _loadTributeLrcQuote() async {
    if (widget.summary.topArtists.isEmpty) return;
    final topArtist = widget.summary.topArtists.first;
    final candidateSongs = widget.summary.topSongs.where(
      (s) => s.artist.toLowerCase() == topArtist.artist.toLowerCase(),
    );
    final targetPath = candidateSongs.isNotEmpty
        ? candidateSongs.first.filePath
        : (topArtist.representativeArtwork?.filePath ?? '');
    if (targetPath.isEmpty) return;

    final lines = await LrcService.instance.loadLyricsForSong(targetPath);
    if (!mounted || lines.isEmpty) return;

    final cleanLines = lines
        .map((l) => l.text.trim())
        .where((t) =>
            t.length >= 12 &&
            t.length <= 72 &&
            t != '...' &&
            !t.toLowerCase().startsWith('lrc'))
        .toList();
    if (cleanLines.isEmpty) return;

    setState(() {
      _tributeLrcQuote = cleanLines[(cleanLines.length * 0.35).floor()];
    });
  }

  Future<void> _initAudioPlayer() async {
    try {
      if (audioHandler.playbackState.value.playing) {
        await audioHandler.pause();
      }
    } catch (_) {}

    _bgPlayer = AudioPlayer();
    await _syncAudioForCurrentChapter();
  }

  SongStatItem? get _crownedSong {
    final ranked = widget.summary.topSongsRanked;
    return ranked.isNotEmpty ? ranked.first : null;
  }

  ({bool isAsset, String sourceKey, String title, String artist, SongStatItem? song})?
      _resolveAudioForChapter(_StoryChapter chapter) {
    final s = widget.summary;
    final crowned = _crownedSong;

    // Interactive waiting states use embedded quiz instrumental (never spoils the answer!)
    if (chapter == _StoryChapter.ch07QuizGuessTop1 && _guessedSongId == null) {
      return (
        isAsset: true,
        sourceKey: 'assets/audio/quiz_groove.wav',
        title: _isEn ? 'Quiz Mode' : 'Instrumen Kuis',
        artist: 'Reumenka',
        song: null,
      );
    }
    if (chapter == _StoryChapter.ch12FoilCardArtists && !_foilTorn) {
      return (
        isAsset: true,
        sourceKey: 'assets/audio/quiz_groove.wav',
        title: _isEn ? 'Artist Pack Reveal' : 'Menyiapkan Kartu Artis',
        artist: 'Reumenka',
        song: null,
      );
    }

    SongStatItem? pickedSong;
    switch (chapter) {
      case _StoryChapter.ch02OpeningChapter:
        pickedSong = s.firstSong ?? crowned;
        break;
      case _StoryChapter.ch05GenreExplorer:
        if (s.topGenres.isNotEmpty) {
          final safeIdx = _selectedGenreIdx.clamp(0, s.topGenres.length - 1);
          pickedSong = s.topGenres[safeIdx].topSong;
        } else {
          pickedSong = crowned;
        }
        break;
      case _StoryChapter.ch07QuizGuessTop1:
        pickedSong = crowned;
        break;
      case _StoryChapter.ch08CrateDiggingAlbums:
        if (s.topAlbums.isNotEmpty) {
          final safeIdx = _focusedAlbumIdx.clamp(0, s.topAlbums.length - 1);
          final art = s.topAlbums[safeIdx].representativeArtwork;
          if (art != null) {
            final matched = s.topSongs.where((x) => x.songId == art.songId);
            if (matched.isNotEmpty) {
              pickedSong = matched.first;
              break;
            }
          }
        }
        pickedSong = crowned;
        break;
      case _StoryChapter.ch11DualMetricSpotlight:
        pickedSong = s.mostTimeSpentTrack ?? crowned;
        break;
      case _StoryChapter.ch12FoilCardArtists:
      case _StoryChapter.ch13SpecialArtistTribute:
        if (s.topArtists.isNotEmpty) {
          final artistIdx = chapter == _StoryChapter.ch12FoilCardArtists
              ? _focusedArtistIdx.clamp(0, s.topArtists.length - 1)
              : 0;
          final targetArtist = s.topArtists[artistIdx].artist.toLowerCase();
          final byArtist = s.topSongsByPlays
              .where((x) => x.artist.toLowerCase() == targetArtist);
          if (byArtist.isNotEmpty) {
            pickedSong = byArtist.first;
            break;
          }
        }
        pickedSong = crowned;
        break;
      case _StoryChapter.ch14MusicalPersona:
        pickedSong = s.mostLoyalSong ?? crowned;
        break;
      default:
        pickedSong = crowned;
        break;
    }

    if (pickedSong == null || pickedSong.filePath.isEmpty) return null;
    return (
      isAsset: false,
      sourceKey: pickedSong.filePath,
      title: pickedSong.title,
      artist: pickedSong.artist,
      song: pickedSong,
    );
  }

  Future<void> _syncAudioForCurrentChapter({bool forceReload = false}) async {
    final player = _bgPlayer;
    if (player == null) return;

    final resolved = _resolveAudioForChapter(_chapters[_currentIndex].chapter);
    if (resolved == null) return;

    if (!forceReload && resolved.sourceKey == _currentAudioPath) {
      if ((_currentAudioTitle != resolved.title ||
              _currentAudioArtist != resolved.artist) &&
          mounted) {
        setState(() {
          _currentAudioTitle = resolved.title;
          _currentAudioArtist = resolved.artist;
        });
      }
      return;
    }

    try {
      _fadeInTimer?.cancel();
      await player.setVolume(0.0);

      if (resolved.isAsset) {
        _currentAudioPath = resolved.sourceKey;
        if (mounted) {
          setState(() {
            _currentAudioTitle = resolved.title;
            _currentAudioArtist = resolved.artist;
          });
        }
        await player.setAsset(resolved.sourceKey);
        await player.setLoopMode(LoopMode.one);
      } else {
        final track = resolved.song!;
        final exists = await File(track.filePath).exists();
        if (!exists) return;

        _currentAudioPath = track.pathOrEmpty;
        if (mounted) {
          setState(() {
            _currentAudioTitle = track.title;
            _currentAudioArtist = track.artist;
          });
        }

        final hook = await AudioHookResolver.resolveHook(
          songId: track.songId,
          filePath: track.filePath,
          durationMs: track.durationMs,
        );

        await player.setFilePath(track.filePath);
        await player.setLoopMode(LoopMode.one);
        if (hook.startPosition > Duration.zero) {
          await player.seek(hook.startPosition);
        }
      }

      if (!mounted) return;
      setState(() => _hasAudio = true);

      if (!_isSharing) {
        unawaited(player.play());
        if (!_isMuted) {
          _startVolumeFadeIn(player);
        }
      }
    } catch (_) {
      if (mounted) setState(() => _hasAudio = false);
    }
  }

  void _startVolumeFadeIn(AudioPlayer player) {
    _fadeInTimer?.cancel();
    const totalSteps = 12;
    const stepDuration = Duration(milliseconds: 100); // 1.2s total fade-in
    int step = 0;

    _fadeInTimer = Timer.periodic(stepDuration, (timer) {
      if (!mounted || _isMuted) {
        timer.cancel();
        return;
      }
      step++;
      final vol = (0.72 * (step / totalSteps)).clamp(0.0, 0.72);
      player.setVolume(vol);
      if (step >= totalSteps) {
        timer.cancel();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final player = _bgPlayer;
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _wasPlayingBeforeBackground = player?.playing ?? false;
      player?.pause();
    } else if (state == AppLifecycleState.resumed) {
      if (_wasPlayingBeforeBackground && !_isMuted && !_isSharing) {
        player?.play();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _fadeInTimer?.cancel();
    _ambientController.dispose();
    _choreographyController.dispose();
    _reelController.dispose();
    _snapController.dispose();
    _albumCrateController.dispose();
    _artistCardsController.dispose();
    _vaultCarouselController.dispose();
    _bgPlayer?.stop();
    _bgPlayer?.dispose();
    super.dispose();
  }

  void _startChapterChoreography() {
    setState(() => _choreographyDone = false);
    _choreographyController.stop();
    _choreographyController.forward(from: 0.0);

    if (_chapters[_currentIndex].chapter ==
        _StoryChapter.ch09Top5CountdownReel) {
      _reelController.forward(from: 0.0);
    }
  }

  void _snapToOffset(double targetOffset, {required int commitDelta}) {
    _snapController.stop();
    _pendingCommitDelta = commitDelta;
    _isAnimatingSnap = true;
    _snapAnim = Tween<double>(
      begin: _dragOffsetY,
      end: targetOffset,
    ).animate(CurvedAnimation(
      parent: _snapController,
      curve: Curves.easeOutCubic,
    ));
    _snapController.forward(from: 0.0);
  }

  void _goNext(double screenHeight) {
    if (!mounted || _isAnimatingSnap) return;
    HapticFeedback.selectionClick();
    if (_currentIndex < _chapters.length - 1) {
      _snapToOffset(-screenHeight, commitDelta: 1);
    } else {
      _openRevisitScreen();
    }
  }

  void _goPrev(double screenHeight) {
    if (!mounted || _isAnimatingSnap) return;
    HapticFeedback.selectionClick();
    if (_currentIndex > 0) {
      _snapToOffset(screenHeight, commitDelta: -1);
    } else {
      _snapToOffset(0.0, commitDelta: 0);
    }
  }

  void _jumpToChapter(int index) {
    if (!mounted || index < 0 || index >= _chapters.length) return;
    _snapController.stop();
    _isAnimatingSnap = false;
    _pendingCommitDelta = 0;
    setState(() {
      _currentIndex = index;
      _dragOffsetY = 0.0;
    });
    _startChapterChoreography();
    unawaited(_syncAudioForCurrentChapter());
  }

  void _toggleMute() {
    setState(() => _isMuted = !_isMuted);
    _bgPlayer?.setVolume(_isMuted ? 0.0 : 0.72);
  }

  Future<void> _openRevisitScreen() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RevisitStatsScreen(
          summary: widget.summary,
          userName: widget.userName,
          language: _language,
          onReplayStory: () {
            Navigator.of(context).pop();
            setState(() {
              _currentIndex = 0;
              _dragOffsetY = 0.0;
              _guessedSongId = null;
              _foilTorn = false;
              _foilTearProgress = 0.0;
              _flippedArtistCards.clear();
            });
            _startChapterChoreography();
            unawaited(_syncAudioForCurrentChapter());
          },
          onJumpToSlide: (slideIndex) {
            final safeIdx = slideIndex.clamp(0, _chapters.length - 1);
            _jumpToChapter(safeIdx);
          },
        ),
      ),
    );
  }

  Future<void> _handleSaveTopPlaylist() async {
    if (_savingTopPlaylist || _savedTopPlaylist) return;
    HapticFeedback.mediumImpact();
    setState(() => _savingTopPlaylist = true);

    final topIds = widget.summary.topSongsByPlays
        .take(15)
        .map((s) => s.songId)
        .toList();
    final name = ReumenkaStatsEngine.suggestedTopPlaylistName(
      widget.summary.period,
      language: _language,
    );

    final createdId = await StatsRepository.instance.createPlaylistFromTopSongs(
      playlistName: name,
      songIds: topIds,
    );
    if (!mounted) return;
    setState(() {
      _savingTopPlaylist = false;
      _savedTopPlaylist = createdId != null;
    });

    if (createdId != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isEn
                ? 'Saved "$name" (${topIds.length} tracks) to Playlists!'
                : 'Playlist "$name" (${topIds.length} lagu) berhasil disimpan!',
          ),
        ),
      );
    }
  }

  Future<void> _handleShareCurrentChapter() async {
    if (_isSharing) return;
    HapticFeedback.lightImpact();
    setState(() => _isSharing = true);

    final activeConfig = _chapters[_currentIndex];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0A1224),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetCtx) {
        bool busy = false;
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            Future<void> runShare(bool toInstagram) async {
              if (busy) return;
              setSheetState(() => busy = true);
              await Future<void>.delayed(const Duration(milliseconds: 60));
              final imagePath = await SocialShareService.instance
                  .captureWidgetToPng(_shareExportKey);
              if (imagePath == null) {
                if (ctx.mounted) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    SnackBar(
                      content: Text(
                        _isEn
                            ? 'Failed to render share image.'
                            : 'Gagal menyiapkan kartu gambar.',
                      ),
                    ),
                  );
                  Navigator.pop(ctx);
                }
                return;
              }
              _bgPlayer?.pause();
              if (toInstagram) {
                final ok = await SocialShareService.instance
                    .shareToInstagramStory(imagePath);
                if (!ok) {
                  await SocialShareService.instance
                      .shareToSystemSheet(imagePath);
                }
              } else {
                await SocialShareService.instance
                    .shareToSystemSheet(imagePath);
              }
              if (ctx.mounted) Navigator.pop(ctx);
            }

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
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
                    const SizedBox(height: 14),
                    Text(
                      _isEn ? 'Share 9:16 Story Card' : 'Bagikan Kartu 9:16',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _isEn
                          ? 'Formatted cleanly for Instagram Stories (1080×1920).'
                          : 'Dirancang pas rasio 9:16 siap InstaStory.',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.65),
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 14),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: MediaQuery.of(ctx).size.height * 0.48,
                      ),
                      child: FittedBox(
                        fit: BoxFit.contain,
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(24),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.45),
                                blurRadius: 24,
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(24),
                            child: RepaintBoundary(
                              key: _shareExportKey,
                              child: SizedBox(
                                width: 360,
                                height: 640,
                                child: _build9x16ExportCard(activeConfig),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: busy ? null : () => runShare(true),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFE1306C),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            icon: busy
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.camera_alt_rounded, size: 19),
                            label: const Text(
                              'Instagram Story',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: busy ? null : () => runShare(false),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: BorderSide(
                                color: Colors.white.withValues(alpha: 0.25),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            icon: const Icon(Icons.share_rounded, size: 19),
                            label: Text(
                              _isEn ? 'Other Apps' : 'Bagikan Lainnya',
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (mounted) {
      setState(() => _isSharing = false);
      if (!_isMuted) {
        _bgPlayer?.play();
      }
    }
  }

  Widget _buildSlideSurface(int index, {required bool isCurrent}) {
    final config = _chapters[index];
    return StoryBackdropCanvas(
      palette: config.palette,
      motif: config.motif,
      animation: _ambientController,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 60, 20, 86),
          child: _PreviewSlideScope(
            isPreview: !isCurrent,
            child: KeyedSubtree(
              key: ValueKey('${config.chapter.name}_$index'),
              child: _buildChapterContent(config.chapter),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenHeight = size.height > 0 ? size.height : 800.0;

    final bool draggingUp = _dragOffsetY < 0;
    final bool draggingDown = _dragOffsetY > 0;
    final int? adjacentIndex = draggingUp && _currentIndex < _chapters.length - 1
        ? _currentIndex + 1
        : (draggingDown && _currentIndex > 0 ? _currentIndex - 1 : null);

    final double adjacentOffsetY = adjacentIndex == null
        ? 0.0
        : (draggingUp
            ? screenHeight + _dragOffsetY
            : -screenHeight + _dragOffsetY);

    final bool isAudioActivelyPlaying =
        _hasAudio && !_isMuted && !_isHolding && !_isSharing && _currentAudioTitle.isNotEmpty;

    return Scaffold(
      backgroundColor: const Color(0xFF030712),
      body: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTapUp: (details) {
              if (_isAnimatingSnap) return;
              if (details.globalPosition.dx < size.width * 0.28) {
                _goPrev(screenHeight);
              } else {
                _goNext(screenHeight);
              }
            },
            onVerticalDragStart: (_) {
              if (_isAnimatingSnap) {
                _snapController.stop();
                _isAnimatingSnap = false;
                _pendingCommitDelta = 0;
              }
            },
            onVerticalDragUpdate: (details) {
              final nextOffset = _dragOffsetY + details.delta.dy;
              final atFirstPullingDown = _currentIndex == 0 && nextOffset > 0;
              final atLastPullingUp =
                  _currentIndex == _chapters.length - 1 && nextOffset < 0;
              final damped = (atFirstPullingDown || atLastPullingUp)
                  ? _dragOffsetY + details.delta.dy * 0.35
                  : nextOffset;
              setState(() {
                _dragOffsetY = damped.clamp(-screenHeight, screenHeight);
              });
            },
            onVerticalDragEnd: (details) {
              final threshold = screenHeight * 0.25;
              final vy = details.velocity.pixelsPerSecond.dy;

              if (_dragOffsetY < -threshold || vy < -450) {
                if (_currentIndex < _chapters.length - 1) {
                  _snapToOffset(-screenHeight, commitDelta: 1);
                } else {
                  _snapToOffset(0.0, commitDelta: 0);
                  _openRevisitScreen();
                }
              } else if ((_dragOffsetY > threshold || vy > 450) &&
                  _currentIndex > 0) {
                _snapToOffset(screenHeight, commitDelta: -1);
              } else {
                _snapToOffset(0.0, commitDelta: 0);
              }
            },
            onVerticalDragCancel: () {
              if (!_isAnimatingSnap && _dragOffsetY != 0.0) {
                _snapToOffset(0.0, commitDelta: 0);
              }
            },
            onLongPressStart: (_) {
              setState(() => _isHolding = true);
              _choreographyController.stop();
              _reelController.stop();
              _bgPlayer?.pause();
            },
            onLongPressEnd: (_) {
              setState(() => _isHolding = false);
              if (!_choreographyDone) {
                _choreographyController.forward();
              }
              if (_chapters[_currentIndex].chapter ==
                      _StoryChapter.ch09Top5CountdownReel &&
                  !_reelController.isAnimating &&
                  _reelController.value < 1.0) {
                _reelController.forward();
              }
              if (!_isMuted && !_isSharing) {
                _bgPlayer?.play();
              }
            },
            child: Stack(
              fit: StackFit.expand,
              children: [
                Transform.translate(
                  offset: Offset(0, _dragOffsetY),
                  child: _buildSlideSurface(_currentIndex, isCurrent: true),
                ),
                if (adjacentIndex != null)
                  Transform.translate(
                    offset: Offset(0, adjacentOffsetY),
                    child: IgnorePointer(
                      child: _buildSlideSurface(adjacentIndex, isCurrent: false),
                    ),
                  ),
              ],
            ),
          ),

          // Bar Atas: Kembali (kiri), Logo / Equalizer + Judul + Artis (tengah), Mute (kanan)
          SafeArea(
            child: AnimatedOpacity(
              opacity: _isHolding ? 0.0 : 1.0,
              duration: const Duration(milliseconds: 200),
              child: IgnorePointer(
                ignoring: _isHolding,
                child: Align(
                  alignment: Alignment.topCenter,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                    child: Row(
                      children: [
                        _TinyHudButton(
                          icon: Icons.arrow_back_rounded,
                          onTap: () => Navigator.of(context).pop(),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Center(
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 300),
                              switchInCurve: Curves.easeOutCubic,
                              switchOutCurve: Curves.easeInCubic,
                              child: isAudioActivelyPlaying
                                  ? Container(
                                      key: ValueKey(
                                        'eq_${_currentAudioTitle}_$_currentAudioArtist',
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(alpha: 0.42),
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                          color: Colors.white.withValues(alpha: 0.16),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          AnimatedEqualizerBars(
                                            animation: _ambientController,
                                            active: true,
                                          ),
                                          const SizedBox(width: 8),
                                          Flexible(
                                            child: Text(
                                              _currentAudioArtist.isNotEmpty
                                                  ? '$_currentAudioTitle • $_currentAudioArtist'
                                                  : _currentAudioTitle,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    )
                                  : Row(
                                      key: const ValueKey('reumenka_brand'),
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Image.asset(
                                          'assets/images/logo_reumenka.png',
                                          width: 20,
                                          height: 20,
                                          errorBuilder: (_, _, _) => const Icon(
                                            Icons.music_note_rounded,
                                            color: AppTheme.accentCyan,
                                            size: 18,
                                          ),
                                        ),
                                        const SizedBox(width: 7),
                                        const Text(
                                          'REUMENKA',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w900,
                                            letterSpacing: 1.6,
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _hasAudio
                            ? _TinyHudButton(
                                icon: _isMuted
                                    ? Icons.volume_off_rounded
                                    : Icons.volume_up_rounded,
                                onTap: _toggleMute,
                              )
                            : const SizedBox(width: 32),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Bawah: "Lanjut ↑" (kiri bawah), Pil Putih Share (bawah tengah), Progress Bar tipis (paling bawah)
          SafeArea(
            child: AnimatedOpacity(
              opacity: _isHolding ? 0.0 : 1.0,
              duration: const Duration(milliseconds: 200),
              child: IgnorePointer(
                ignoring: _isHolding,
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          height: 40,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Align(
                                alignment: Alignment.centerLeft,
                                child: AnimatedOpacity(
                                  opacity: _choreographyDone ? 1.0 : 0.0,
                                  duration: const Duration(milliseconds: 360),
                                  child: GestureDetector(
                                    onTap: () => _goNext(screenHeight),
                                    child: Text(
                                      _isEn ? 'Next ↑' : 'Lanjut ↑',
                                      style: TextStyle(
                                        color: Colors.white.withValues(alpha: 0.85),
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.4,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              AnimatedOpacity(
                                opacity: _choreographyDone ? 1.0 : 0.0,
                                duration: const Duration(milliseconds: 360),
                                child: IgnorePointer(
                                  ignoring: !_choreographyDone,
                                  child: ElevatedButton.icon(
                                    onPressed: _handleShareCurrentChapter,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.white,
                                      foregroundColor: const Color(0xFF060B18),
                                      elevation: 3,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 9,
                                      ),
                                      minimumSize: Size.zero,
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                      shape: const StadiumBorder(),
                                    ),
                                    icon: const Icon(
                                      Icons.ios_share_rounded,
                                      size: 15,
                                    ),
                                    label: Text(
                                      _isEn ? 'Share' : 'Bagikan',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        AnimatedOpacity(
                          opacity: _choreographyDone ? 0.0 : 1.0,
                          duration: const Duration(milliseconds: 380),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(3),
                            child: Container(
                              height: 2.6,
                              width: double.infinity,
                              color: Colors.white.withValues(alpha: 0.22),
                              child: AnimatedBuilder(
                                animation: _choreographyController,
                                builder: (_, _) => FractionallySizedBox(
                                  alignment: Alignment.centerLeft,
                                  widthFactor: _choreographyController.value
                                      .clamp(0.0, 1.0),
                                  child: Container(color: AppTheme.accentCyan),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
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

  // Staggered entrance helper driven by _choreographyController (0.0 -> 1.0)
  Widget _staggered({
    required double begin,
    required double end,
    Offset slideOffset = const Offset(0, 22),
    bool elasticScale = false,
    required Widget child,
  }) {
    final isPreview = _PreviewSlideScope.isPreviewOf(context);
    return AnimatedBuilder(
      animation: _choreographyController,
      builder: (context, c) {
        final animVal = isPreview ? 0.0 : _choreographyController.value;
        final raw = ((animVal - begin) / (end - begin)).clamp(0.0, 1.0);
        final curved = elasticScale
            ? Curves.easeOutBack.transform(raw)
            : Curves.easeOutCubic.transform(raw);
        return Opacity(
          opacity: raw,
          child: Transform.translate(
            offset: Offset(
              slideOffset.dx * (1 - curved),
              slideOffset.dy * (1 - curved),
            ),
            child: elasticScale
                ? Transform.scale(scale: 0.86 + 0.14 * curved, child: c)
                : c,
          ),
        );
      },
      child: child,
    );
  }

  Widget _buildChapterContent(_StoryChapter chapter) {
    final content = switch (chapter) {
      _StoryChapter.ch01Prolog => _buildCh01Prolog(),
      _StoryChapter.ch02OpeningChapter => _buildCh02OpeningChapter(),
      _StoryChapter.ch03TimeOdyssey => _buildCh03TimeOdyssey(),
      _StoryChapter.ch04Chronotype => _buildCh04Chronotype(),
      _StoryChapter.ch05GenreExplorer => _buildCh05GenreExplorer(),
      _StoryChapter.ch06ListeningAge => _buildCh06ListeningAge(),
      _StoryChapter.ch07QuizGuessTop1 => _buildCh07QuizGuessTop1(),
      _StoryChapter.ch08CrateDiggingAlbums => _buildCh08CrateDiggingAlbums(),
      _StoryChapter.ch09Top5CountdownReel => _buildCh09Top5CountdownReel(),
      _StoryChapter.ch10CrownedTrack => _buildCh10CrownedTrack(),
      _StoryChapter.ch11DualMetricSpotlight => _buildCh11DualMetricSpotlight(),
      _StoryChapter.ch12FoilCardArtists => _buildCh12FoilCardArtists(),
      _StoryChapter.ch13SpecialArtistTribute => _buildCh13SpecialArtistTribute(),
      _StoryChapter.ch14MusicalPersona => _buildCh14MusicalPersona(),
      _StoryChapter.ch15FinalVaultCarousel => _buildCh15FinalVaultCarousel(),
    };

    return Center(
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: content,
      ),
    );
  }

  // BABAK 01 — Prolog
  Widget _buildCh01Prolog() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _staggered(
          begin: 0.0,
          end: 0.28,
          child: StorySmallCapsTag(text: _greeting.eyebrow),
        ),
        const SizedBox(height: 20),
        _staggered(
          begin: 0.16,
          end: 0.55,
          child: Text(
            _greeting.headline,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 34,
              fontWeight: FontWeight.w900,
              height: 1.12,
              letterSpacing: -0.6,
            ),
          ),
        ),
        const SizedBox(height: 14),
        _staggered(
          begin: 0.32,
          end: 0.72,
          child: Text(
            _greeting.subheadline,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.88),
              fontSize: 16,
              height: 1.48,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(height: 24),
        _staggered(
          begin: 0.52,
          end: 0.90,
          child: StoryGlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.touch_app_rounded,
                  color: AppTheme.accentCyan,
                  size: 18,
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    _isEn
                        ? 'Tap right to continue • Hold to hide HUD'
                        : 'Ketuk kanan untuk lanjut • Tahan layar untuk lihat visual murni',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // BABAK 02 — Langkah Pertama (Digital Clock + Ken Burns Cover)
  Widget _buildCh02OpeningChapter() {
    final first = widget.summary.firstSong!;
    final tsSec = widget.summary.firstSongPlayedAt ?? first.lastPlayedAt;
    final dt = DateTime.fromMillisecondsSinceEpoch(tsSec * 1000);
    final timeStr =
        '${dt.day}/${dt.month}/${dt.year} • ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _staggered(
          begin: 0.0,
          end: 0.30,
          child: StorySmallCapsTag(
            text: _isEn ? 'CHAPTER 02 • FIRST PLAY' : 'BABAK 02 • LANGKAH PERTAMA',
          ),
        ),
        const SizedBox(height: 12),
        _staggered(
          begin: 0.15,
          end: 0.50,
          child: AnimatedBuilder(
            animation: _choreographyController,
            builder: (_, _) {
              final t = (_choreographyController.value / 0.55).clamp(0.0, 1.0);
              final settled = t >= 0.96;
              final spinHour = ((t * 48).floor() % 24).toString().padLeft(2, '0');
              final spinMin = ((t * 97).floor() % 60).toString().padLeft(2, '0');
              return Text(
                settled ? timeStr : '${dt.year} • $spinHour:$spinMin',
                style: const TextStyle(
                  color: AppTheme.accentCyan,
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.4,
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 16),
        _staggered(
          begin: 0.25,
          end: 0.72,
          elasticScale: true,
          child: Tilt3DCard(
            child: StoryGlassCard(
              padding: const EdgeInsets.all(14),
              borderRadius: 26,
              child: AnimatedBuilder(
                animation: _ambientController,
                builder: (_, child) {
                  final kenBurnsScale =
                      1.0 + 0.06 * (0.5 + 0.5 * math.sin(_ambientController.value * math.pi * 2));
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Transform.scale(scale: kenBurnsScale, child: child),
                  );
                },
                child: ReumenkaStatsCover(
                  kind: StatsCoverKind.song,
                  label: first.title,
                  artwork: first.artworkRef,
                  size: 185,
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        _staggered(
          begin: 0.45,
          end: 0.85,
          child: Column(
            children: [
              Text(
                first.title,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 23,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                first.artist,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // BABAK 03 — Skala Waktu (Rolling Counter + Tap to Flip Analogy)
  Widget _buildCh03TimeOdyssey() {
    final s = widget.summary;
    final hoursStr = (s.totalMinutes / 60).toStringAsFixed(1);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _staggered(
          begin: 0.0,
          end: 0.30,
          child: StorySmallCapsTag(
            text: _isEn ? 'CHAPTER 03 • TIME ODYSSEY' : 'BABAK 03 • SKALA WAKTU',
          ),
        ),
        const SizedBox(height: 20),
        _staggered(
          begin: 0.20,
          end: 0.80,
          elasticScale: true,
          child: Flip3DCard(
            isFlipped: _timeCardFlipped,
            onTap: () {
              HapticFeedback.lightImpact();
              setState(() => _timeCardFlipped = !_timeCardFlipped);
            },
            front: StoryGlassCard(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 26),
              child: Column(
                children: [
                  AnimatedBuilder(
                    animation: _choreographyController,
                    builder: (_, _) {
                      final t = Curves.easeOutCubic.transform(
                        ((_choreographyController.value - 0.2) / 0.65)
                            .clamp(0.0, 1.0),
                      );
                      final val = (s.totalMinutes * t).round();
                      return Text(
                        '$val',
                        style: const TextStyle(
                          color: AppTheme.accentCyan,
                          fontSize: 66,
                          fontWeight: FontWeight.w900,
                          height: 1.0,
                          letterSpacing: -2.0,
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _isEn
                        ? 'minutes with your headphones on.'
                        : 'menit ditemani musik pilihanmu.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _isEn
                        ? 'Tap card to flip analogy'
                        : 'Ketuk kartu untuk balik analoginya',
                    style: const TextStyle(
                      color: Colors.white54,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
            back: StoryGlassCard(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 26),
              child: Column(
                children: [
                  const Icon(
                    Icons.all_inclusive_rounded,
                    color: AppTheme.accentCyan,
                    size: 38,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _isEn
                        ? 'Equal to $hoursStr hours nonstop!'
                        : 'Setara dengan $hoursStr jam nonstop!',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _isEn
                        ? 'Across ${s.activeDaysCount} active days & ${s.uniqueSongsCount} unique tracks.'
                        : 'Tersebar di ${s.activeDaysCount} hari aktif & ${s.uniqueSongsCount} lagu unik.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 13.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  // BABAK 04 — Pola Waktu Mendengar (Interactive Hour Slider)
  Widget _buildCh04Chronotype() {
    final s = widget.summary;
    final maxHour = s.hourlyDurationMs.fold<int>(1, math.max);
    final selectedSong = s.hourlyTopSongs[_selectedChronoHour];
    final hourStr = '${_selectedChronoHour.toString().padLeft(2, '0')}:00';

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _staggered(
          begin: 0.0,
          end: 0.30,
          child: StorySmallCapsTag(
            text: _isEn ? 'CHAPTER 04 • CHRONOTYPE' : 'BABAK 04 • POLA WAKTU',
          ),
        ),
        const SizedBox(height: 12),
        _staggered(
          begin: 0.16,
          end: 0.52,
          child: Text(
            '${_timeWindow.shortTag} — ${_timeWindow.label}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 21,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        const SizedBox(height: 14),
        _staggered(
          begin: 0.28,
          end: 0.80,
          child: StoryGlassCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 76,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: List.generate(24, (h) {
                      final ratio =
                          (s.hourlyDurationMs[h] / maxHour).clamp(0.08, 1.0);
                      final isSelected = h == _selectedChronoHour;
                      return Expanded(
                        child: GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _selectedChronoHour = h);
                          },
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 1.1),
                            height: 72 * ratio,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(4),
                              color: isSelected
                                  ? AppTheme.accentCyan
                                  : (h == s.peakHour
                                      ? _timeWindow.accentColor
                                      : Colors.white.withValues(alpha: 0.26)),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 2.5,
                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                    activeTrackColor: AppTheme.accentCyan,
                    inactiveTrackColor: Colors.white24,
                    thumbColor: AppTheme.accentCyan,
                  ),
                  child: Slider(
                    min: 0,
                    max: 23,
                    divisions: 23,
                    value: _selectedChronoHour.toDouble(),
                    onChanged: (v) {
                      final next = v.round();
                      if (next != _selectedChronoHour) {
                        HapticFeedback.selectionClick();
                        setState(() => _selectedChronoHour = next);
                      }
                    },
                  ),
                ),
                Text(
                  selectedSong != null
                      ? (_isEn
                          ? 'At $hourStr, you played "${selectedSong.title}" most.'
                          : 'Pada pukul $hourStr, kamu paling sering memutar "${selectedSong.title}".')
                      : (_isEn
                          ? 'At $hourStr, things were quiet.'
                          : 'Pada pukul $hourStr, belum ada lagu yang diputar.'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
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

  // BABAK 05 — Eksplorasi Genre Interaktif (Tap Genre -> Switches Audio!)
  Widget _buildCh05GenreExplorer() {
    final genres = widget.summary.topGenres.take(5).toList();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _staggered(
          begin: 0.0,
          end: 0.30,
          child: StorySmallCapsTag(
            text: _isEn ? 'CHAPTER 05 • GENRE EXPLORER' : 'BABAK 05 • EKSPLORASI GENRE',
          ),
        ),
        const SizedBox(height: 10),
        _staggered(
          begin: 0.16,
          end: 0.50,
          child: Text(
            _isEn
                ? 'Tap any genre to preview its signature sound'
                : 'Ketuk genre untuk dengar cuplikan lagunya langsung',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w900,
              height: 1.2,
            ),
          ),
        ),
        const SizedBox(height: 16),
        ...List.generate(genres.length, (i) {
          final g = genres[i];
          final active = _selectedGenreIdx == i;
          return _staggered(
            begin: 0.25 + (i * 0.08),
            end: 0.65 + (i * 0.07),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: GestureDetector(
                onTap: () {
                  HapticFeedback.mediumImpact();
                  setState(() => _selectedGenreIdx = i);
                  unawaited(_syncAudioForCurrentChapter(forceReload: true));
                },
                child: StoryGlassCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  borderRadius: 16,
                  rimColor: active ? AppTheme.accentCyan : Colors.white30,
                  child: Row(
                    children: [
                      Text(
                        '#${i + 1}',
                        style: TextStyle(
                          color: active ? AppTheme.accentCyan : Colors.white54,
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              g.genre,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 14.5,
                              ),
                            ),
                            Text(
                              '♪ ${g.topSong.title} • ${ReumenkaStatsEngine.formatDurationCompact(g.totalDurationMs, language: _language)}',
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
                      AnimatedEqualizerBars(
                        animation: _ambientController,
                        active: active,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  // BABAK 06 — Usia Jiwa Musik (Listening Age)
  Widget _buildCh06ListeningAge() {
    final avgYear = widget.summary.averageReleaseYear!;
    final ageSummary = ReumenkaStatsEngine.describeListeningAge(
      avgYear,
      language: _language,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _staggered(
          begin: 0.0,
          end: 0.30,
          child: StorySmallCapsTag(
            text: _isEn ? 'CHAPTER 06 • LISTENING AGE' : 'BABAK 06 • USIA JIWA MUSIK',
          ),
        ),
        const SizedBox(height: 18),
        _staggered(
          begin: 0.20,
          end: 0.80,
          elasticScale: true,
          child: Tilt3DCard(
            child: StoryGlassCard(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 26),
              child: Column(
                children: [
                  AnimatedBuilder(
                    animation: _choreographyController,
                    builder: (_, _) {
                      final t = Curves.easeOutCubic.transform(
                        ((_choreographyController.value - 0.2) / 0.65)
                            .clamp(0.0, 1.0),
                      );
                      final age = (ageSummary.musicalAge * t).round();
                      return Text(
                        '$age',
                        style: const TextStyle(
                          color: AppTheme.accentCyan,
                          fontSize: 68,
                          fontWeight: FontWeight.w900,
                          height: 1.0,
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 8),
                  Text(
                    ageSummary.eraTitle,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 21,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _isEn
                        ? 'Average release year: $avgYear'
                        : 'Rata-rata tahun rilis: $avgYear',
                    style: const TextStyle(
                      color: AppTheme.accentCyan,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    ageSummary.description,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 13.5,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  // BABAK 07 — Kuis Interaktif Tebak Lagu #1
  Widget _buildCh07QuizGuessTop1() {
    final winner = widget.summary.topSongsByPlays.isNotEmpty
        ? widget.summary.topSongsByPlays.first
        : widget.summary.topSongs.first;
    final answered = _guessedSongId != null;
    final isCorrect = _guessedSongId == winner.songId;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _staggered(
          begin: 0.0,
          end: 0.30,
          child: StorySmallCapsTag(
            text: _isEn ? 'CHAPTER 07 • TRIVIA QUIZ' : 'BABAK 07 • TEBAK LAGU #1',
          ),
        ),
        const SizedBox(height: 12),
        _staggered(
          begin: 0.16,
          end: 0.50,
          child: Text(
            answered
                ? (isCorrect
                    ? (_isEn
                        ? 'Nailed it! You know your #1 track.'
                        : 'Tepat sekali! Instingmu nggak meleset.')
                    : (_isEn
                        ? 'Close! Your #1 was "${winner.title}".'
                        : 'Hampir! Jawabannya adalah "${winner.title}".'))
                : (_isEn
                    ? 'Which track ruled your replay button?'
                    : 'Menurutmu, lagu mana yang paling sering kamu putar?'),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 21,
              fontWeight: FontWeight.w900,
              height: 1.2,
            ),
          ),
        ),
        const SizedBox(height: 16),
        ..._guessCandidates.map((song) {
          final isPicked = _guessedSongId == song.songId;
          final isWinner = song.songId == winner.songId;
          Color rim = Colors.white24;
          if (answered) {
            if (isWinner) rim = const Color(0xFF34D399);
            else if (isPicked) rim = const Color(0xFFFB7185);
          }

          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GestureDetector(
              onTap: answered
                  ? null
                  : () {
                      HapticFeedback.mediumImpact();
                      setState(() => _guessedSongId = song.songId);
                      unawaited(_syncAudioForCurrentChapter());
                    },
              child: StoryGlassCard(
                padding: const EdgeInsets.all(11),
                borderRadius: 18,
                rimColor: rim,
                child: Row(
                  children: [
                    ReumenkaStatsCover(
                      kind: StatsCoverKind.song,
                      label: song.title,
                      artwork: song.artworkRef,
                      size: 46,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            song.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            song.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white60,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (answered && isWinner)
                      const Icon(Icons.check_circle_rounded, color: Color(0xFF34D399))
                    else if (answered && isPicked)
                      const Icon(Icons.cancel_rounded, color: Color(0xFFFB7185)),
                  ],
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  // BABAK 08 — Crate Digging 3D Album
  Widget _buildCh08CrateDiggingAlbums() {
    final albums = widget.summary.topAlbums.take(6).toList();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _staggered(
          begin: 0.0,
          end: 0.30,
          child: StorySmallCapsTag(
            text: _isEn ? 'CHAPTER 08 • CRATE DIGGING' : 'BABAK 08 • PETI ALBUM',
          ),
        ),
        const SizedBox(height: 10),
        _staggered(
          begin: 0.16,
          end: 0.50,
          child: Text(
            _isEn
                ? 'Swipe through your top albums'
                : 'Geser ke kiri & kanan untuk memilah album favoritmu',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(height: 18),
        SizedBox(
          height: 270,
          child: PageView.builder(
            controller: _albumCrateController,
            itemCount: albums.length,
            onPageChanged: (idx) {
              HapticFeedback.selectionClick();
              setState(() => _focusedAlbumIdx = idx);
              unawaited(_syncAudioForCurrentChapter());
            },
            itemBuilder: (context, idx) {
              final album = albums[idx];
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Tilt3DCard(
                  child: StoryGlassCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        ReumenkaStatsCover(
                          kind: StatsCoverKind.album,
                          label: album.album,
                          entityKey: EntityCoverRepository.albumKey(
                            album.album,
                            album.artist,
                          ),
                          artwork: album.representativeArtwork,
                          size: 135,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '#${idx + 1} ${album.album}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${album.artist} • ${ReumenkaStatsEngine.formatDurationCompact(album.totalDurationMs, language: _language)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppTheme.accentCyan,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // BABAK 09 — Hitung Mundur Rol Kaset (#5 -> #4 -> #3 -> #2)
  Widget _buildCh09Top5CountdownReel() {
    final ranked = widget.summary.topSongsByPlays.take(5).toList();
    final countdown = ranked.length > 1
        ? ranked.sublist(1).reversed.toList() // #5 -> #2
        : ranked;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _staggered(
          begin: 0.0,
          end: 0.30,
          child: StorySmallCapsTag(
            text: _isEn ? 'CHAPTER 09 • COUNTDOWN REEL' : 'BABAK 09 • ROL KASET TOP 5',
          ),
        ),
        const SizedBox(height: 16),
        ...List.generate(countdown.length, (i) {
          final song = countdown[i];
          final rank = ranked.indexOf(song) + 1;
          final begin = (0.18 + i * 0.16).clamp(0.0, 0.80);
          final end = (begin + 0.25).clamp(0.1, 1.0);
          return _staggered(
            begin: begin,
            end: end,
            slideOffset: const Offset(0, -34),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: StoryGlassCard(
                padding: const EdgeInsets.all(11),
                borderRadius: 16,
                child: Row(
                  children: [
                    Text(
                      '#$rank',
                      style: const TextStyle(
                        color: AppTheme.accentCyan,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(width: 12),
                    ReumenkaStatsCover(
                      kind: StatsCoverKind.song,
                      label: song.title,
                      artwork: song.artworkRef,
                      size: 46,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            song.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 14.5,
                            ),
                          ),
                          Text(
                            '${song.artist} • ${song.playCount}x',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white60,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  // BABAK 10 — Sang Juara Utama (#1 Track + Save Playlist)
  Widget _buildCh10CrownedTrack() {
    final hero = widget.summary.topSongsByPlays.isNotEmpty
        ? widget.summary.topSongsByPlays.first
        : widget.summary.topSongs.first;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _staggered(
          begin: 0.0,
          end: 0.30,
          child: StorySmallCapsTag(
            text: _isEn ? 'CHAPTER 10 • #1 CROWNED TRACK' : 'BABAK 10 • JUARA UTAMA #1',
          ),
        ),
        const SizedBox(height: 16),
        _staggered(
          begin: 0.22,
          end: 0.72,
          elasticScale: true,
          child: Tilt3DCard(
            child: StoryGlassCard(
              padding: const EdgeInsets.all(16),
              borderRadius: 26,
              child: Column(
                children: [
                  ReumenkaStatsCover(
                    kind: StatsCoverKind.song,
                    label: hero.title,
                    artwork: hero.artworkRef,
                    size: 170,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    hero.title,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    hero.artist,
                    style: const TextStyle(
                      color: AppTheme.accentCyan,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '${hero.playCount}x • ${ReumenkaStatsEngine.formatDurationCompact(hero.totalDurationMs, language: _language)}',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        _staggered(
          begin: 0.60,
          end: 0.95,
          child: OutlinedButton.icon(
            onPressed: (_savedTopPlaylist || _savingTopPlaylist)
                ? null
                : _handleSaveTopPlaylist,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppTheme.accentCyan,
              side: BorderSide(
                color: AppTheme.accentCyan.withValues(alpha: 0.65),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
              ),
            ),
            icon: Icon(
              _savedTopPlaylist
                  ? Icons.check_circle_rounded
                  : Icons.playlist_add_rounded,
              size: 19,
            ),
            label: Text(
              _savedTopPlaylist
                  ? (_isEn ? 'Playlist Saved!' : 'Playlist Tersimpan!')
                  : (_isEn
                      ? 'Save ${ReumenkaStatsEngine.suggestedTopPlaylistName(widget.summary.period, language: _language)}'
                      : 'Simpan Playlist ${ReumenkaStatsEngine.suggestedTopPlaylistName(widget.summary.period, language: _language)}'),
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
            ),
          ),
        ),
      ],
    );
  }

  // BABAK 11 — Sorotan Metrik Ganda
  Widget _buildCh11DualMetricSpotlight() {
    final byPlays =
        widget.summary.mostReplayedTrack ?? widget.summary.topSongs.first;
    final byDuration =
        widget.summary.mostTimeSpentTrack ?? widget.summary.topSongs.first;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _staggered(
          begin: 0.0,
          end: 0.30,
          child: StorySmallCapsTag(
            text: _isEn ? 'CHAPTER 11 • DUAL METRICS' : 'BABAK 11 • METRIK GANDA',
          ),
        ),
        const SizedBox(height: 16),
        _staggered(
          begin: 0.22,
          end: 0.78,
          child: Row(
            children: [
              Expanded(
                child: StoryGlassCard(
                  padding: const EdgeInsets.all(13),
                  child: Column(
                    children: [
                      Text(
                        _isEn ? 'MOST REPLAYED' : 'SERING DIPUTAR',
                        style: const TextStyle(
                          color: AppTheme.accentCyan,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.0,
                        ),
                      ),
                      const SizedBox(height: 10),
                      ReumenkaStatsCover(
                        kind: StatsCoverKind.song,
                        label: byPlays.title,
                        artwork: byPlays.artworkRef,
                        size: 90,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        byPlays.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${byPlays.playCount}x',
                        style: const TextStyle(
                          color: AppTheme.accentCyan,
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: StoryGlassCard(
                  padding: const EdgeInsets.all(13),
                  child: Column(
                    children: [
                      Text(
                        _isEn ? 'LONGEST LISTENED' : 'PALING LAMA DIDENGAR',
                        style: const TextStyle(
                          color: Color(0xFF60A5FA),
                          fontSize: 9.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.0,
                        ),
                      ),
                      const SizedBox(height: 10),
                      ReumenkaStatsCover(
                        kind: StatsCoverKind.song,
                        label: byDuration.title,
                        artwork: byDuration.artworkRef,
                        size: 90,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        byDuration.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        ReumenkaStatsEngine.formatDurationCompact(
                          byDuration.totalDurationMs,
                          language: _language,
                        ),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xFF60A5FA),
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // BABAK 12 — Robek Bungkus Kartu Artis (Foil Card Pack + Tap-to-Flip)
  Widget _buildCh12FoilCardArtists() {
    final artists = widget.summary.topArtists.take(5).toList();

    if (!_foilTorn) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          StorySmallCapsTag(
            text: _isEn ? 'CHAPTER 12 • ARTIST PACK' : 'BABAK 12 • PAKET KARTU ARTIS',
          ),
          const SizedBox(height: 20),
          GestureDetector(
            onVerticalDragUpdate: (details) {
              if (details.delta.dy > 0) {
                setState(() {
                  _foilTearProgress =
                      (_foilTearProgress + details.delta.dy / 140).clamp(0.0, 1.0);
                  if (_foilTearProgress >= 0.75) {
                    HapticFeedback.heavyImpact();
                    _foilTorn = true;
                    unawaited(_syncAudioForCurrentChapter());
                  }
                });
              }
            },
            onTap: () {
              HapticFeedback.mediumImpact();
              setState(() => _foilTorn = true);
              unawaited(_syncAudioForCurrentChapter());
            },
            child: Transform.translate(
              offset: Offset(0, _foilTearProgress * 30),
              child: Container(
                width: 230,
                height: 300,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFF1E3A8A),
                      Color(0xFF00E5FF),
                      Color(0xFF6D28D9),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.white54, width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.accentCyan.withValues(alpha: 0.35),
                      blurRadius: 34,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.swipe_down_rounded, color: Colors.white, size: 44),
                    const SizedBox(height: 16),
                    const Text(
                      'REUMENKA WRAPPED',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.6,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _isEn
                          ? 'Swipe down or tap to tear open Top 5 Artists'
                          : 'Geser ke bawah atau ketuk untuk buka Top 5 Artis',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        StorySmallCapsTag(
          text: _isEn ? 'TOP 5 ARTISTS • TAP TO FLIP' : 'TOP 5 ARTIS • KETUK UNTUK BALIK',
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 295,
          child: PageView.builder(
            controller: _artistCardsController,
            itemCount: artists.length,
            onPageChanged: (idx) {
              HapticFeedback.selectionClick();
              setState(() => _focusedArtistIdx = idx);
              unawaited(_syncAudioForCurrentChapter());
            },
            itemBuilder: (context, idx) {
              final ar = artists[idx];
              final isFlipped = _flippedArtistCards.contains(idx);
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Flip3DCard(
                  isFlipped: isFlipped,
                  onTap: () {
                    HapticFeedback.lightImpact();
                    setState(() {
                      if (isFlipped) {
                        _flippedArtistCards.remove(idx);
                      } else {
                        _flippedArtistCards.add(idx);
                      }
                    });
                  },
                  front: StoryGlassCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        ReumenkaStatsCover(
                          kind: StatsCoverKind.artist,
                          label: ar.artist,
                          entityKey: EntityCoverRepository.artistKey(ar.artist),
                          artwork: ar.representativeArtwork,
                          size: 130,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          '#${idx + 1} ${ar.artist}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _isEn ? 'Tap card for stats' : 'Ketuk kartu lihat detail',
                          style: const TextStyle(
                            color: Colors.white54,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  back: StoryGlassCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '#${idx + 1} ${ar.artist}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppTheme.accentCyan,
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          '${ar.playCount}x',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 34,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          _isEn ? 'total plays' : 'total putar',
                          style: const TextStyle(color: Colors.white60),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '${ReumenkaStatsEngine.formatDurationCompact(ar.totalDurationMs, language: _language)} • ${ar.uniqueSongCount} ${_isEn ? 'tracks' : 'lagu'}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // BABAK 13 — Panggung Penghormatan Khusus
  Widget _buildCh13SpecialArtistTribute() {
    final hero = widget.summary.topArtists.first;
    final isH2H = H2HIdentityHelper.matchesText(hero.artist);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _staggered(
          begin: 0.0,
          end: 0.30,
          child: StorySmallCapsTag(
            text: _isEn ? 'CHAPTER 13 • SPECIAL TRIBUTE' : 'BABAK 13 • PENGHORMATAN KHUSUS',
          ),
        ),
        const SizedBox(height: 16),
        _staggered(
          begin: 0.22,
          end: 0.72,
          elasticScale: true,
          child: StoryGlassCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Stack(
                  alignment: Alignment.bottomRight,
                  children: [
                    ReumenkaStatsCover(
                      kind: StatsCoverKind.artist,
                      label: hero.artist,
                      entityKey: EntityCoverRepository.artistKey(hero.artist),
                      artwork: hero.representativeArtwork,
                      size: 132,
                    ),
                    if (isH2H)
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppTheme.surfaceDark,
                        ),
                        child: CustomPaint(
                          size: const Size(24, 24),
                          painter: H2HEmblemPainter(strokeColor: AppTheme.accentCyan),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  hero.artist,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _tributeLrcQuote != null
                      ? '"$_tributeLrcQuote"'
                      : (_isEn
                          ? 'Your undeniable #1 artist—${ReumenkaStatsEngine.formatDurationCompact(hero.totalDurationMs, language: _language)} of pure connection.'
                          : 'Artis #1 yang paling membekas—menemanimu selama ${ReumenkaStatsEngine.formatDurationCompact(hero.totalDurationMs, language: _language)}.'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _tributeLrcQuote != null
                        ? AppTheme.accentCyan
                        : Colors.white70,
                    fontSize: 13.5,
                    fontStyle: _tributeLrcQuote != null
                        ? FontStyle.italic
                        : FontStyle.normal,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // BABAK 14 — Kepribadian Musik (3D Pulsing Heart + Persona)
  Widget _buildCh14MusicalPersona() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _staggered(
          begin: 0.0,
          end: 0.30,
          child: StorySmallCapsTag(
            text: _isEn ? 'CHAPTER 14 • MUSICAL PERSONA' : 'BABAK 14 • KEPRIBADIAN MUSIK',
          ),
        ),
        const SizedBox(height: 18),
        _staggered(
          begin: 0.20,
          end: 0.65,
          elasticScale: true,
          child: AnimatedBuilder(
            animation: _ambientController,
            builder: (_, child) {
              final pulse = 1.0 +
                  0.07 * math.sin(_ambientController.value * math.pi * 8);
              return Transform.scale(scale: pulse, child: child);
            },
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.14),
                border: Border.all(color: Colors.white38, width: 1.6),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.accentCyan.withValues(alpha: 0.35),
                    blurRadius: 36,
                  ),
                ],
              ),
              child: Icon(_persona.icon, color: Colors.white, size: 48),
            ),
          ),
        ),
        const SizedBox(height: 18),
        _staggered(
          begin: 0.40,
          end: 0.85,
          child: StoryGlassCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                Text(
                  _persona.title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 25,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _persona.subtitle,
                  style: const TextStyle(
                    color: AppTheme.accentCyan,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  _persona.description,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 13.5,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // BABAK 15 — Cinderamata Akhir (Carousel 3 Kartu 9:16)
  Widget _buildCh15FinalVaultCarousel() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        StorySmallCapsTag(
          text: _isEn ? 'CHAPTER 15 • THE FINAL VAULT' : 'BABAK 15 • CINDERAMATA AKHIR',
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 390,
          child: PageView.builder(
            controller: _vaultCarouselController,
            itemCount: 3,
            onPageChanged: (idx) {
              HapticFeedback.selectionClick();
              setState(() => _focusedVaultCardIdx = idx);
            },
            itemBuilder: (context, idx) {
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: _buildVaultCard(idx),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildVaultCard(int cardIdx) {
    final s = widget.summary;
    final topSongs = s.topSongsByPlays.take(5).toList();
    final topArtists = s.topArtists.take(5).toList();

    if (cardIdx == 0) {
      return StoryGlassCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '${s.totalMinutes} ${_isEn ? 'MINUTES' : 'MENIT'}',
              style: const TextStyle(
                color: AppTheme.accentCyan,
                fontSize: 22,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _PosterColumn(
                    title: _isEn ? 'TOP SONGS' : 'TOP LAGU',
                    items: topSongs.map((e) => e.title).toList(),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _PosterColumn(
                    title: _isEn ? 'TOP ARTISTS' : 'TOP ARTIS',
                    items: topArtists.map((e) => e.artist).toList(),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    if (cardIdx == 1) {
      final topGenre =
          s.topGenres.isNotEmpty ? s.topGenres.first.genre : _timeWindow.shortTag;
      return StoryGlassCard(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(_timeWindow.icon, color: _timeWindow.accentColor, size: 42),
            const SizedBox(height: 12),
            Text(
              _timeWindow.shortTag,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _timeWindow.label,
              style: const TextStyle(color: AppTheme.accentCyan, fontSize: 13),
            ),
            const SizedBox(height: 18),
            Text(
              _isEn ? 'SIGNATURE VIBE' : 'VIBE UTAMA',
              style: const TextStyle(
                color: Colors.white54,
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              topGenre,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      );
    }

    return StoryGlassCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(_persona.icon, color: AppTheme.accentCyan, size: 46),
          const SizedBox(height: 14),
          Text(
            _persona.title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 23,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _persona.subtitle,
            style: const TextStyle(
              color: AppTheme.accentCyan,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            _persona.description,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 12.5,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _build9x16ExportCard(_ChapterConfig config) {
    final cleanName = widget.userName.trim();
    return StoryBackdropCanvas(
      palette: config.palette,
      motif: config.motif,
      animation: _ambientController,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
        child: Column(
          children: [
            Row(
              children: [
                Image.asset(
                  'assets/images/logo_reumenka.png',
                  width: 18,
                  height: 18,
                  errorBuilder: (_, _, _) => const Icon(
                    Icons.music_note_rounded,
                    color: Colors.white,
                    size: 16,
                  ),
                ),
                const SizedBox(width: 7),
                const Text(
                  'REUMENKA STATS',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.4,
                  ),
                ),
                const Spacer(),
                Text(
                  widget.summary.period.shortLabelFor(_language).toUpperCase(),
                  style: const TextStyle(
                    color: AppTheme.accentCyan,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Center(
                child: _buildExportFocusWidget(config.chapter),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Text(
                  cleanName.isEmpty
                      ? 'REUMENKA'
                      : '${cleanName.toUpperCase()} • REUMENKA',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.2,
                  ),
                ),
                const Spacer(),
                Text(
                  widget.summary.period.dateRangeTextFor(_language),
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExportFocusWidget(_StoryChapter chapter) {
    if (chapter == _StoryChapter.ch08CrateDiggingAlbums &&
        widget.summary.topAlbums.isNotEmpty) {
      final safe = _focusedAlbumIdx.clamp(0, widget.summary.topAlbums.length - 1);
      final album = widget.summary.topAlbums[safe];
      return StoryGlassCard(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ReumenkaStatsCover(
              kind: StatsCoverKind.album,
              label: album.album,
              entityKey: EntityCoverRepository.albumKey(album.album, album.artist),
              artwork: album.representativeArtwork,
              size: 170,
              borderRadius: BorderRadius.circular(18),
            ),
            const SizedBox(height: 16),
            Text(
              '#${safe + 1} ${album.album}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 19,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              album.artist,
              style: const TextStyle(color: AppTheme.accentCyan, fontSize: 14),
            ),
          ],
        ),
      );
    }

    if (chapter == _StoryChapter.ch12FoilCardArtists &&
        widget.summary.topArtists.isNotEmpty) {
      final safe = _focusedArtistIdx.clamp(0, widget.summary.topArtists.length - 1);
      final ar = widget.summary.topArtists[safe];
      return StoryGlassCard(
        padding: const EdgeInsets.all(22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ReumenkaStatsCover(
              kind: StatsCoverKind.artist,
              label: ar.artist,
              entityKey: EntityCoverRepository.artistKey(ar.artist),
              artwork: ar.representativeArtwork,
              size: 165,
            ),
            const SizedBox(height: 16),
            Text(
              '#${safe + 1} ${ar.artist}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${ar.playCount}x • ${ReumenkaStatsEngine.formatDurationCompact(ar.totalDurationMs, language: _language)}',
              style: const TextStyle(color: AppTheme.accentCyan, fontSize: 13.5),
            ),
          ],
        ),
      );
    }

    if (chapter == _StoryChapter.ch15FinalVaultCarousel) {
      return _buildVaultCard(_focusedVaultCardIdx);
    }

    return _buildChapterContent(chapter);
  }
}

extension on SongStatItem {
  String get pathOrEmpty => filePath;
}

class _TinyHudButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _TinyHudButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(6.5),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.black.withValues(alpha: 0.36),
          border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
        ),
        child: Icon(icon, color: Colors.white, size: 16),
      ),
    );
  }
}

class _PosterColumn extends StatelessWidget {
  final String title;
  final List<String> items;

  const _PosterColumn({required this.title, required this.items});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: AppTheme.accentCyan,
            fontSize: 10,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.0,
          ),
        ),
        const SizedBox(height: 6),
        ...List.generate(items.length, (i) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 5),
            child: Text(
              '${i + 1}. ${items[i]}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: i == 0 ? Colors.white : Colors.white70,
                fontWeight: i == 0 ? FontWeight.w800 : FontWeight.w600,
                fontSize: 11.5,
              ),
            ),
          );
        }),
      ],
    );
  }
}

class _PreviewSlideScope extends InheritedWidget {
  final bool isPreview;

  const _PreviewSlideScope({
    required this.isPreview,
    required super.child,
  });

  static bool isPreviewOf(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<_PreviewSlideScope>()
            ?.isPreview ??
        false;
  }

  @override
  bool updateShouldNotify(covariant _PreviewSlideScope oldWidget) =>
      oldWidget.isPreview != isPreview;
}
