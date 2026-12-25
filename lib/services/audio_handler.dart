import 'dart:async';
import 'dart:io';
import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:reumenka/data/models/song_model.dart';
import 'package:reumenka/data/repositories/favorite_repository.dart';
import 'package:reumenka/data/repositories/history_repository.dart';
import 'package:reumenka/services/music_scanner_service.dart';
import 'package:reumenka/services/session_tracking_service.dart';
import 'package:rxdart/rxdart.dart';

enum PlaybackMode {
  sequential,
  repeatAll,
  repeatOne,
  shuffle,
}

class ReumenkaAudioHandler extends BaseAudioHandler with QueueHandler, SeekHandler {
  final AudioPlayer _player = AudioPlayer();
  List<SongModel> _currentPlaylist = [];
  List<int> _shuffledIndices = [];
  int _currentIndex = -1;
  int _shufflePointer = 0;

  // PELACAK DURASI PEMUTARAN NYATA (60 DETIK)
  Timer? _playbackTrackerTimer;
  int _activeListeningSeconds = 0;
  int? _trackingSongId;
  bool _hasRecordedCurrentSong = false;

  final BehaviorSubject<PlaybackMode> _playbackModeSubject =
      BehaviorSubject<PlaybackMode>.seeded(PlaybackMode.repeatAll);
  final BehaviorSubject<bool> _favoriteSubject =
      BehaviorSubject<bool>.seeded(false);

  Stream<PlaybackMode> get playbackModeStream => _playbackModeSubject.stream;
  PlaybackMode get currentPlaybackMode => _playbackModeSubject.value;

  Stream<bool> get currentFavoriteStream => _favoriteSubject.stream;
  bool get isCurrentFavorite => _favoriteSubject.value;

  Uri? _fallbackLogoArtUri;
  static const MethodChannel _widgetChannel = MethodChannel('com.reumenka.player/media_store');
  String _lastWidgetStateKey = '';

  ReumenkaAudioHandler() {
    _initAudioStreams();
  }

