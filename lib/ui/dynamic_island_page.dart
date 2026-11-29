import 'dart:ui';
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/island_bridge.dart';
import '../state/app_state.dart';
import 'glass.dart';

BoxDecoration islandPresetDecoration(String preset, {bool expanded = false}) {
  final radius = BorderRadius.circular(expanded ? 28 : 24);
  switch (preset) {
    case 'iPhone':
      return BoxDecoration(
        color: Colors.black,
        borderRadius: radius,
        border: Border.all(color: Colors.white12),
        boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 16)],
      );
    case 'Kaca':
      return BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: 0.24),
            Colors.white.withValues(alpha: 0.06),
          ],
        ),
        borderRadius: radius,
        border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
        boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 16)],
      );
    case 'Minimalis':
      return BoxDecoration(
        color: const Color(0xFF0D1024),
        borderRadius: radius,
        border: Border.all(color: Colors.white10),
      );
    case 'Cair':
      return BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF312E81), Color(0xFF1E1B4B), Color(0xFF0F172A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: radius,
        border: Border.all(
            color: const Color(0xFF818CF8).withValues(alpha: 0.45)),
        boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 18)],
      );
    case 'Berwarna':
    default:
      return BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF4F46E5), Color(0xFF7C3AED), Color(0xFF1E1B4B)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: radius,
        border: Border.all(color: Colors.white24),
        boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 18)],
      );
  }
}

Widget _wrapGlassBlur({
  required String preset,
  required bool expanded,
  required Widget child,
}) {
  final r = BorderRadius.circular(expanded ? 28 : 24);
  if (preset != 'Kaca') return ClipRRect(borderRadius: r, child: child);
  return ClipRRect(
    borderRadius: r,
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
      child: child,
    ),
  );
}

class InAppDynamicIslandOverlay extends StatefulWidget {
  const InAppDynamicIslandOverlay({super.key});

  @override
  State<InAppDynamicIslandOverlay> createState() =>
      _InAppDynamicIslandOverlayState();
}

class _InAppDynamicIslandOverlayState extends State<InAppDynamicIslandOverlay> {
  bool _expanded = false;

