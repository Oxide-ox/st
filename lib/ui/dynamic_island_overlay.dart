import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';

void runDynamicIslandOverlay() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: _ExternalDynamicIslandView(),
    ),
  );
}

class _ExternalDynamicIslandView extends StatefulWidget {
  const _ExternalDynamicIslandView();

  @override
  State<_ExternalDynamicIslandView> createState() =>
      _ExternalDynamicIslandViewState();
}

class _ExternalDynamicIslandViewState
    extends State<_ExternalDynamicIslandView> {
  bool _expanded = false;
  String _title = 'Mokalanc';
  String _artist = 'Siap memutar musik';
  String _artUri = '';
  bool _playing = false;
  int _posMs = 0;
  int _durMs = 180000;
  String _preset = 'Berwarna';

  @override
  void initState() {
    super.initState();
    FlutterOverlayWindow.overlayListener.listen((data) {
      if (data is Map && mounted) {
        setState(() {
          _title = (data['title'] ?? _title).toString();
          _artist = (data['artist'] ?? _artist).toString();
          _artUri = (data['artUri'] ?? '').toString();
          _playing = data['playing'] == true;
          _posMs = (data['posMs'] as num?)?.toInt() ?? 0;
          _durMs = (data['durMs'] as num?)?.toInt() ?? 180000;
          _preset = (data['preset'] ?? 'Berwarna').toString();
        });
      }
    });
  }

  BoxDecoration _decoration() {
    final radius = BorderRadius.circular(_expanded ? 28 : 24);
    switch (_preset) {
      case 'iPhone':
        return BoxDecoration(
          color: Colors.black,
          borderRadius: radius,
          border: Border.all(color: Colors.white12),
        );
      case 'Kaca':
        return BoxDecoration(
          color: const Color(0xFF1B1E38).withValues(alpha: 0.88),
          borderRadius: radius,
          border: Border.all(color: Colors.white24),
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
            color: const Color(0xFF818CF8).withValues(alpha: 0.5),
          ),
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
        );
    }
  }

  Widget _cover(double size, double radius) {
    Widget img;
    if (_artUri.startsWith('file://')) {
      img = Image.file(
        File(Uri.parse(_artUri).toFilePath()),
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _fallbackIcon(size),
      );
    } else if (_artUri.startsWith('http')) {
      img = Image.network(
        _artUri,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _fallbackIcon(size),
      );
    } else {
      img = _fallbackIcon(size);
    }
    return ClipRRect(borderRadius: BorderRadius.circular(radius), child: img);
  }

  Widget _fallbackIcon(double size) => Container(
        width: size,
        height: size,
        color: Colors.white12,
        child: Icon(Icons.music_note_rounded,
            color: Colors.white, size: size * 0.55),
      );

  String _fmt(int ms) {
    final totalSec = (ms / 1000).floor().clamp(0, 35999);
    final m = totalSec ~/ 60;
    final s = (totalSec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _toggleSize() async {
    final next = !_expanded;
    setState(() => _expanded = next);
    await FlutterOverlayWindow.shareData({'cmd': next ? 'expand' : 'compact'});
  }

  @override
  Widget build(BuildContext context) {
    final ratio = _durMs <= 0 ? 0.0 : (_posMs / _durMs).clamp(0.0, 1.0);
    final remMs = (_durMs - _posMs).clamp(0, _durMs);

    return Material(
      color: Colors.transparent,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: _expanded ? 14 : 0),
        child: GestureDetector(
          onTap: _toggleSize,
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: _expanded ? 16 : 12,
              vertical: _expanded ? 12 : 7,
            ),
            decoration: _decoration(),
            child: _expanded
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          _cover(46, 13),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  _artist,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.graphic_eq_rounded,
                              color: Colors.white, size: 20),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Text(_fmt(_posMs),
                              style: const TextStyle(
                                  color: Colors.white70, fontSize: 10.5)),
                          Expanded(
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  value: ratio,
                                  minHeight: 4,
                                  backgroundColor: Colors.white24,
                                  valueColor: const AlwaysStoppedAnimation(
                                      Colors.white),
                                ),
                              ),
                            ),
                          ),
                          Text('-${_fmt(remMs)}',
                              style: const TextStyle(
                                  color: Colors.white70, fontSize: 10.5)),
                        ],
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.skip_previous_rounded,
                                color: Colors.white, size: 26),
                            onPressed: () => FlutterOverlayWindow.shareData(
                                {'cmd': 'prev'}),
                          ),
                          IconButton(
                            icon: Icon(
                              _playing
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              color: Colors.white,
                              size: 30,
                            ),
                            onPressed: () => FlutterOverlayWindow.shareData(
                                {'cmd': 'toggle'}),
                          ),
                          IconButton(
                            icon: const Icon(Icons.skip_next_rounded,
                                color: Colors.white, size: 26),
                            onPressed: () => FlutterOverlayWindow.shareData(
                                {'cmd': 'next'}),
                          ),
                        ],
                      ),
                    ],
                  )
                : Row(
                    children: [
                      _cover(24, 12),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _title,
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
                      const Icon(Icons.graphic_eq_rounded,
                          color: Colors.white70, size: 16),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
