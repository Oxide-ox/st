import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/playlist.dart';
import '../models/song.dart';
import '../services/download_service.dart';
import '../services/island_bridge.dart';
import '../services/library_store.dart';
import '../services/music_api.dart';
import '../services/music_handler.dart';

class LyricLine {
  const LyricLine({required this.time, required this.text});

  final Duration time;
  final String text;
}

class SpotifyShelf {
  const SpotifyShelf({
    required this.title,
    this.subtitle,
    required this.songs,
  });

  final String title;
  final String? subtitle;
  final List<Song> songs;
}

class AppState extends ChangeNotifier {
  AppState({required this.api, required this.handler});

  final MusicApi api;
  final MusicHandler handler;
  final _store = LibraryStore();
  final _dl = DownloadService();
  late SharedPreferences _prefs;

  bool liquidGlass = true;
  String? userEmail;
  List<Playlist> playlists = [];
  List<Song> results = [];
  bool searching = false;
  String? downloadingId;
  double downloadProgress = 0;

  bool importingPlaylist = false;
  String importStatus = '';

  bool isLoadingLyrics = false;
  List<LyricLine> syncedLyrics = [];
  String? lyricErrorMessage;
  String? _lastLyricKey;

  Map<String, int> _artistScores = {};
  List<String> _searchHistory = [];
  List<Song> recentSongs = [];
  List<SpotifyShelf> spotifyShelves = [];
  String dashboardFilter = 'Semua';
  bool loadingRecommendations = false;

  String islandPreset = 'Berwarna';
  bool islandAlwaysOn = true;
  Map<String, int> _songPlayCounts = {};
  Map<String, Song> _songCatalog = {};

  User? get _supabaseUser {
    try {
      return Supabase.instance.client.auth.currentUser;
    } catch (_) {
      return null;
    }
  }

  bool get loggedIn => _supabaseUser != null || userEmail != null;

  List<Song> get quickGridSongs {
    final map = <String, Song>{};
    for (final s in recentSongs) {
      map[s.id] = s;
    }
    for (final shelf in spotifyShelves) {
      for (final s in shelf.songs) {
        map.putIfAbsent(s.id, () => s);
      }
    }
    return map.values.take(6).toList();
  }

  List<MapEntry<Song, int>> get topRecapSongs {
    final entries = <MapEntry<Song, int>>[];
    _songPlayCounts.forEach((id, count) {
      final song = _songCatalog[id];
      if (song != null) entries.add(MapEntry(song, count));
    });
    entries.sort((a, b) => b.value.compareTo(a.value));
    return entries.take(5).toList();
  }

