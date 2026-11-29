import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/playlist.dart';
import '../state/app_state.dart';
import 'dynamic_island_page.dart';
import 'glass.dart';

class LibraryTab extends StatefulWidget {
  const LibraryTab({super.key});

  @override
  State<LibraryTab> createState() => _LibraryTabState();
}

class _LibraryTabState extends State<LibraryTab> {
  bool _fabOpen = false;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (_fabOpen) ...[
            GestureDetector(
              onTap: () {
                setState(() => _fabOpen = false);
                _importSpotifyDialog(context);
              },
              child: const GlassBox(
                radius: 16,
                padding: EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.download_rounded,
                        color: Color(0xFF1DB954), size: 22),
                    SizedBox(width: 8),
                    Text(
                      'Import Playlist Spotify',
                      style:
                          TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () {
                setState(() => _fabOpen = false);
                _createDialog(context);
              },
              child: const GlassBox(
                radius: 16,
                padding: EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.add_rounded, color: Colors.white, size: 22),
                    SizedBox(width: 8),
                    Text(
                      'Buat Playlist Baru',
                      style:
                          TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          GestureDetector(
            onTap: () => setState(() => _fabOpen = !_fabOpen),
            child: GlassBox(
              radius: 18,
              padding: const EdgeInsets.all(15),
              child: AnimatedRotation(
                turns: _fabOpen ? 0.5 : 0.0,
                duration: const Duration(milliseconds: 220),
                child: const Icon(
                  Icons.keyboard_arrow_up_rounded,
                  color: Colors.white,
                  size: 28,
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 120),
          children: [
            const Text('Playlist Kamu',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            if (s.importingPlaylist) ...[
              GlassBox(
                radius: 16,
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Color(0xFF1DB954),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        s.importStatus,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            for (final p in s.playlists)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: GestureDetector(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => PlaylistPage(playlistId: p.id)),
                  ),
                  child: GlassBox(
                    radius: 20,
                    padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
                    child: Row(
                      children: [
                        const GlassBox(
                          radius: 14,
                          padding: EdgeInsets.all(10),
                          child: Icon(Icons.queue_music_rounded, size: 28),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(p.name,
                                  style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.bold)),
                              const SizedBox(height: 2),
                              Text(
                                '${p.songs.length} lagu • '
                                '${p.songs.where((x) => x.isDownloaded).length} offline',
                                style: const TextStyle(
                                    color: Colors.white70, fontSize: 12.5),
                              ),
                            ],
                          ),
                        ),
                        PopupMenuButton<String>(
                          icon: const Icon(Icons.more_vert_rounded,
                              color: Colors.white70),
                          color: const Color(0xFF12152B),
                          onSelected: (val) {
                            if (val == 'rename') {
                              showRenamePlaylistDialog(context, p);
                            } else if (val == 'delete') {
                              showDeletePlaylistDialog(context, p);
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                              value: 'rename',
                              child: Row(
                                children: [
                                  Icon(Icons.edit_rounded, size: 18),
                                  SizedBox(width: 10),
                                  Text('Ganti nama'),
                                ],
                              ),
                            ),
                            PopupMenuItem(
                              value: 'delete',
                              child: Row(
                                children: [
                                  Icon(Icons.delete_outline_rounded,
                                      size: 18, color: Color(0xFFFB7185)),
                                  SizedBox(width: 10),
                                  Text('Hapus playlist',
                                      style:
                                          TextStyle(color: Color(0xFFFB7185))),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _createDialog(BuildContext context) async {
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF12152B),
        title: const Text('Playlist baru'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Nama playlist...'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Buat'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (name != null && name.isNotEmpty && context.mounted) {
      await context.read<AppState>().createPlaylist(name);
    }
  }

  Future<void> _importSpotifyDialog(BuildContext context) async {
    final ctrl = TextEditingController();
    final url = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF12152B),
        title: const Row(
          children: [
            Icon(Icons.download_rounded, color: Color(0xFF1DB954)),
            SizedBox(width: 8),
            Text('Import Playlist Spotify'),
          ],
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Tempel link open.spotify.com/playlist/...',
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF1DB954),
              foregroundColor: Colors.black,
            ),
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Import',
                style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
    ctrl.dispose();

    if (url != null && url.isNotEmpty && context.mounted) {
      final err =
          await context.read<AppState>().importSpotifyPlaylist(url);
      if (err != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err)),
        );
      }
    }
  }
}

Future<void> showRenamePlaylistDialog(BuildContext context, Playlist p) async {
  final ctrl = TextEditingController(text: p.name);
  final newName = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: const Color(0xFF12152B),
      title: const Text('Ganti nama playlist'),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        decoration: const InputDecoration(hintText: 'Nama baru...'),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
          child: const Text('Simpan'),
        ),
      ],
    ),
  );
  ctrl.dispose();
  if (newName != null && newName.isNotEmpty && context.mounted) {
    await context.read<AppState>().renamePlaylist(p, newName);
  }
}

Future<bool> showDeletePlaylistDialog(BuildContext context, Playlist p) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: const Color(0xFF12152B),
      title: const Text('Hapus playlist?'),
      content: Text('Playlist "${p.name}" akan dihapus permanen.'),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal')),
        FilledButton(
          style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFE11D48)),
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Hapus'),
        ),
      ],
    ),
  );
  if (confirmed == true && context.mounted) {
    await context.read<AppState>().deletePlaylist(p);
    return true;
  }
  return false;
}

