import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/song.dart';

class MusicApi {
  static const _nexrayBase = 'https://api.nexray.eu.cc';

  Future<List<Song>> search(String query) async {
    final url = Uri.parse(
        '$_nexrayBase/search/spotify?q=${Uri.encodeQueryComponent(query)}');
    final res = await http.get(url).timeout(const Duration(seconds: 12));
    if (res.statusCode != 200) throw Exception('search ${res.statusCode}');
    final data = json.decode(res.body) as Map<String, dynamic>;
    if (data['status'] != true) return [];
    return (data['result'] as List)
        .take(20)
        .map((e) => Song.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<String> resolveMp3(String spotifyUrl) async {
    final targetUrl = spotifyUrl.startsWith('http')
        ? spotifyUrl
        : 'https://open.spotify.com/track/$spotifyUrl';
    final encoded = Uri.encodeComponent(targetUrl);

    final resolvers = <Future<String> Function()>[
      () => _resolveIkyySpotify(encoded),
      () => _resolveIkyyAio(encoded),
      () => _resolveNexraySpotify(encoded),
      () => _resolveNexrayAio(encoded),
      () => _resolveYonzSpotify(encoded),
      () => _resolveYonzAio(encoded),
      () => _resolveSnowping(encoded),
    ];

    final errors = <String>[];
    for (final resolve in resolvers) {
      try {
        final mp3Url = await resolve();
        if (mp3Url.startsWith('http')) {
          return mp3Url;
        }
      } catch (e) {
        errors.add(e.toString());
      }
    }

    throw Exception('Semua API gagal: ${errors.join(' | ')}');
  }

  Future<String> _resolveIkyySpotify(String encodedUrl) async {
    final url =
        Uri.parse('https://api.ikyyxd.my.id/download/spotifydlv2?url=$encodedUrl');
    final res = await http.get(url).timeout(const Duration(seconds: 12));
    if (res.statusCode != 200) throw Exception('ikyy_sp ${res.statusCode}');
    final data = json.decode(res.body) as Map<String, dynamic>;
    if (data['status'] != true) throw Exception('ikyy_sp status false');
    final result = data['result'] as Map<String, dynamic>?;
    final link = (result?['downloadUrl'] ?? result?['mediaUrl']) as String?;
    if (link == null || link.isEmpty) throw Exception('ikyy_sp empty url');
    return link;
  }

  Future<String> _resolveIkyyAio(String encodedUrl) async {
    final url =
        Uri.parse('https://api.ikyyxd.my.id/download/all-in-one?url=$encodedUrl');
    final res = await http.get(url).timeout(const Duration(seconds: 12));
    if (res.statusCode != 200) throw Exception('ikyy_aio ${res.statusCode}');
    final data = json.decode(res.body) as Map<String, dynamic>;
    if (data['status'] != true) throw Exception('ikyy_aio status false');
    final link = _extractFirstMediaUrl(data['result']);
    if (link == null || link.isEmpty) throw Exception('ikyy_aio empty url');
    return link;
  }

  Future<String> _resolveNexraySpotify(String encodedUrl) async {
    final url = Uri.parse('$_nexrayBase/downloader/spotify?url=$encodedUrl');
    final res = await http.get(url).timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) throw Exception('nexray_sp ${res.statusCode}');
    final data = json.decode(res.body) as Map<String, dynamic>;
    if (data['status'] != true) throw Exception('nexray_sp status false');
    final link = data['result']?['url'] as String?;
    if (link == null || link.isEmpty) throw Exception('nexray_sp empty url');
    return link;
  }

  Future<String> _resolveNexrayAio(String encodedUrl) async {
    final url =
        Uri.parse('https://api.nexray.loc.cc/downloader/aio?url=$encodedUrl');
    final res = await http.get(url).timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) throw Exception('nexray_aio ${res.statusCode}');
    final data = json.decode(res.body) as Map<String, dynamic>;
    if (data['status'] != true) throw Exception('nexray_aio status false');
    final link = _extractFirstMediaUrl(data['result']);
    if (link == null || link.isEmpty) throw Exception('nexray_aio empty url');
    return link;
  }

  Future<String> _resolveYonzSpotify(String encodedUrl) async {
    final url = Uri.parse(
        'https://api.yonz.cloud/download/spotify?apikey=W62R&url=$encodedUrl');
    final res = await http.get(url).timeout(const Duration(seconds: 22));
    if (res.statusCode != 200) throw Exception('yonz_sp ${res.statusCode}');
    final data = json.decode(res.body) as Map<String, dynamic>;
    if (data['status'] != true) throw Exception('yonz_sp status false');
    final result = data['result'] as Map<String, dynamic>?;
    final link = (result?['downloadUrl'] ?? result?['url_audio_mp3']) as String?;
    if (link == null || link.isEmpty) throw Exception('yonz_sp empty url');
    return link;
  }

  Future<String> _resolveYonzAio(String encodedUrl) async {
    final url = Uri.parse(
        'https://api.yonz.cloud/download/aio?apikey=XTEN&url=$encodedUrl');
    final res = await http.get(url).timeout(const Duration(seconds: 22));
    if (res.statusCode != 200) throw Exception('yonz_aio ${res.statusCode}');
    final data = json.decode(res.body) as Map<String, dynamic>;
    if (data['status'] != true) throw Exception('yonz_aio status false');
    final result = data['result'] as Map<String, dynamic>?;
    final link = (result?['downloadUrl'] ??
        result?['download_url'] ??
        result?['download']?['recommended']?['url']) as String?;
    if (link == null || link.isEmpty) throw Exception('yonz_aio empty url');
    return link;
  }

  Future<String> _resolveSnowping(String encodedUrl) async {
    final url = Uri.parse(
        'https://api.snowping.cfd/api/downloader/spotify?url=$encodedUrl');
    final res = await http.get(url).timeout(const Duration(seconds: 12));
    if (res.statusCode != 200) throw Exception('snowping ${res.statusCode}');
    final data = json.decode(res.body) as Map<String, dynamic>;
    if (data['status'] != 200 && data['status'] != true) {
      throw Exception('snowping status ${data['status']}');
    }
    final link = data['result']?['download_url'] as String?;
    if (link == null || link.isEmpty) throw Exception('snowping empty url');
    return link;
  }

  String? _extractFirstMediaUrl(dynamic result) {
    if (result is! Map<String, dynamic>) return null;
    final medias = result['medias'];
    if (medias is List && medias.isNotEmpty) {
      final first = medias.first;
      if (first is Map<String, dynamic>) {
        final u = first['url'] as String?;
        if (u != null && u.isNotEmpty) return u;
      }
    }
    return null;
  }
}