  String _fmt(Duration d) {
    final m = d.inMinutes;
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    if (!state.islandAlwaysOn) return const SizedBox.shrink();

    final h = state.handler;
    return StreamBuilder<MediaItem?>(
      stream: h.mediaItem,
      builder: (context, snap) {
        final item = snap.data;
        if (item == null) return const SizedBox.shrink();

        return Positioned(
          top: MediaQuery.of(context).padding.top + 6,
          left: 16,
          right: 16,
          child: Center(
            child: GestureDetector(
              onTap: () => setState(() => _expanded = !_expanded),
              child: _wrapGlassBlur(
                preset: state.islandPreset,
                expanded: _expanded,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeOutCubic,
                  width:
                      _expanded ? MediaQuery.of(context).size.width - 32 : 210,
                  padding: EdgeInsets.symmetric(
                    horizontal: _expanded ? 16 : 12,
                    vertical: _expanded ? 14 : 7,
                  ),
                  decoration: islandPresetDecoration(
                    state.islandPreset,
                    expanded: _expanded,
                  ),
                  child: _expanded
                      ? _buildExpanded(context, state, item)
                      : _buildCompact(item),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildCompact(MediaItem item) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: ArtThumb(uri: item.artUri, size: 22),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            item.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 6),
        const Icon(Icons.graphic_eq_rounded, color: Colors.white70, size: 16),
      ],
    );
  }

  Widget _buildExpanded(BuildContext context, AppState state, MediaItem item) {
    final h = state.handler;
    final lyricLine = state.syncedLyrics.isNotEmpty
        ? state.syncedLyrics.first.text
        : 'Ketuk untuk perkecil Dynamic Island';

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: ArtThumb(uri: item.artUri, size: 48),
            ),
            const SizedBox(width: 12),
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
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    item.artist ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                  Text(
                    lyricLine,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white54, fontSize: 11),
                  ),
                ],
              ),
            ),
            const Icon(Icons.graphic_eq_rounded, color: Colors.white, size: 22),
          ],
        ),
        const SizedBox(height: 10),
        StreamBuilder<Duration>(
          stream: AudioService.position,
          builder: (_, posSnap) {
            final pos = posSnap.data ?? Duration.zero;
            final dur = item.duration ?? const Duration(minutes: 3);
            final ratio = dur.inMilliseconds == 0
                ? 0.0
                : (pos.inMilliseconds / dur.inMilliseconds).clamp(0.0, 1.0);
            final rem = dur - pos;
            return Row(
              children: [
                Text(_fmt(pos),
                    style:
                        const TextStyle(color: Colors.white70, fontSize: 10.5)),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: ratio,
                        minHeight: 4,
                        backgroundColor: Colors.white24,
                        valueColor: const AlwaysStoppedAnimation(Colors.white),
                      ),
                    ),
                  ),
                ),
                Text('-${_fmt(rem.isNegative ? Duration.zero : rem)}',
                    style:
                        const TextStyle(color: Colors.white70, fontSize: 10.5)),
              ],
            );
          },
        ),
        const SizedBox(height: 6),
        StreamBuilder<PlaybackState>(
          stream: h.playbackState,
          builder: (_, ps) {
            final playing = ps.data?.playing ?? false;
            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                IconButton(
                  icon: const Icon(Icons.skip_previous_rounded,
                      color: Colors.white, size: 28),
                  onPressed: h.skipToPrevious,
                ),
                IconButton(
                  icon: Icon(
                    playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: 32,
                  ),
                  onPressed: () => playing ? h.pause() : h.play(),
                ),
                IconButton(
                  icon: const Icon(Icons.skip_next_rounded,
                      color: Colors.white, size: 28),
                  onPressed: h.skipToNext,
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class DynamicIslandSettingsPage extends StatelessWidget {
  const DynamicIslandSettingsPage({super.key});

  static const _presets = ['iPhone', 'Kaca', 'Berwarna', 'Minimalis', 'Cair'];

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: AlbumBackdrop()),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                Row(
                  children: [
                    IconButton(
                      icon:
                          const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
                      onPressed: () => Navigator.pop(context),
                    ),
                    const Text(
                      'Dynamic Island',
                      style:
                          TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Text('Dynamic Island',
                    style: TextStyle(color: Colors.white70, fontSize: 13)),
                const SizedBox(height: 8),
                GlassBox(
                  radius: 18,
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        secondary: const Icon(Icons.phone_android_rounded),
                        title: const Text(
                          'Tampilkan di semua layar',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: const Text(
                          'Muncul di atas layar dalam aplikasi maupun saat aplikasi ditinggalkan',
                          style: TextStyle(fontSize: 12, color: Colors.white60),
                        ),
                        value: s.islandAlwaysOn,
                        onChanged: (v) async {
                          await s.setIslandAlwaysOn(v);
                          if (v != IslandBridge.enabledNotifier.value) {
                            await IslandBridge.toggleFromUi();
                          }
                        },
                      ),
                      const Divider(color: Colors.white12),
                      ValueListenableBuilder<bool>(
                        valueListenable: IslandBridge.enabledNotifier,
                        builder: (_, active, __) => ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            active
                                ? Icons.check_circle_rounded
                                : Icons.layers_outlined,
                            color: active
                                ? const Color(0xFF4ADE80)
                                : Colors.white70,
                          ),
                          title: const Text('Overlay di luar aplikasi',
                              style: TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text(
                            active
                                ? 'Aktif — tampil di layar utama & aplikasi lain'
                                : 'Ketuk untuk mengaktifkan izin jendela mengambang',
                            style: const TextStyle(
                                fontSize: 12, color: Colors.white60),
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => IslandBridge.toggleFromUi(),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                const Text('Preset',
                    style: TextStyle(color: Colors.white70, fontSize: 13)),
                const SizedBox(height: 8),
                GlassBox(
                  radius: 18,
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Tampilan kustom',
                          style: TextStyle(
                              fontSize: 15, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 2),
                      const Text(
                        'Tampilan siap pakai diterapkan dengan sekali ketuk',
                        style: TextStyle(fontSize: 12, color: Colors.white60),
                      ),
                      const SizedBox(height: 12),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: _presets.map((p) {
                            final selected = s.islandPreset == p;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: GestureDetector(
                                onTap: () => s.setIslandPreset(p),
                                child: selected
                                    ? Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 16, vertical: 8),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF8B5CF6),
                                          borderRadius:
                                              BorderRadius.circular(20),
                                        ),
                                        child: Text(
                                          p,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      )
                                    : GlassBox(
                                        radius: 20,
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 16, vertical: 8),
                                        child: Text(
                                          p,
                                          style: const TextStyle(
                                            color: Colors.white70,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                const Text('Pratinjau — Di layar',
                    style: TextStyle(color: Colors.white70, fontSize: 13)),
                const SizedBox(height: 8),
                GlassBox(
                  radius: 20,
                  child: SizedBox(
                    height: 110,
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 14),
                        child: _wrapGlassBlur(
                          preset: s.islandPreset,
                          expanded: false,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 7),
                            decoration: islandPresetDecoration(s.islandPreset),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.album_rounded,
                                    color: Colors.white, size: 18),
                                SizedBox(width: 8),
                                Text('Judul lagu',
                                    style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600)),
                                SizedBox(width: 10),
                                Icon(Icons.graphic_eq_rounded,
                                    color: Colors.white70, size: 16),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                const Text('Pratinjau — Kartu diperluas',
                    style: TextStyle(color: Colors.white70, fontSize: 13)),
                const SizedBox(height: 8),
                _wrapGlassBlur(
                  preset: s.islandPreset,
                  expanded: true,
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration:
                        islandPresetDecoration(s.islandPreset, expanded: true),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: Colors.white24,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(Icons.music_note_rounded,
                                  color: Colors.white),
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Judul lagu',
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15)),
                                  Text('Artis',
                                      style: TextStyle(
                                          color: Colors.white70, fontSize: 12)),
                                  Text('baris lirik berjalan di sini...',
                                      style: TextStyle(
                                          color: Colors.white54, fontSize: 11)),
                                ],
                              ),
                            ),
                            const Icon(Icons.graphic_eq_rounded,
                                color: Colors.white),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            const Text('0:42',
                                style: TextStyle(
                                    fontSize: 11, color: Colors.white70)),
                            Expanded(
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 8),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: const LinearProgressIndicator(
                                    value: 0.35,
                                    minHeight: 4,
                                    backgroundColor: Colors.white24,
                                    valueColor:
                                        AlwaysStoppedAnimation(Colors.white),
                                  ),
                                ),
                              ),
                            ),
                            const Text('-2:38',
                                style: TextStyle(
                                    fontSize: 11, color: Colors.white70)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        const Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            Icon(Icons.skip_previous_rounded, size: 28),
                            Icon(Icons.pause_rounded, size: 32),
                            Icon(Icons.skip_next_rounded, size: 28),
                            Icon(Icons.chat_bubble_outline_rounded, size: 20),
                          ],
                        ),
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
  }
}