class PlaylistPage extends StatelessWidget {
  const PlaylistPage({super.key, required this.playlistId});

  final String playlistId;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final idx = s.playlists.indexWhere((x) => x.id == playlistId);
    if (idx == -1) {
      return const Scaffold(backgroundColor: Color(0xFF04060E));
    }
    final p = s.playlists[idx];

    return Scaffold(
      backgroundColor: const Color(0xFF04060E),
      body: Stack(
        children: [
          const Positioned.fill(child: AlbumBackdrop()),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: const GlassBox(
                          radius: 14,
                          padding: EdgeInsets.all(9),
                          child: Icon(Icons.arrow_back_ios_new_rounded,
                              size: 18, color: Colors.white),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 20, fontWeight: FontWeight.bold),
                            ),
                            Text(
                              '${p.songs.length} lagu',
                              style: const TextStyle(
                                  color: Colors.white60, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      GestureDetector(
                        onTap: () => showRenamePlaylistDialog(context, p),
                        child: const GlassBox(
                          radius: 14,
                          padding: EdgeInsets.all(9),
                          child: Icon(Icons.edit_rounded,
                              size: 19, color: Colors.white),
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () async {
                          final deleted =
                              await showDeletePlaylistDialog(context, p);
                          if (deleted && context.mounted) {
                            Navigator.pop(context);
                          }
                        },
                        child: const GlassBox(
                          radius: 14,
                          padding: EdgeInsets.all(9),
                          child: Icon(Icons.delete_outline_rounded,
                              size: 19, color: Color(0xFFFB7185)),
                        ),
                      ),
                    ],
                  ),
                ),
                if (p.songs.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    child: GestureDetector(
                      onTap: () => s.play(p.songs.first, queue: p.songs),
                      child: const GlassBox(
                        radius: 16,
                        padding:
                            EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.play_arrow_rounded,
                                color: Colors.white, size: 24),
                            SizedBox(width: 6),
                            Text(
                              'Putar Semua',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 14.5),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                Expanded(
                  child: p.songs.isEmpty
                      ? const Center(
                          child: Text(
                            'Playlist masih kosong',
                            style: TextStyle(color: Colors.white60),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 110),
                          itemCount: p.songs.length,
                          itemBuilder: (_, i) {
                            final song = p.songs[i];
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: GestureDetector(
                                onTap: () => s.play(song, queue: p.songs),
                                child: GlassBox(
                                  radius: 16,
                                  padding:
                                      const EdgeInsets.fromLTRB(10, 8, 4, 8),
                                  child: Row(
                                    children: [
                                      ArtThumb(uri: song.artUri, size: 48),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              song.title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 14.5),
                                            ),
                                            const SizedBox(height: 2),
                                            Row(
                                              children: [
                                                if (song.isDownloaded)
                                                  const Padding(
                                                    padding: EdgeInsets.only(
                                                        right: 5),
                                                    child: Icon(
                                                        Icons.download_done,
                                                        size: 14,
                                                        color:
                                                            Color(0xFF4ADE80)),
                                                  ),
                                                Expanded(
                                                  child: Text(
                                                    song.artist,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                        color: Colors.white70,
                                                        fontSize: 12.5),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      IconButton(
                                        icon: const Icon(
                                            Icons.delete_outline_rounded,
                                            color: Colors.white70),
                                        onPressed: () =>
                                            s.removeSong(p, song),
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
            ),
          ),
          Positioned(
            top: MediaQuery.of(context).padding.top + 6,
            left: 16,
            right: 16,
            child: const InAppDynamicIslandOverlay(),
          ),
        ],
      ),
    );
  }
}