  int get totalPlays =>
      _songPlayCounts.values.fold(0, (sum, count) => sum + count);

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    liquidGlass = _prefs.getBool('liquidGlass') ?? true;
    userEmail = _supabaseUser?.email ?? _prefs.getString('userEmail');
    playlists = await _store.load();
    await _syncPlaylistsFromCloud();
    if (playlists.isEmpty) {
      playlists = [Playlist(id: _newId(), name: 'Favorit')];
      await _persist();
    }
    await _loadTasteProfile();
    await _loadStatsAndIsland();
    _listenTrackForLyrics();
    notifyListeners();
    loadRecommendations();
  }

  void _listenTrackForLyrics() {
    handler.mediaItem.listen((item) {
      if (item == null) return;
      final key = '${item.title}|${item.artist ?? ''}';
      if (_lastLyricKey == key) return;
      _lastLyricKey = key;
      fetchSyncedLyrics(item.title, item.artist ?? '');
    });
  }

  void refreshAuth() {
    final email = _supabaseUser?.email;
    if (email != null) {
      userEmail = email;
      _prefs.setString('userEmail', email);
    }
    _syncPlaylistsFromCloud().then((_) => notifyListeners());
    _loadTasteProfile().then((_) => loadRecommendations(forceRefresh: true));
    notifyListeners();
  }

  Future<void> signOut() async {
    try {
      await Supabase.instance.client.auth.signOut();
    } catch (_) {}
    userEmail = null;
    await _prefs.remove('userEmail');
    notifyListeners();
  }

  void setLiquidGlass(bool value) {
    liquidGlass = value;
    _prefs.setBool('liquidGlass', value);
    notifyListeners();
  }

  void setDashboardFilter(String filter) {
    dashboardFilter = filter;
    notifyListeners();
  }

  Future<void> setIslandPreset(String preset) async {
    islandPreset = preset;
    await _prefs.setString('island_preset', preset);
    await IslandBridge.updatePreset(preset);
    notifyListeners();
  }

  Future<void> setIslandAlwaysOn(bool value) async {
    islandAlwaysOn = value;
    await _prefs.setBool('island_always_on', value);
    notifyListeners();
  }

  Future<void> _loadStatsAndIsland() async {
    islandPreset = _prefs.getString('island_preset') ?? 'Berwarna';
    islandAlwaysOn = _prefs.getBool('island_always_on') ?? true;

    try {
      final rawCounts = _prefs.getString('recap_counts');
      if (rawCounts != null) {
        final decoded = json.decode(rawCounts) as Map<String, dynamic>;
        _songPlayCounts = decoded.map((k, v) => MapEntry(k, (v as num).toInt()));
      }
      final rawCatalog = _prefs.getString('recap_catalog');
      if (rawCatalog != null) {
        final decoded = json.decode(rawCatalog) as Map<String, dynamic>;
        _songCatalog = decoded.map(
          (k, v) => MapEntry(k, Song.fromJson(v as Map<String, dynamic>)),
        );
      }
    } catch (_) {}
  }

  Future<void> _recordPlayCount(Song song) async {
    _songPlayCounts[song.id] = (_songPlayCounts[song.id] ?? 0) + 1;
    _songCatalog[song.id] = song;
    await _prefs.setString('recap_counts', json.encode(_songPlayCounts));
    await _prefs.setString(
      'recap_catalog',
      json.encode(_songCatalog.map((k, v) => MapEntry(k, v.toJson()))),
    );
  }

  Future<void> _loadTasteProfile() async {
    try {
      final rawScores = _prefs.getString('taste_scores');
      if (rawScores != null) {
        final decoded = json.decode(rawScores) as Map<String, dynamic>;
        _artistScores = decoded.map((k, v) => MapEntry(k, (v as num).toInt()));
      }
    } catch (_) {}

    _searchHistory = _prefs.getStringList('taste_searches') ?? [];

    try {
      final rawRecent = _prefs.getString('taste_recent');
      if (rawRecent != null) {
        final list = json.decode(rawRecent) as List;
        recentSongs = list
            .map((e) => Song.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (_) {}

    final uid = _supabaseUser?.id;
    if (uid != null) {
      try {
        final row = await Supabase.instance.client
            .from('users')
            .select('taste_profile')
            .eq('id', uid)
            .maybeSingle();
        final remote = row?['taste_profile'];
        if (remote is Map && remote['scores'] is Map) {
          final scores = remote['scores'] as Map<String, dynamic>;
          scores.forEach((k, v) {
            final localVal = _artistScores[k] ?? 0;
            final remoteVal = (v as num).toInt();
            if (remoteVal > localVal) _artistScores[k] = remoteVal;
          });
        }
      } catch (_) {}
    }
  }

  Future<void> _recordInteraction({
    String? artist,
    String? query,
    Song? playedSong,
    int weight = 1,
  }) async {
    if (artist != null && artist.trim().isNotEmpty) {
      final mainArtist = artist.split(',').first.trim();
      _artistScores[mainArtist] = (_artistScores[mainArtist] ?? 0) + weight;
    }

    if (query != null && query.trim().length >= 3) {
      final q = query.trim();
      _searchHistory.removeWhere((e) => e.toLowerCase() == q.toLowerCase());
      _searchHistory.insert(0, q);
      if (_searchHistory.length > 10) {
        _searchHistory = _searchHistory.sublist(0, 10);
      }
    }

    if (playedSong != null) {
      recentSongs.removeWhere((s) => s.id == playedSong.id);
      recentSongs.insert(0, playedSong);
      if (recentSongs.length > 15) {
        recentSongs = recentSongs.sublist(0, 15);
      }
    }

    await _prefs.setString('taste_scores', json.encode(_artistScores));
    await _prefs.setStringList('taste_searches', _searchHistory);
    await _prefs.setString(
      'taste_recent',
      json.encode(recentSongs.map((s) => s.toJson()).toList()),
    );

    final uid = _supabaseUser?.id;
    if (uid != null) {
      Supabase.instance.client.from('users').update({
        'taste_profile': {
          'scores': _artistScores,
          'searches': _searchHistory,
        },
      }).eq('id', uid).catchError((_) {});
    }
  }

  Future<void> loadRecommendations({bool forceRefresh = false}) async {
    if (loadingRecommendations) return;
    if (spotifyShelves.isNotEmpty && !forceRefresh) return;

    loadingRecommendations = true;
    notifyListeners();

    try {
      final sortedArtists = _artistScores.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));

      final shelves = <SpotifyShelf>[];
      final mixPool = <Song>[];

      if (sortedArtists.isNotEmpty) {
        for (final entry in sortedArtists.take(3)) {
          final artistName = entry.key;
          final tracks = await api.search(artistName);
          if (tracks.isEmpty) continue;

          mixPool.addAll(tracks.take(6));
          shelves.add(
            SpotifyShelf(
              title: shelves.isEmpty
                  ? 'Lebih banyak dari $artistName'
                  : 'Karena kamu mendengarkan $artistName',
              subtitle: 'Artis favoritmu',
              songs: tracks.take(12).toList(),
            ),
          );
        }
      } else if (_searchHistory.isNotEmpty) {
        final q = _searchHistory.first;
        final tracks = await api.search(q);
        mixPool.addAll(tracks);
        if (tracks.isNotEmpty) {
          shelves.add(
            SpotifyShelf(
              title: 'Berdasarkan pencarian "$q"',
              songs: tracks.take(12).toList(),
            ),
          );
        }
      } else {
        final hits = await api.search('Top Hits Indonesia');
        final viral = await api.search('Lagu Viral TikTok Indonesia');
        mixPool.addAll(hits.take(8));
        if (hits.isNotEmpty) {
          shelves.add(
            SpotifyShelf(
                title: 'Terpopuler Hari Ini', songs: hits.take(12).toList()),
          );
        }
        if (viral.isNotEmpty) {
          shelves.add(
            SpotifyShelf(title: 'Sedang Viral', songs: viral.take(12).toList()),
          );
        }
      }

      if (mixPool.isNotEmpty) {
        final uniqueMix = <String, Song>{};
        for (final s in mixPool) {
          uniqueMix[s.id] = s;
        }
        final mixList = uniqueMix.values.toList()..shuffle();
        shelves.insert(
          0,
          SpotifyShelf(
            title: 'Daily Mix Untukmu',
            subtitle: sortedArtists.isNotEmpty
                ? sortedArtists.take(3).map((e) => e.key).join(', ')
                : 'Pilihan segar untukmu',
            songs: mixList.take(15).toList(),
          ),
        );
      }

      spotifyShelves = shelves;
      handler.warmUpSongs(quickGridSongs, limit: 6);
    } catch (e) {
      debugPrint('spotify shelves error: $e');
    }

    loadingRecommendations = false;
    notifyListeners();
  }

  Future<void> search(String query) async {
    if (query.trim().isEmpty) return;
    searching = true;
    notifyListeners();
    try {
      results = await api.search(query.trim());
      await _recordInteraction(query: query, weight: 2);
      handler.warmUpSongs(results, limit: 5);
    } catch (e) {
      debugPrint('search error: $e');
      results = [];
    }
    searching = false;
    notifyListeners();
  }

  void clearResults() {
    results = [];
    notifyListeners();
  }

  Future<void> play(Song song, {List<Song>? queue}) async {
    try {
      await handler.playSong(song, contextQueue: queue);
      await _recordInteraction(artist: song.artist, playedSong: song, weight: 3);
      await _recordPlayCount(song);
      notifyListeners();
    } catch (e) {
      debugPrint('play error: $e');
    }
  }

  Future<void> fetchSyncedLyrics(String title, String artist) async {
    isLoadingLyrics = true;
    lyricErrorMessage = null;
    syncedLyrics = [];
    notifyListeners();

    try {
      final queryTitle = Uri.encodeComponent(title);
      final queryArtist = Uri.encodeComponent(artist);

      final url = Uri.parse(
        "https://lrclib.net/api/get?track_name=$queryTitle&artist_name=$queryArtist",
      );
      final response = await http.get(url);

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final String? rawSyncedLyrics = data['syncedLyrics'];

        if (rawSyncedLyrics != null && rawSyncedLyrics.isNotEmpty) {
          syncedLyrics = _parseLrc(rawSyncedLyrics);
        } else {
          lyricErrorMessage = "Lirik synced tidak tersedia.";
        }
      } else {
        final searchUrl = Uri.parse(
          "https://lrclib.net/api/search?q=$queryTitle $queryArtist",
        );
        final searchRes = await http.get(searchUrl);
        if (searchRes.statusCode == 200) {
          final List searchData = json.decode(searchRes.body);
          if (searchData.isNotEmpty && searchData[0]['syncedLyrics'] != null) {
            syncedLyrics = _parseLrc(searchData[0]['syncedLyrics']);
          } else {
            lyricErrorMessage = "Lirik tidak ditemukan.";
          }
        } else {
          lyricErrorMessage = "Lirik tidak ditemukan.";
        }
      }
    } catch (e) {
      lyricErrorMessage = "Gagal memuat lirik.";
      debugPrint("Error fetching synced lyrics: $e");
    }

    isLoadingLyrics = false;
    notifyListeners();
  }

  List<LyricLine> _parseLrc(String lrcString) {
    final lines = lrcString.split('\n');
    final List<LyricLine> parsedList = [];
    final regExp = RegExp(r'\[(\d+):(\d+(?:\.\d+)?)\](.*)');

    for (var line in lines) {
      final match = regExp.firstMatch(line.trim());
      if (match != null) {
        final minutes = int.parse(match.group(1)!);
        final seconds = double.parse(match.group(2)!);
        final text = match.group(3)!.trim();

        if (text.isNotEmpty) {
          final duration = Duration(
            minutes: minutes,
            seconds: seconds.truncate(),
            milliseconds: ((seconds - seconds.truncate()) * 1000).round(),
          );
          parsedList.add(LyricLine(time: duration, text: text));
        }
      }
    }

    parsedList.sort((a, b) => a.time.compareTo(b.time));
    return parsedList;
  }

  Future<void> createPlaylist(String name) async {
    playlists.add(Playlist(id: _newId(), name: name));
    await _persist();
  }

  Future<void> renamePlaylist(Playlist p, String newName) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) return;
    final idx = playlists.indexWhere((x) => x.id == p.id);
    if (idx != -1) {
      final updated = Playlist(id: p.id, name: trimmed);
      updated.songs.addAll(p.songs);
      playlists[idx] = updated;
      await _persist();
    }
  }

  Future<void> deletePlaylist(Playlist p) async {
    playlists.removeWhere((x) => x.id == p.id);
    await _persist();
  }

  Future<void> addSong(Playlist p, Song song) async {
    if (p.songs.any((s) => s.id == song.id)) return;
    p.songs.add(song);
    await _recordInteraction(artist: song.artist, weight: 5);
    await _persist();
  }

  Future<void> removeSong(Playlist p, Song song) async {
    p.songs.removeWhere((s) => s.id == song.id);
    await _persist();
  }

  /// Import playlist dari link Spotify via spotifydown.net API
  Future<String?> importSpotifyPlaylist(String spotifyUrl) async {
    final cleanUrl = spotifyUrl.trim();
    if (cleanUrl.isEmpty || importingPlaylist) return null;

    importingPlaylist = true;
    importStatus = 'Mengambil data playlist Spotify...';
    notifyListeners();

    try {
      final endpoint = Uri.parse(
        'https://spotifydown.net/api/spotify/?url=${Uri.encodeComponent(cleanUrl)}',
      );
      final res = await http.get(endpoint);
      if (res.statusCode != 200) {
        return 'Gagal terhubung ke server Spotify (${res.statusCode})';
      }

      final data = json.decode(res.body) as Map<String, dynamic>;
      final playlistTitle =
          (data['title'] ?? 'Playlist Spotify').toString().trim();
      final rawTracks = data['tracks'];

      if (rawTracks is! List || rawTracks.isEmpty) {
        return 'Playlist kosong atau link tidak valid';
      }

      final newPlaylist = Playlist(
        id: _newId(),
        name: playlistTitle.isEmpty ? 'Playlist Spotify' : playlistTitle,
      );
      playlists.add(newPlaylist);
      await _persist();

      final total = rawTracks.length;
      for (int i = 0; i < total; i++) {
        final item = rawTracks[i] as Map<String, dynamic>;
        final title = (item['title'] ?? '').toString().trim();
        final artist = (item['artist'] ?? '').toString().trim();
        final thumb = (item['thumbnail'] ?? '').toString().trim();
        if (title.isEmpty) continue;

        importStatus = 'Mengimpor ${i + 1}/$total: $title';
        notifyListeners();

        try {
          final found = await api.search('$title $artist');
          if (found.isNotEmpty) {
            final best = found.first;
            final song = Song(
              id: best.id,
              title: title,
              artist: artist.isNotEmpty ? artist : best.artist,
              album: playlistTitle,
              thumbnail: thumb.isNotEmpty ? thumb : best.thumbnail,
            );
            if (!newPlaylist.songs.any((s) => s.id == song.id)) {
              newPlaylist.songs.add(song);
            }
          }
        } catch (_) {}

        // Simpan bertahap setiap 5 lagu agar langsung muncul di UI & cloud
        if ((i + 1) % 5 == 0 || i == total - 1) {
          await _persist();
        }
      }

      return null;
    } catch (e) {
      debugPrint('import spotify error: $e');
      return 'Terjadi kesalahan saat mengimpor playlist';
    } finally {
      importingPlaylist = false;
      importStatus = '';
      notifyListeners();
    }
  }

  Future<void> downloadInto(Playlist p, Song song) async {
    if (downloadingId != null) return;
    try {
      final ready = _findDownloaded(song.id) ?? await _fetchAndStore(song);
      p.songs.removeWhere((s) => s.id == song.id);
      p.songs.add(ready);
      await _recordInteraction(artist: song.artist, weight: 5);
      await _persist();
    } catch (e) {
      debugPrint('download error: $e');
    } finally {
      downloadingId = null;
      downloadProgress = 0;
      notifyListeners();
    }
  }

  Future<Song> _fetchAndStore(Song song) async {
    downloadingId = song.id;
    downloadProgress = 0;
    notifyListeners();
    final mp3 = await api.resolveMp3(song.id);
    return _dl.download(song, mp3, (v) {
      downloadProgress = v;
      notifyListeners();
    });
  }

  Song? _findDownloaded(String id) {
    for (final p in playlists) {
      for (final s in p.songs) {
        if (s.id == id && s.isDownloaded) return s;
      }
    }
    return null;
  }

  /// Muat playlist dari akun Supabase saat ganti HP / login ulang
  Future<void> _syncPlaylistsFromCloud() async {
    final uid = _supabaseUser?.id;
    if (uid == null) return;

    try {
      final row = await Supabase.instance.client
          .from('users')
          .select('playlists')
          .eq('id', uid)
          .maybeSingle();

      final remoteList = row?['playlists'];
      if (remoteList is List && remoteList.isNotEmpty) {
        final cloudPlaylists = <Playlist>[];
        for (final raw in remoteList) {
          if (raw is Map<String, dynamic>) {
            final pl = Playlist(
              id: (raw['id'] ?? _newId()).toString(),
              name: (raw['name'] ?? 'Playlist').toString(),
            );
            final songsRaw = raw['songs'];
            if (songsRaw is List) {
              for (final sr in songsRaw) {
                if (sr is Map<String, dynamic>) {
                  pl.songs.add(Song.fromJson(sr));
                }
              }
            }
            cloudPlaylists.add(pl);
          }
        }

        if (cloudPlaylists.isNotEmpty) {
          // Gabungkan playlist lokal (jika ada yang berisi lagu) dengan cloud
          final merged = <String, Playlist>{
            for (final cp in cloudPlaylists) cp.id: cp,
          };
          for (final lp in playlists) {
            if (lp.songs.isNotEmpty && !merged.containsKey(lp.id)) {
              merged[lp.id] = lp;
            }
          }
          playlists = merged.values.toList();
          await _store.save(playlists);
        }
      } else if (playlists.isNotEmpty) {
        await _pushPlaylistsToCloud();
      }
    } catch (e) {
      debugPrint('sync playlists from cloud error: $e');
    }
  }

  Future<void> _pushPlaylistsToCloud() async {
    final uid = _supabaseUser?.id;
    if (uid == null) return;

    try {
      final payload = playlists
          .map((p) => {
                'id': p.id,
                'name': p.name,
                'songs': p.songs.map((s) => s.toJson()).toList(),
              })
          .toList();

      await Supabase.instance.client
          .from('users')
          .update({'playlists': payload}).eq('id', uid);
    } catch (e) {
      debugPrint('push playlists to cloud error: $e');
    }
  }

  Future<void> _persist() async {
    await _store.save(playlists);
    await _pushPlaylistsToCloud();
    notifyListeners();
  }

  String _newId() => DateTime.now().microsecondsSinceEpoch.toString();
}