  void _initAudioStreams() {
    _player.playbackEventStream.listen((PlaybackEvent event) {
      _publishPlaybackState();
    });

    _player.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed) {
        _handleSongCompletion();
      }
    });
  }

  List<MediaControl> _buildNotificationControls(bool playing) {
    final modeControl = switch (currentPlaybackMode) {
      PlaybackMode.repeatAll => MediaControl.custom(
          androidIcon: 'drawable/ic_notif_repeat_all',
          label: 'Ulangi Semua',
          name: 'cycle_mode',
        ),
      PlaybackMode.repeatOne => MediaControl.custom(
          androidIcon: 'drawable/ic_notif_repeat_one',
          label: 'Ulangi 1 Lagu',
          name: 'cycle_mode',
        ),
      PlaybackMode.shuffle => MediaControl.custom(
          androidIcon: 'drawable/ic_notif_shuffle',
          label: 'Acak Lagu',
          name: 'cycle_mode',
        ),
      PlaybackMode.sequential => MediaControl.custom(
          androidIcon: 'drawable/ic_notif_sequential',
          label: 'Putar Urut',
          name: 'cycle_mode',
        ),
    };

    final favControl = MediaControl.custom(
      androidIcon: _favoriteSubject.value
          ? 'drawable/ic_notif_favorite_on'
          : 'drawable/ic_notif_favorite_off',
      label: _favoriteSubject.value ? 'Hapus Favorit' : 'Favorit',
      name: 'toggle_favorite',
    );

    return [
      modeControl,
      MediaControl.skipToPrevious,
      if (playing) MediaControl.pause else MediaControl.play,
      MediaControl.skipToNext,
      favControl,
    ];
  }

  void _publishPlaybackState() {
    final playing = _player.playing;
    playbackState.add(
      playbackState.value.copyWith(
        controls: _buildNotificationControls(playing),
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        },
        androidCompactActionIndices: const [1, 2, 3],
        processingState: const {
          ProcessingState.idle: AudioProcessingState.idle,
          ProcessingState.loading: AudioProcessingState.loading,
          ProcessingState.buffering: AudioProcessingState.buffering,
          ProcessingState.ready: AudioProcessingState.ready,
          ProcessingState.completed: AudioProcessingState.completed,
        }[_player.processingState]!,
        playing: playing,
        updatePosition: _player.position,
        bufferedPosition: _player.bufferedPosition,
        speed: _player.speed,
        queueIndex: _currentIndex,
        repeatMode: switch (currentPlaybackMode) {
          PlaybackMode.repeatOne => AudioServiceRepeatMode.one,
          PlaybackMode.repeatAll => AudioServiceRepeatMode.all,
          PlaybackMode.shuffle || PlaybackMode.sequential => AudioServiceRepeatMode.none,
        },
        shuffleMode: currentPlaybackMode == PlaybackMode.shuffle
            ? AudioServiceShuffleMode.all
            : AudioServiceShuffleMode.none,
      ),
    );
    _syncHomeWidgets(playing: playing);
  }

  void _syncHomeWidgets({required bool playing}) {
    final item = mediaItem.value;
    final title = item?.title ?? '';
    final artist = item?.artist ?? '';
    final uri = item?.artUri;
    final artPath = (uri != null && uri.scheme == 'file') ? uri.toFilePath() : '';
    final stateKey = '$title|$artist|$playing|$artPath';
    if (stateKey == _lastWidgetStateKey || title.isEmpty) return;
    _lastWidgetStateKey = stateKey;

    unawaited(
      _widgetChannel.invokeMethod('updateHomeWidgets', {
        'title': title,
        'artist': artist,
        'isPlaying': playing,
        'artPath': artPath,
      }).catchError((_) {}),
    );
  }

  void _startPlaybackTracking(SongModel song) {
    _playbackTrackerTimer?.cancel();
    _activeListeningSeconds = 0;
    _hasRecordedCurrentSong = false;
    _trackingSongId = song.id;

    if (_trackingSongId == null) return;

    _playbackTrackerTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_player.playing) {
        _activeListeningSeconds++;

        if (_activeListeningSeconds >= 60 && !_hasRecordedCurrentSong) {
          _hasRecordedCurrentSong = true;
          HistoryRepository.instance.recordPlay(_trackingSongId!);
          timer.cancel();
        }
      }
    });
  }

  void _stopPlaybackTracking() {
    _playbackTrackerTimer?.cancel();
    _playbackTrackerTimer = null;
  }

  Future<void> _handleSongCompletion() async {
    if (!_hasRecordedCurrentSong && _trackingSongId != null && _activeListeningSeconds >= 30) {
      _hasRecordedCurrentSong = true;
      await HistoryRepository.instance.recordPlay(_trackingSongId!);
    }

    SessionTrackingService.instance.commitCurrentSession(forcedCompleted: true);
    _stopPlaybackTracking();

    switch (currentPlaybackMode) {
      case PlaybackMode.repeatOne:
        await _player.seek(Duration.zero);
        await _player.play();
        break;
      case PlaybackMode.repeatAll:
        await skipToNext();
        break;
      case PlaybackMode.shuffle:
        await skipToNext();
        break;
      case PlaybackMode.sequential:
        if (_currentIndex + 1 < _currentPlaylist.length) {
          await skipToNext();
        } else {
          await _player.stop();
        }
        break;
    }
  }

  Future<void> playSongList(List<SongModel> songs, int startIndex) async {
    if (songs.isEmpty || startIndex < 0 || startIndex >= songs.length) return;

    _currentPlaylist = List.from(songs);
    _currentIndex = startIndex;
    _generateShufflePool();

    final queueItems = _currentPlaylist.map((song) => _toMediaItem(song)).toList();
    queue.add(queueItems);
    await _loadAndPlayCurrent();
  }

  MediaItem _toMediaItem(SongModel song, {Uri? artUri}) {
    return MediaItem(
      id: song.id.toString(),
      title: song.title,
      artist: song.artist,
      album: song.album,
      duration: Duration(milliseconds: song.durationMs),
      artUri: artUri,
      extras: {'mediaStoreId': song.mediaStoreId, 'filePath': song.filePath},
    );
  }

  void _generateShufflePool() {
    _shuffledIndices = List.generate(_currentPlaylist.length, (i) => i);
    _shuffledIndices.shuffle();
    _shufflePointer = _shuffledIndices.indexOf(_currentIndex);
    if (_shufflePointer == -1) _shufflePointer = 0;
  }

  Future<Uri?> _getFallbackLogoUri() async {
    if (_fallbackLogoArtUri != null) {
      final f = File(_fallbackLogoArtUri!.toFilePath());
      if (f.existsSync()) return _fallbackLogoArtUri;
    }
    try {
      final tempDir = await getTemporaryDirectory();
      final dir = Directory(p.join(tempDir.path, 'reumenka_notif_art'));
      if (!dir.existsSync()) dir.createSync(recursive: true);

      final fallbackFile = File(p.join(dir.path, 'reumenka_default_logo.png'));
      if (!fallbackFile.existsSync()) {
        final byteData = await rootBundle.load('assets/images/logo_reumenka.png');
        await fallbackFile.writeAsBytes(byteData.buffer.asUint8List());
      }
      _fallbackLogoArtUri = Uri.file(fallbackFile.path);
      return _fallbackLogoArtUri;
    } catch (_) {
      return null;
    }
  }

  Future<Uri?> _resolveNotificationArtUri(SongModel song) async {
    try {
      final artBytes = await MusicScannerService.instance.getSongArtwork(
        song.mediaStoreId,
        filePath: song.filePath,
      );
      if (artBytes != null && artBytes.isNotEmpty) {
        final tempDir = await getTemporaryDirectory();
        final dir = Directory(p.join(tempDir.path, 'reumenka_notif_art'));
        if (!dir.existsSync()) dir.createSync(recursive: true);

        // Bersihkan file cover notifikasi sementara sebelumnya agar cache tidak menumpuk
        for (final entity in dir.listSync()) {
          if (entity is File && p.basename(entity.path).startsWith('art_')) {
            try {
              entity.deleteSync();
            } catch (_) {}
          }
        }

        final artFile = File(p.join(dir.path, 'art_${song.mediaStoreId}_${song.dateModified}.jpg'));
        await artFile.writeAsBytes(artBytes);
        return Uri.file(artFile.path);
      }
    } catch (_) {}

    return await _getFallbackLogoUri();
  }

  Future<void> _refreshNotificationMetadataAndFavorite(SongModel song) async {
    final activeSong = currentSong;
    if (activeSong == null || activeSong.mediaStoreId != song.mediaStoreId) return;

    final isFav = song.id != null ? await FavoriteRepository.instance.isFavorite(song.id!) : false;
    final artUri = await _resolveNotificationArtUri(song);

    final stillSame = currentSong;
    if (stillSame == null || stillSame.mediaStoreId != song.mediaStoreId) return;

    _favoriteSubject.add(isFav);
    mediaItem.add(_toMediaItem(stillSame, artUri: artUri));
    _publishPlaybackState();
  }

  Future<void> _loadAndPlayCurrent() async {
    if (_currentIndex < 0 || _currentIndex >= _currentPlaylist.length) return;

    final song = _currentPlaylist[_currentIndex];

    mediaItem.add(_toMediaItem(song, artUri: await _getFallbackLogoUri()));
    _startPlaybackTracking(song);
    SessionTrackingService.instance.startTracking(song);

    // Muat sampul asli & status favorit untuk notifikasi tanpa menunda audio
    unawaited(_refreshNotificationMetadataAndFavorite(song));

    try {
      if (song.filePath.isNotEmpty && File(song.filePath).existsSync()) {
        await _player.setFilePath(song.filePath);
      } else if (song.contentUri != null && song.contentUri!.isNotEmpty) {
        await _player.setAudioSource(AudioSource.uri(Uri.parse(song.contentUri!)));
      }
      await _player.play();
    } catch (e) {
      debugPrint('[AUDIO] Gagal memutar lagu: $e');
    }
  }

  /// Memperbarui metadata, sampul, atau path lagu di dalam antrean aktif
  void updateSongInQueue(SongModel updatedSong) {
    final idx = _currentPlaylist.indexWhere(
      (s) => (s.id != null && s.id == updatedSong.id) || s.mediaStoreId == updatedSong.mediaStoreId,
    );
    if (idx == -1) return;

    _currentPlaylist[idx] = updatedSong;
    final queueItems = _currentPlaylist.map((song) => _toMediaItem(song)).toList();
    queue.add(queueItems);

    if (idx == _currentIndex) {
      mediaItem.add(queueItems[idx]);
      unawaited(_refreshNotificationMetadataAndFavorite(updatedSong));
    }
  }

  Future<void> refreshActiveArtwork() async {
    final song = currentSong;
    if (song == null) return;
    await _refreshNotificationMetadataAndFavorite(song);
  }

  Future<bool> toggleCurrentFavorite() async {
    final song = currentSong;
    if (song == null || song.id == null) return _favoriteSubject.value;

    final newFav = await FavoriteRepository.instance.toggleFavorite(song.id!);
    _favoriteSubject.add(newFav);
    _publishPlaybackState();
    return newFav;
  }

  void syncFavoriteStatus(int songId, bool isFavorite) {
    final song = currentSong;
    if (song != null && song.id == songId && _favoriteSubject.value != isFavorite) {
      _favoriteSubject.add(isFavorite);
      _publishPlaybackState();
    }
  }

  void setPlaybackMode(PlaybackMode mode) {
    if (mode == PlaybackMode.shuffle) {
      _generateShufflePool();
    }
    _playbackModeSubject.add(mode);
    _publishPlaybackState();
  }

  Future<void> shufflePlay(List<SongModel> songs) async {
    if (songs.isEmpty) return;
    setPlaybackMode(PlaybackMode.shuffle);
    final randomIndex = _shuffledIndices.isNotEmpty ? _shuffledIndices.first : 0;
    await playSongList(songs, randomIndex);
  }

  PlaybackMode cyclePlaybackMode() {
    final nextMode = switch (currentPlaybackMode) {
      PlaybackMode.repeatAll => PlaybackMode.repeatOne,
      PlaybackMode.repeatOne => PlaybackMode.shuffle,
      PlaybackMode.shuffle => PlaybackMode.sequential,
      PlaybackMode.sequential => PlaybackMode.repeatAll,
    };
    setPlaybackMode(nextMode);
    return nextMode;
  }

  @override
  Future<dynamic> customAction(String name, [Map<String, dynamic>? extras]) async {
    if (name == 'cycle_mode') {
      return cyclePlaybackMode().name;
    } else if (name == 'toggle_favorite') {
      return await toggleCurrentFavorite();
    }
    return super.customAction(name, extras);
  }

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> skipToNext() async {
    if (_currentPlaylist.isEmpty) return;
    _stopPlaybackTracking();

    if (currentPlaybackMode == PlaybackMode.shuffle) {
      if (_shuffledIndices.isEmpty) _generateShufflePool();
      _shufflePointer = (_shufflePointer + 1) % _shuffledIndices.length;
      _currentIndex = _shuffledIndices[_shufflePointer];
    } else {
      if (_currentIndex + 1 < _currentPlaylist.length) {
        _currentIndex++;
      } else {
        if (currentPlaybackMode == PlaybackMode.repeatAll) {
          _currentIndex = 0;
        } else {
          return;
        }
      }
    }
    await _loadAndPlayCurrent();
  }

  @override
  Future<void> skipToPrevious() async {
    if (_currentPlaylist.isEmpty) return;
    _stopPlaybackTracking();

    if (_player.position.inSeconds > 3) {
      await _player.seek(Duration.zero);
      return;
    }

    if (currentPlaybackMode == PlaybackMode.shuffle) {
      if (_shuffledIndices.isEmpty) _generateShufflePool();
      _shufflePointer = (_shufflePointer - 1 + _shuffledIndices.length) % _shuffledIndices.length;
      _currentIndex = _shuffledIndices[_shufflePointer];
    } else {
      if (_currentIndex - 1 >= 0) {
        _currentIndex--;
      } else {
        _currentIndex = _currentPlaylist.length - 1;
      }
    }
    await _loadAndPlayCurrent();
  }

  @override
  Future<void> stop() async {
    _stopPlaybackTracking();
    SessionTrackingService.instance.commitCurrentSession();
    await _player.stop();
    await super.stop();
  }

  AudioPlayer get player => _player;
  List<SongModel> get currentPlaylist => _currentPlaylist;
  int get currentIndex => _currentIndex;
  SongModel? get currentSong =>
      (_currentIndex >= 0 && _currentIndex < _currentPlaylist.length)
          ? _currentPlaylist[_currentIndex]
          : null;
}
