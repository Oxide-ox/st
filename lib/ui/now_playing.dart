import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../state/app_state.dart';
import 'glass.dart';
import 'home_shell.dart';

Future<void> showNowPlaying(BuildContext context) {
  return Navigator.of(context).push(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => const NowPlayingPage(),
    ),
  );
}

class NowPlayingPage extends StatefulWidget {
  const NowPlayingPage({super.key});

  @override
  State<NowPlayingPage> createState() => _NowPlayingPageState();
}

class _NowPlayingPageState extends State<NowPlayingPage> {
  double? _dragMs;
  String? _checkedItemId;
  bool _showLyrics = true;

  String _fmt(Duration d) {
    final totalSec = d.inSeconds.clamp(0, 359999);
    final m = (totalSec ~/ 60).toString();
    final s = (totalSec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  int _findActiveLyricIndex(List<LyricLine> lyrics, Duration pos) {
    if (lyrics.isEmpty) return -1;
    int active = -1;
    for (int i = 0; i < lyrics.length; i++) {
      if (pos >= lyrics[i].time) {
        active = i;
      } else {
        break;
      }
    }
    return active;
  }

  void _ensureLyricsLoaded(AppState state, MediaItem item) {
    if (_checkedItemId == item.id) return;
    _checkedItemId = item.id;
    if (!state.isLoadingLyrics && state.syncedLyrics.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        state.fetchSyncedLyrics(item.title, item.artist ?? '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final h = state.handler;

    return StreamBuilder<MediaItem?>(
      stream: h.mediaItem,
      builder: (context, snap) {
        final item = snap.data;
        if (item == null) {
          return const Scaffold(
            backgroundColor: Color(0xFF04060E),
            body: Center(child: CircularProgressIndicator()),
          );
        }

        _ensureLyricsLoaded(state, item);
        final currentSong = h.currentSong;
        final sourceLabel = (item.album != null && item.album!.trim().isNotEmpty)
            ? item.album!
            : (item.artist?.isNotEmpty == true ? item.artist! : 'Mokalanc');

        return Scaffold(
          backgroundColor: const Color(0xFF04060E),
          body: Stack(
            children: [
              Positioned.fill(child: AlbumBackdrop(art: item.artUri)),
              SafeArea(
                child: Column(
                  children: [
                    // Baris atas dengan tombol GlassBox
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                      child: Row(
                        children: [
                          GestureDetector(
                            onTap: () => Navigator.of(context).pop(),
                            child: const GlassBox(
                              radius: 14,
                              padding: EdgeInsets.all(8),
                              child: Icon(
                                Icons.keyboard_arrow_down_rounded,
                                color: Colors.white,
                                size: 26,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Text(
                                  'PUTAR DARI MOKALANC',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 1.1,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  sourceLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          GestureDetector(
                            onTap: currentSong == null
                                ? null
                                : () => showSongActions(context, currentSong),
                            child: const GlassBox(
                              radius: 14,
                              padding: EdgeInsets.all(8),
                              child: Icon(
                                Icons.more_vert_rounded,
                                color: Colors.white,
                                size: 24,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Isi halaman yang bisa di-scroll
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(24, 14, 24, 32),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Cover album dibungkus GlassBox
                            AspectRatio(
                              aspectRatio: 1,
                              child: GlassBox(
                                radius: 22,
                                padding: const EdgeInsets.all(4),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(18),
                                  child: item.artUri == null
                                      ? const ColoredBox(
                                          color: Color(0xFF12152B),
                                          child: Icon(
                                            Icons.music_note_rounded,
                                            color: Colors.white54,
                                            size: 84,
                                          ),
                                        )
                                      : ArtThumb(uri: item.artUri, size: 420),
                                ),
                              ),
                            ),
                            const SizedBox(height: 24),

                            // Judul, artis & tombol tambah ke playlist (GlassBox)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 21,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        item.artist ?? '',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                GestureDetector(
                                  onTap: currentSong == null
                                      ? null
                                      : () => pickPlaylist(
                                            context,
                                            (p) => state.addSong(p, currentSong),
                                          ),
                                  child: const GlassBox(
                                    radius: 16,
                                    padding: EdgeInsets.all(10),
                                    child: Icon(
                                      Icons.add_rounded,
                                      color: Colors.white,
                                      size: 24,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),

                            // Panel Seekbar & Tombol Kontrol dalam GlassBox
                            StreamBuilder<PlaybackState>(
                              stream: h.playbackState,
                              builder: (context, psSnap) {
                                final ps = psSnap.data;
                                final playing = ps?.playing ?? false;
                                final isShuffle = ps?.shuffleMode ==
                                    AudioServiceShuffleMode.all;
                                final isAutoNext = h.autoNext;

                                return StreamBuilder<Duration>(
                                  stream: AudioService.position,
                                  builder: (context, posSnap) {
                                    final pos = posSnap.data ?? Duration.zero;
                                    final total = item.duration ?? Duration.zero;
                                    final maxMs = total.inMilliseconds > 0
                                        ? total.inMilliseconds.toDouble()
                                        : 1.0;
                                    final currentMs = (_dragMs ??
                                            pos.inMilliseconds.toDouble())
                                        .clamp(0.0, maxMs);

                                    return GlassBox(
                                      radius: 22,
                                      padding: const EdgeInsets.fromLTRB(
                                          14, 12, 14, 14),
                                      child: Column(
                                        children: [
                                          SliderTheme(
                                            data: SliderThemeData(
                                              trackHeight: 3.4,
                                              thumbShape:
                                                  const RoundSliderThumbShape(
                                                enabledThumbRadius: 5.5,
                                              ),
                                              overlayShape:
                                                  const RoundSliderOverlayShape(
                                                overlayRadius: 12,
                                              ),
                                              activeTrackColor: Colors.white,
                                              inactiveTrackColor: Colors.white
                                                  .withValues(alpha: 0.24),
                                              thumbColor: Colors.white,
                                            ),
                                            child: Slider(
                                              min: 0.0,
                                              max: maxMs,
                                              value: currentMs,
                                              onChanged:
                                                  total.inMilliseconds <= 0
                                                      ? null
                                                      : (v) => setState(
                                                          () => _dragMs = v),
                                              onChangeEnd:
                                                  total.inMilliseconds <= 0
                                                      ? null
                                                      : (v) {
                                                          setState(() =>
                                                              _dragMs = null);
                                                          h.seek(
                                                            Duration(
                                                              milliseconds:
                                                                  v.round(),
                                                            ),
                                                          );
                                                        },
                                            ),
                                          ),
                                          Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                            ),
                                            child: Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment
                                                      .spaceBetween,
                                              children: [
                                                Text(
                                                  _fmt(
                                                    Duration(
                                                      milliseconds:
                                                          currentMs.round(),
                                                    ),
                                                  ),
                                                  style: const TextStyle(
                                                    color: Colors.white70,
                                                    fontSize: 11.5,
                                                  ),
                                                ),
                                                Text(
                                                  _fmt(total),
                                                  style: const TextStyle(
                                                    color: Colors.white70,
                                                    fontSize: 11.5,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(height: 10),
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              GestureDetector(
                                                onTap: () =>
                                                    h.customAction('shuffle'),
                                                child: GlassBox(
                                                  radius: 14,
                                                  padding:
                                                      const EdgeInsets.all(10),
                                                  child: Icon(
                                                    Icons.shuffle_rounded,
                                                    color: isShuffle
                                                        ? const Color(
                                                            0xFF1DB954)
                                                        : Colors.white70,
                                                    size: 22,
                                                  ),
                                                ),
                                              ),
                                              GestureDetector(
                                                onTap: () =>
                                                    h.skipToPrevious(),
                                                child: const GlassBox(
                                                  radius: 16,
                                                  padding: EdgeInsets.all(10),
                                                  child: Icon(
                                                    Icons.skip_previous_rounded,
                                                    color: Colors.white,
                                                    size: 30,
                                                  ),
                                                ),
                                              ),
                                              GestureDetector(
                                                onTap: () => playing
                                                    ? h.pause()
                                                    : h.play(),
                                                child: Container(
                                                  width: 62,
                                                  height: 62,
                                                  decoration:
                                                      const BoxDecoration(
                                                    color: Colors.white,
                                                    shape: BoxShape.circle,
                                                  ),
                                                  child: Icon(
                                                    playing
                                                        ? Icons.pause_rounded
                                                        : Icons
                                                            .play_arrow_rounded,
                                                    color: Colors.black,
                                                    size: 34,
                                                  ),
                                                ),
                                              ),
                                              GestureDetector(
                                                onTap: () => h.skipToNext(),
                                                child: const GlassBox(
                                                  radius: 16,
                                                  padding: EdgeInsets.all(10),
                                                  child: Icon(
                                                    Icons.skip_next_rounded,
                                                    color: Colors.white,
                                                    size: 30,
                                                  ),
                                                ),
                                              ),
                                              GestureDetector(
                                                onTap: () => h
                                                    .customAction('auto_next'),
                                                child: GlassBox(
                                                  radius: 14,
                                                  padding:
                                                      const EdgeInsets.all(10),
                                                  child: Icon(
                                                    Icons.repeat_rounded,
                                                    color: isAutoNext
                                                        ? const Color(
                                                            0xFF1DB954)
                                                        : Colors.white70,
                                                    size: 22,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                );
                              },
                            ),
                            const SizedBox(height: 14),

                            // Baris tombol Lirik & Download (GlassBox)
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                GestureDetector(
                                  onTap: () {
                                    setState(() => _showLyrics = !_showLyrics);
                                  },
                                  child: GlassBox(
                                    radius: 14,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 14, vertical: 9),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.lyrics_outlined,
                                          color: _showLyrics
                                              ? const Color(0xFF1DB954)
                                              : Colors.white70,
                                          size: 20,
                                        ),
                                        const SizedBox(width: 6),
                                        const Text(
                                          'Lirik',
                                          style: TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w600),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                if (currentSong != null)
                                  GestureDetector(
                                    onTap: () => pickPlaylist(
                                      context,
                                      (p) =>
                                          state.downloadInto(p, currentSong),
                                    ),
                                    child: const GlassBox(
                                      radius: 14,
                                      padding: EdgeInsets.symmetric(
                                          horizontal: 14, vertical: 9),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.download_for_offline_outlined,
                                            color: Colors.white70,
                                            size: 20,
                                          ),
                                          SizedBox(width: 6),
                                          Text(
                                            'Download',
                                            style: TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w600),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                              ],
                            ),

                            // Kartu Synced Lyrics dibungkus GlassBox
                            if (_showLyrics) ...[
                              const SizedBox(height: 12),
                              _buildLyricsCard(state, h, item),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildLyricsCard(
    AppState state,
    AudioHandler h,
    MediaItem item,
  ) {
    return GlassBox(
      radius: 22,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'Lirik',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () =>
                    state.fetchSyncedLyrics(item.title, item.artist ?? ''),
                child: const GlassBox(
                  radius: 10,
                  padding: EdgeInsets.all(6),
                  child: Icon(
                    Icons.refresh_rounded,
                    color: Colors.white70,
                    size: 18,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (state.isLoadingLyrics)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 28),
              child: Center(
                child: CircularProgressIndicator(color: Colors.white),
              ),
            )
          else if (state.syncedLyrics.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Text(
                  state.lyricErrorMessage ?? 'Lirik synced tidak tersedia.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, fontSize: 14),
                ),
              ),
            )
          else
            StreamBuilder<Duration>(
              stream: AudioService.position,
              builder: (context, posSnap) {
                final pos = posSnap.data ?? Duration.zero;
                final activeIdx =
                    _findActiveLyricIndex(state.syncedLyrics, pos);

                return ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: state.syncedLyrics.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, i) {
                    final line = state.syncedLyrics[i];
                    final isActive = i == activeIdx;
                    final isPassed = i < activeIdx;

                    return GestureDetector(
                      onTap: () => h.seek(line.time),
                      child: AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 220),
                        style: TextStyle(
                          color: isActive
                              ? Colors.white
                              : (isPassed
                                  ? Colors.white.withValues(alpha: 0.45)
                                  : Colors.white.withValues(alpha: 0.62)),
                          fontSize: isActive ? 20 : 16.5,
                          fontWeight:
                              isActive ? FontWeight.bold : FontWeight.w600,
                          height: 1.35,
                        ),
                        child: Text(line.text),
                      ),
                    );
                  },
                );
              },
            ),
        ],
      ),
    );
  }
}
