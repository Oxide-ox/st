import 'dart:async';
import 'dart:ui';
import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'music_handler.dart';

class IslandBridge {
  IslandBridge(this.handler);

  final MusicHandler handler;

  static final ValueNotifier<bool> enabledNotifier = ValueNotifier<bool>(false);
  static IslandBridge? _instance;

  static const double _topOffset = 38.0; // Pas di bawah poni kamera Samsung A02s
  String _preset = 'Berwarna';
  MediaItem? _lastItem;
  bool _isPlaying = false;
  Duration _position = Duration.zero;
  StreamSubscription? _overlaySub;

  double get _dpr {
    final views = PlatformDispatcher.instance.views;
    return views.isNotEmpty ? views.first.devicePixelRatio : 2.0;
  }

  Future<void> init() async {
    _instance = this;
    final prefs = await SharedPreferences.getInstance();
    _preset = prefs.getString('island_preset') ?? 'Berwarna';
    final savedEnabled = prefs.getBool('island_overlay_enabled') ?? false;

    final granted = await FlutterOverlayWindow.isPermissionGranted();
    final active = await FlutterOverlayWindow.isActive();
    enabledNotifier.value = granted && (active || savedEnabled);

    // Terima perintah tombol dari Dynamic Island di luar app
    _overlaySub?.cancel();
    _overlaySub = FlutterOverlayWindow.overlayListener.listen((event) {
      if (event is Map) {
        final cmd = event['cmd'];
        if (cmd == 'toggle') {
          _isPlaying ? handler.pause() : handler.play();
        } else if (cmd == 'next') {
          handler.skipToNext();
        } else if (cmd == 'prev') {
          handler.skipToPrevious();
        } else if (cmd == 'expand') {
          _resizeOverlay(expanded: true);
        } else if (cmd == 'compact') {
          _resizeOverlay(expanded: false);
        }
      }
    });

    handler.mediaItem.listen((item) async {
      _lastItem = item;
      if (item != null && enabledNotifier.value) {
        await _ensureShown();
        await _pushState();
      }
    });

    handler.playbackState.listen((state) async {
      _isPlaying = state.playing;
      _position = state.updatePosition;
      if (enabledNotifier.value && _lastItem != null) {
        await _pushState();
      }
    });

    AudioService.position.listen((pos) {
      _position = pos;
      if (enabledNotifier.value && _isPlaying && _lastItem != null) {
        _pushState();
      }
    });
  }

  static Future<void> updatePreset(String preset) async {
    final inst = _instance;
    if (inst == null) return;
    inst._preset = preset;
    await inst._pushState();
  }

  static Future<bool> toggleFromUi() async {
    final inst = _instance;
    final prefs = await SharedPreferences.getInstance();

    if (enabledNotifier.value) {
      if (await FlutterOverlayWindow.isActive()) {
        await FlutterOverlayWindow.closeOverlay();
      }
      enabledNotifier.value = false;
      await prefs.setBool('island_overlay_enabled', false);
      return false;
    }

    var granted = await FlutterOverlayWindow.isPermissionGranted();
    if (!granted) {
      granted = (await FlutterOverlayWindow.requestPermission()) ?? false;
    }
    if (!granted) {
      enabledNotifier.value = false;
      return false;
    }

    enabledNotifier.value = true;
    await prefs.setBool('island_overlay_enabled', true);

    if (inst != null) {
      await inst._ensureShown();
      await inst._pushState();
    }
    return true;
  }

  Future<void> _ensureShown() async {
    if (await FlutterOverlayWindow.isActive()) return;
    final dpr = _dpr;
    await FlutterOverlayWindow.showOverlay(
      height: (42 * dpr).round(),
      width: (220 * dpr).round(),
      alignment: OverlayAlignment.topCenter,
      flag: OverlayFlag.defaultFlag,
      enableDrag: false,
      startPosition: OverlayPosition(0, _topOffset * dpr),
    );
  }

  Future<void> _resizeOverlay({required bool expanded}) async {
    if (!await FlutterOverlayWindow.isActive()) return;
    final dpr = _dpr;
    final width = expanded ? WindowSize.matchParent : (220 * dpr).round();
    final height = expanded ? (168 * dpr).round() : (42 * dpr).round();
    await FlutterOverlayWindow.resizeOverlay(width, height, false);
  }

  Future<void> _pushState() async {
    if (!await FlutterOverlayWindow.isActive()) return;
    final item = _lastItem;
    await FlutterOverlayWindow.shareData({
      'title': item?.title ?? 'Mokalanc',
      'artist': item?.artist ?? 'Siap memutar musik',
      'artUri': item?.artUri?.toString() ?? '',
      'playing': _isPlaying,
      'posMs': _position.inMilliseconds,
      'durMs': (item?.duration ?? const Duration(minutes: 3)).inMilliseconds,
      'preset': _preset,
    });
  }
}
