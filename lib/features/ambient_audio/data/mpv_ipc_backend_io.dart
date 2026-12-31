import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../domain/audio_models.dart';
import '../domain/audio_playback_backend.dart';

AudioPlaybackBackend createPlatformAudioBackend() {
  if (Platform.isLinux) {
    return MpvIpcAudioBackend();
  }
  return StubAudioBackend(
    supported: false,
    note:
        'Native audio backend ready for wiring on ${Platform.operatingSystem}. '
        'Add audioplayers + audio_session after installing platform headers.',
  );
}

/// Real offline Linux audio playback engine powered by `/usr/bin/mpv` via
/// Unix Domain Socket JSON IPC.
///
/// Benefits:
/// - Zero extra compile-time CMake/dev-header dependencies (no `libgstreamer-dev` needed).
/// - Supports MP3, OGG Vorbis, FLAC, WAV, M4A seamlessly.
/// - Low RAM footprint (~10 MB) and full gapless loop/seek/volume/EOF control.
class MpvIpcAudioBackend implements AudioPlaybackBackend {
  Process? _proc;
  Socket? _socket;
  StreamSubscription<String>? _lineSub;
  Timer? _pollTimer;
  String? _socketPath;
  bool _starting = false;
  bool _disposed = false;
  bool _hasMpv = true;
  bool _checkedMpv = false;
  bool _ignoreNextEof = false;
  int _reqId = 1;

  final _posCtrl = StreamController<Duration>.broadcast();
  final _durCtrl = StreamController<Duration>.broadcast();
  final _doneCtrl = StreamController<void>.broadcast();
  final _errCtrl = StreamController<String>.broadcast();
  final Map<int, Completer<Object?>> _pending = <int, Completer<Object?>>{};

  @override
  bool get isSupported => _hasMpv;

  @override
  String get backendName => 'mpv-ipc';

  @override
  String? get statusNote => _hasMpv
      ? 'Offline playback via mpv (Linux desktop)'
      : 'mpv not found in PATH. Install mpv to enable desktop audio playback.';

  @override
  Stream<Duration> get positionStream => _posCtrl.stream;

  @override
  Stream<Duration> get durationStream => _durCtrl.stream;

  @override
  Stream<void> get completedStream => _doneCtrl.stream;

  @override
  Stream<String> get errorStream => _errCtrl.stream;

  Future<bool> _ensureStarted() async {
    if (_socket != null && _proc != null) return true;
    if (_starting || _disposed) return false;
    _starting = true;

    try {
      if (!_checkedMpv) {
        _checkedMpv = true;
        final which = await Process.run('which', ['mpv']);
        _hasMpv = which.exitCode == 0;
        if (!_hasMpv) {
          _errCtrl.add('mpv is not installed on this Linux system.');
          return false;
        }
      }

      final sockPath = '/tmp/lifeos_mpv_${pid}_${DateTime.now().microsecondsSinceEpoch}.sock';
      _socketPath = sockPath;

      _proc = await Process.start(
        'mpv',
        [
          '--no-video',
          '--idle=yes',
          '--no-terminal',
          '--really-quiet',
          '--audio-display=no',
          '--gapless-audio=yes',
          '--input-ipc-server=$sockPath',
        ],
        runInShell: false,
      );

      // Watch unexpected termination gracefully.
      _proc!.exitCode.then((_) {
        _cleanupConnection();
      });

      // Wait briefly for the Unix IPC socket to appear.
      Socket? sock;
      for (int i = 0; i < 40; i++) {
        if (_disposed) return false;
        if (await File(sockPath).exists()) {
          try {
            sock = await Socket.connect(
              InternetAddress(sockPath, type: InternetAddressType.unix),
              0,
            );
            break;
          } catch (_) {}
        }
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }

      if (sock == null) {
        _errCtrl.add('Could not connect to mpv IPC socket.');
        await stop();
        return false;
      }

      _socket = sock;
      _lineSub = utf8.decoder
          .bind(sock)
          .transform(const LineSplitter())
          .listen(_handleLine, onError: (_) {}, onDone: _cleanupConnection);

      _pollTimer?.cancel();
      _pollTimer = Timer.periodic(
        const Duration(milliseconds: 450),
        (_) => _pollProgress(),
      );
      return true;
    } catch (e) {
      debugPrint('mpv startup error: $e');
      _errCtrl.add('Audio startup failed: $e');
      return false;
    } finally {
      _starting = false;
    }
  }

