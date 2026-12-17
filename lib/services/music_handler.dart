import 'dart:io';
import 'dart:math';
import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import '../models/song.dart';
import 'music_api.dart';

class MusicHandler extends BaseAudioHandler {
  MusicHandler(this._api) {
    _player.playbackEventStream.listen((_) => _broadcast());
    _player.playerStateStream.listen((state) {
      _broadcast();
      if (state.processingState == ProcessingState.completed &&
          !_isLoadingTrack) {
        _onTrackCompleted();
      }
    });
    _player.durationStream.listen((dur) {
      final current = mediaItem.value;
      if (dur != null && current != null && current.duration != dur) {
        mediaItem.add(current.copyWith(duration: dur));
      }
    });
  }

  final MusicApi _api;
  final AudioPlayer _player = AudioPlayer();
  final List<Song> _songs = [];
  int _index = -1;
  bool _shuffle = false;
  bool _autoNext = true;
  bool _handlingComplete = false;
  bool _isLoadingTrack = false;
  int _playRequestId = 0;

  final Map<String, ({String url, DateTime expiresAt})> _urlCache = {};
  final Set<String> _resolvingIds = {};

  bool get autoNext => _autoNext;

  Song? get currentSong =>
      (_index >= 0 && _index < _songs.length) ? _songs[_index] : null;

  /// Panggil saat hasil pencarian muncul atau halaman playlist dibuka
  /// agar URL 5 lagu pertama langsung siap sebelum diklik
  Future<void> warmUpSongs(List<Song> songs, {int limit = 5}) async {
    for (final song in songs.take(limit)) {
      if (song.isDownloaded && song.localPath != null) continue;
      _getStreamUrl(song).catchError((_) => '');
    }
  }

  Future<String> _getStreamUrl(Song song) async {
    if (song.isDownloaded && song.localPath != null) {
      return song.localPath!;
    }
    final cached = _urlCache[song.id];
    if (cached != null && DateTime.now().isBefore(cached.expiresAt)) {
      return cached.url;
    }

    if (_resolvingIds.contains(song.id)) {
      while (_resolvingIds.contains(song.id)) {
        await Future.delayed(const Duration(milliseconds: 100));
      }
      final afterWait = _urlCache[song.id];
      if (afterWait != null) return afterWait.url;
    }

    _resolvingIds.add(song.id);
    try {
      final url = await _api.resolveMp3(song.id);
      _urlCache[song.id] = (
        url: url,
        expiresAt: DateTime.now().add(const Duration(minutes: 15)),
      );
      return url;
    } finally {
      _resolvingIds.remove(song.id);
    }
  }

  Future<void> playQueue(List<Song> songs, {int initialIndex = 0}) async {
    if (songs.isEmpty) return;
    _songs
      ..clear()
      ..addAll(songs);
    _index = initialIndex.clamp(0, _songs.length - 1);
    queue.add(_songs.map(_toMediaItem).toList());
    await _playAtIndex(_index);
  }

  Future<void> playSong(Song song, {List<Song>? contextQueue}) async {
    if (contextQueue != null && contextQueue.isNotEmpty) {
      final idx = contextQueue.indexWhere((s) => s.id == song.id);
      await playQueue(contextQueue, initialIndex: idx >= 0 ? idx : 0);
      return;
    }

    final existingIdx = _songs.indexWhere((s) => s.id == song.id);
    if (existingIdx >= 0) {
      _songs[existingIdx] = song;
      _index = existingIdx;
    } else {
      _songs.add(song);
      _index = _songs.length - 1;
    }

    queue.add(_songs.map(_toMediaItem).toList());
    await _playAtIndex(_index);
  }

  Future<void> _onTrackCompleted() async {
    if (_handlingComplete || _isLoadingTrack || !_autoNext || _songs.isEmpty) {
      return;
    }
    if (_songs.length == 1) {
      await _player.seek(Duration.zero);
      await _player.pause();
      return;
    }

    _handlingComplete = true;
    try {
      await skipToNext(isAutoSkip: true);
    } catch (_) {
    } finally {
      _handlingComplete = false;
    }
  }

