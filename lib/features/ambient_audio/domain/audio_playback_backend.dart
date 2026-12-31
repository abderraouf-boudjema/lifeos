import 'dart:async';

import 'audio_models.dart';

/// Platform-agnostic playback engine contract.
///
/// Linux uses `MpvIpcAudioBackend` (real offline playback via `/usr/bin/mpv`
/// JSON IPC without requiring `libgstreamer1.0-dev` headers).
/// Tests and unconfigured platforms fall back safely to [StubAudioBackend].
abstract interface class AudioPlaybackBackend {
  bool get isSupported;
  String get backendName;
  String? get statusNote;

  Stream<Duration> get positionStream;
  Stream<Duration> get durationStream;
  Stream<void> get completedStream;
  Stream<String> get errorStream;

  Future<void> loadAndPlay(
    AudioTrack track, {
    Duration startPosition = Duration.zero,
    double volume = 0.70,
    bool loop = false,
  });
  Future<void> pause();
  Future<void> resume();
  Future<void> seek(Duration position);
  Future<void> setVolume(double volume);
  Future<void> stop();
  void dispose();
}

/// Safe fallback backend used in automated tests or when no native audio
/// player binary/plugin is configured on the current platform.
class StubAudioBackend implements AudioPlaybackBackend {
  StubAudioBackend({
    this.supported = false,
    this.note =
        'Audio playback backend unavailable on this platform. On Linux, install mpv; on Android/Web, enable native audioplayers.',
  });

  final bool supported;
  final String? note;

  final _posCtrl = StreamController<Duration>.broadcast();
  final _durCtrl = StreamController<Duration>.broadcast();
  final _doneCtrl = StreamController<void>.broadcast();
  final _errCtrl = StreamController<String>.broadcast();

  @override
  bool get isSupported => supported;

  @override
  String get backendName => 'stub';

  @override
  String? get statusNote => note;

  @override
  Stream<Duration> get positionStream => _posCtrl.stream;

  @override
  Stream<Duration> get durationStream => _durCtrl.stream;

  @override
  Stream<void> get completedStream => _doneCtrl.stream;

  @override
  Stream<String> get errorStream => _errCtrl.stream;

  @override
  Future<void> loadAndPlay(
    AudioTrack track, {
    Duration startPosition = Duration.zero,
    double volume = 0.70,
    bool loop = false,
  }) async {
    _durCtrl.add(Duration(seconds: track.durationSeconds));
    _posCtrl.add(startPosition);
    if (!supported) {
      _errCtrl.add(note ?? 'Audio backend unavailable.');
    }
  }

  @override
  Future<void> pause() async {}

  @override
  Future<void> resume() async {}

  @override
  Future<void> seek(Duration position) async {
    _posCtrl.add(position);
  }

  @override
  Future<void> setVolume(double volume) async {}

  @override
  Future<void> stop() async {
    _posCtrl.add(Duration.zero);
  }

  @override
  void dispose() {
    _posCtrl.close();
    _durCtrl.close();
    _doneCtrl.close();
    _errCtrl.close();
  }
}
