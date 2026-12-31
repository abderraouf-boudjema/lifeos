import '../domain/audio_playback_backend.dart';

AudioPlaybackBackend createPlatformAudioBackend() {
  return StubAudioBackend(
    supported: false,
    note:
        'Web/native playback plugin is not yet enabled in pubspec.yaml. Linux desktop plays offline audio via mpv.',
  );
}