  Future<void> _playAtIndex(int targetIndex, {bool isAutoSkip = false}) async {
    if (_songs.isEmpty) return;
    final reqId = ++_playRequestId;
    _isLoadingTrack = true;

    _index = targetIndex % _songs.length;
    final song = _songs[_index];
    final tag = _toMediaItem(song);
    mediaItem.add(tag);

    try {
      await _player.stop();
      if (reqId != _playRequestId) return;

      final AudioSource source;
      if (song.isDownloaded && song.localPath != null) {
        source = AudioSource.file(song.localPath!, tag: tag);
      } else {
        final streamUrl = await _getStreamUrl(song);
        if (reqId != _playRequestId) return;

        final dir = await getTemporaryDirectory();
        final cacheFile = File('${dir.path}/stream_${song.id}.mp3');
        source = LockCachingAudioSource(
          Uri.parse(streamUrl),
          cacheFile: cacheFile,
          tag: tag,
        );
      }

      final dur = await _player.setAudioSource(source, preload: true);
      if (reqId != _playRequestId) return;

      if (dur != null) {
        mediaItem.add(tag.copyWith(duration: dur));
      }

      // Tanpa await agar _isLoadingTrack langsung false & prefetch segera jalan
      _player.play();

      // Siapkan 3 lagu berikutnya di antrean supaya pas Next langsung bunyi
      _prefetchUpcoming();
    } catch (_) {
      // Hapus cache URL kalau link bermasalah, tapi JANGAN auto-skip saat user baru klik lagu
      _urlCache.remove(song.id);
      if (isAutoSkip && _songs.length > 1 && reqId == _playRequestId) {
        await _playAtIndex((_index + 1) % _songs.length, isAutoSkip: true);
      }
    } finally {
      if (reqId == _playRequestId) {
        _isLoadingTrack = false;
      }
    }
  }

  void _prefetchUpcoming() {
    if (_songs.length <= 1) return;
    final upcoming = <Song>[];
    for (int i = 1; i <= 3 && i < _songs.length; i++) {
      upcoming.add(_songs[(_index + i) % _songs.length]);
    }
    warmUpSongs(upcoming, limit: 3);
  }

  MediaItem _toMediaItem(Song song) => MediaItem(
        id: song.id,
        title: song.title,
        artist: song.artist,
        album: song.album,
        artUri: song.artUri,
      );

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> skipToNext({bool isAutoSkip = false}) async {
    if (_songs.isEmpty) return;
    if (_shuffle && _songs.length > 1) {
      final rnd = Random();
      int nextIdx = _index;
      while (nextIdx == _index) {
        nextIdx = rnd.nextInt(_songs.length);
      }
      await _playAtIndex(nextIdx, isAutoSkip: isAutoSkip);
      return;
    }
    await _playAtIndex((_index + 1) % _songs.length, isAutoSkip: isAutoSkip);
  }

  @override
  Future<void> skipToPrevious() async {
    if (_player.position.inSeconds > 3) {
      await seek(Duration.zero);
      return;
    }
    if (_songs.isEmpty) return;
    await _playAtIndex((_index - 1 + _songs.length) % _songs.length);
  }

  @override
  Future<dynamic> customAction(String name,
      [Map<String, dynamic>? extras]) async {
    if (name == 'shuffle') {
      _shuffle = !_shuffle;
      await _player.setShuffleModeEnabled(_shuffle);
      _broadcast();
    } else if (name == 'auto_next') {
      _autoNext = !_autoNext;
      _broadcast();
    }
    return super.customAction(name, extras);
  }

  @override
  Future<void> stop() async {
    _playRequestId++;
    _isLoadingTrack = false;
    await _player.stop();
    await super.stop();
  }

  void _broadcast() {
    final playing = _player.playing;
    playbackState.add(PlaybackState(
      controls: [
        MediaControl.skipToPrevious,
        playing ? MediaControl.pause : MediaControl.play,
        MediaControl.skipToNext,
        MediaControl.stop,
      ],
      systemActions: const {
        MediaAction.seek,
        MediaAction.seekForward,
        MediaAction.seekBackward,
      },
      androidCompactActionIndices: const [0, 1, 2],
      processingState: _map(_player.processingState),
      playing: playing,
      updatePosition: _player.position,
      bufferedPosition: _player.bufferedPosition,
      speed: _player.speed,
      shuffleMode: _shuffle
          ? AudioServiceShuffleMode.all
          : AudioServiceShuffleMode.none,
    ));
  }

  AudioProcessingState _map(ProcessingState s) => switch (s) {
        ProcessingState.idle => AudioProcessingState.idle,
        ProcessingState.loading => AudioProcessingState.loading,
        ProcessingState.buffering => AudioProcessingState.buffering,
        ProcessingState.ready => AudioProcessingState.ready,
        ProcessingState.completed => AudioProcessingState.completed,
      };
}