  Future<String?> _resolveLocalFile(AudioTrack track) async {
    if (track.filePath != null && track.filePath!.isNotEmpty) {
      final f = File(track.filePath!);
      if (await f.exists()) return f.path;
    }

    // Check user-supplied authorized local pack folder (e.g. ~/Documents/lifeos_audio/quran/yasser_al_dosari/028_al_qasas.mp3).
    final asset = track.assetPath;
    if (asset != null && asset.startsWith('assets/audio/')) {
      try {
        final docsDir = await getApplicationDocumentsDirectory();
        final rel = asset.substring('assets/audio/'.length);
        final userFile = File('${docsDir.path}/lifeos_audio/$rel');
        if (await userFile.exists() && await userFile.length() > 0) {
          return userFile.path;
        }
      } catch (_) {}
    }

    if (asset == null || asset.isEmpty) return null;

    // Cache bundled asset into local temp/cache directory once (avoids DB blobs).
    final baseDir = await getTemporaryDirectory();
    final cacheDir = Directory('${baseDir.path}/lifeos_audio_cache');
    if (!await cacheDir.exists()) {
      await cacheDir.create(recursive: true);
    }
    final fileName = asset.split('/').last;
    final cachedFile = File('${cacheDir.path}/$fileName');
    if (await cachedFile.exists() && await cachedFile.length() > 0) {
      return cachedFile.path;
    }

    try {
      final data = await rootBundle.load(asset);
      await cachedFile.writeAsBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        flush: true,
      );
      return cachedFile.path;
    } catch (e) {
      debugPrint('Asset missing ($asset): $e');
      return null;
    }
  }

  Future<Object?> _send(List<Object?> command) async {
    final sock = _socket;
    if (sock == null) return null;
    final id = _reqId++;
    final completer = Completer<Object?>();
    _pending[id] = completer;
    try {
      sock.writeln(jsonEncode({'command': command, 'request_id': id}));
    } catch (_) {
      _pending.remove(id);
      return null;
    }
    return completer.future.timeout(
      const Duration(seconds: 2),
      onTimeout: () {
        _pending.remove(id);
        return null;
      },
    );
  }

  void _handleLine(String line) {
    if (line.trim().isEmpty) return;
    try {
      final json = jsonDecode(line) as Map<String, Object?>;
      final reqId = json['request_id'];
      if (reqId is int && _pending.containsKey(reqId)) {
        _pending.remove(reqId)!.complete(json['data']);
        return;
      }
      final event = json['event'];
      if (event == 'end-file') {
        if (_ignoreNextEof) {
          _ignoreNextEof = false;
          return;
        }
        final reason = json['reason'];
        if (reason == 'eof') {
          _doneCtrl.add(null);
        } else if (reason == 'error') {
          _errCtrl.add('Could not decode audio file.');
        }
      }
    } catch (_) {}
  }

  Future<void> _pollProgress() async {
    if (_socket == null || _disposed) return;
    final posData = await _send(['get_property', 'time-pos']);
    if (posData is num) {
      _posCtrl.add(Duration(milliseconds: (posData * 1000).round()));
    }
    final durData = await _send(['get_property', 'duration']);
    if (durData is num && durData > 0) {
      _durCtrl.add(Duration(milliseconds: (durData * 1000).round()));
    }
  }

  @override
  Future<void> loadAndPlay(
    AudioTrack track, {
    Duration startPosition = Duration.zero,
    double volume = 0.70,
    bool loop = false,
  }) async {
    final path = await _resolveLocalFile(track);
    if (path == null) {
      _errCtrl.add('Audio file unavailable for "${track.title}".');
      return;
    }

    final ok = await _ensureStarted();
    if (!ok) return;

    _ignoreNextEof = false;
    await _send(['set_property', 'volume', (volume.clamp(0.0, 1.0) * 100)]);
    await _send(['set_property', 'loop-file', loop ? 'inf' : 'no']);
    await _send(['loadfile', path, 'replace']);
    await _send(['set_property', 'pause', false]);
    if (startPosition > Duration.zero) {
      await Future<void>.delayed(const Duration(milliseconds: 120));
      await _send(['seek', startPosition.inMilliseconds / 1000.0, 'absolute']);
    }
    _durCtrl.add(Duration(seconds: track.durationSeconds));
    _posCtrl.add(startPosition);
  }

  @override
  Future<void> pause() async {
    await _send(['set_property', 'pause', true]);
  }

  @override
  Future<void> resume() async {
    await _send(['set_property', 'pause', false]);
  }

  @override
  Future<void> seek(Duration position) async {
    final sec = position.inMilliseconds < 0 ? 0.0 : position.inMilliseconds / 1000.0;
    await _send(['seek', sec, 'absolute']);
    _posCtrl.add(position);
  }

  @override
  Future<void> setVolume(double volume) async {
    await _send(['set_property', 'volume', (volume.clamp(0.0, 1.0) * 100)]);
  }

  @override
  Future<void> stop() async {
    _ignoreNextEof = true;
    await _send(['stop']);
    _posCtrl.add(Duration.zero);
  }

  void _cleanupConnection() {
    _pollTimer?.cancel();
    _pollTimer = null;
    _lineSub?.cancel();
    _lineSub = null;
    _socket?.destroy();
    _socket = null;
    for (final c in _pending.values) {
      if (!c.isCompleted) c.complete(null);
    }
    _pending.clear();
    final sp = _socketPath;
    if (sp != null) {
      try {
        File(sp).deleteSync();
      } catch (_) {}
      _socketPath = null;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _cleanupConnection();
    _proc?.kill();
    _proc = null;
    _posCtrl.close();
    _durCtrl.close();
    _doneCtrl.close();
    _errCtrl.close();
  }
}
