import 'dart:math' as math;
import 'dart:typed_data';

import 'study_models.dart';

/// Modular integration boundary for the Ambient Audio engine.
///
/// The Study Timer Engine and Focus Forest never depend on a concrete audio
/// implementation; any audio error fails silently without affecting tracking.
abstract interface class AmbientAudioPort {
  Future<void> setPreset(AmbientPreset preset, {required double volume});
  Future<void> setVolume(double volume);
  Future<void> playChime();
  Future<void> stop();
  void dispose();
}

/// Phase 1 placeholder adapter for Ambient Audio integration.
/// Keeps the timer engine cleanly decoupled until the audio player module lands.
final class NoOpAmbientAudioAdapter implements AmbientAudioPort {
  const NoOpAmbientAudioAdapter();

  @override
  Future<void> setPreset(AmbientPreset preset, {required double volume}) async {}

  @override
  Future<void> setVolume(double volume) async {}

  @override
  Future<void> playChime() async {}

  @override
  Future<void> stop() async {}

  @override
  void dispose() {}
}

/// Pure-Dart offline PCM/WAV synthesizer for subtle calm focus soundscapes.
/// Zero external URLs, zero copyrighted tracks, 100% deterministic.
final class AmbientWaveSynthesizer {
  AmbientWaveSynthesizer._();

  static Uint8List generateLoopWav(
    AmbientPreset preset, {
    int sampleRate = 22050,
    int seconds = 4,
  }) {
    final numSamples = sampleRate * seconds;
    final samples = Int16List(numSamples);
    final rng = math.Random(1337);

    switch (preset) {
      case AmbientPreset.none:
        break;
      case AmbientPreset.brownNoise:
        var last = 0.0;
        for (int i = 0; i < numSamples; i++) {
          final white = rng.nextDouble() * 2 - 1;
          last = (last + 0.02 * white) / 1.02;
          samples[i] = (last * 3.0 * 14000).clamp(-32767, 32767).round();
        }
      case AmbientPreset.rain:
        var lp = 0.0;
        for (int i = 0; i < numSamples; i++) {
          final white = rng.nextDouble() * 2 - 1;
          final mod = 0.8 + 0.2 * math.sin(2 * math.pi * i / (sampleRate * 4));
          lp = lp + 0.14 * (white - lp);
          samples[i] = (lp * mod * 11000).clamp(-32767, 32767).round();
        }
      case AmbientPreset.forestWind:
        var lp = 0.0;
        var lp2 = 0.0;
        for (int i = 0; i < numSamples; i++) {
          final white = rng.nextDouble() * 2 - 1;
          final swell =
              0.45 + 0.55 * (0.5 + 0.5 * math.sin(2 * math.pi * i / (sampleRate * 4)));
          lp = lp + 0.045 * (white - lp);
          lp2 = lp2 + 0.03 * (lp - lp2);
          samples[i] = (lp2 * swell * 20000).clamp(-32767, 32767).round();
        }
      case AmbientPreset.softDrone:
        // Warm peaceful A-minor harmonic fifth pad (110Hz + 165Hz + 220Hz).
        for (int i = 0; i < numSamples; i++) {
          final t = i / sampleRate;
          final env = 0.85 + 0.15 * math.sin(2 * math.pi * t / seconds);
          final val = 0.5 * math.sin(2 * math.pi * 110 * t) +
              0.3 * math.sin(2 * math.pi * 165 * t) +
              0.2 * math.sin(2 * math.pi * 220 * t);
          samples[i] = (val * env * 6500).clamp(-32767, 32767).round();
        }
    }

    // Crossfade start/end for seamless looping (first/last 400 samples).
    const fade = 400;
    if (numSamples > fade * 2) {
      for (int i = 0; i < fade; i++) {
        final w = i / fade;
        final blended =
            (samples[i] * w + samples[numSamples - fade + i] * (1 - w)).round();
        samples[i] = blended;
        samples[numSamples - fade + i] = blended;
      }
    }

    return _encodeWav16Mono(samples, sampleRate);
  }

  static Uint8List generateChimeWav({int sampleRate = 22050}) {
    final numSamples = (sampleRate * 1.1).round();
    final samples = Int16List(numSamples);
    for (int i = 0; i < numSamples; i++) {
      final t = i / sampleRate;
      final env = math.exp(-t * 3.8);
      final v = 0.65 * math.sin(2 * math.pi * 528 * t) +
          0.35 * math.sin(2 * math.pi * 792 * t);
      samples[i] = (v * env * 9500).clamp(-32767, 32767).round();
    }
    return _encodeWav16Mono(samples, sampleRate);
  }

  static Uint8List _encodeWav16Mono(Int16List samples, int sampleRate) {
    final dataBytes = samples.length * 2;
    final byteData = ByteData(44 + dataBytes);

    void writeAscii(int offset, String text) {
      for (int i = 0; i < text.length; i++) {
        byteData.setUint8(offset + i, text.codeUnitAt(i));
      }
    }

    writeAscii(0, 'RIFF');
    byteData.setUint32(4, 36 + dataBytes, Endian.little);
    writeAscii(8, 'WAVE');
    writeAscii(12, 'fmt ');
    byteData.setUint32(16, 16, Endian.little);
    byteData.setUint16(20, 1, Endian.little); // PCM
    byteData.setUint16(22, 1, Endian.little); // Mono
    byteData.setUint32(24, sampleRate, Endian.little);
    byteData.setUint32(28, sampleRate * 2, Endian.little);
    byteData.setUint16(32, 2, Endian.little);
    byteData.setUint16(34, 16, Endian.little);
    writeAscii(36, 'data');
    byteData.setUint32(40, dataBytes, Endian.little);

    for (int i = 0; i < samples.length; i++) {
      byteData.setInt16(44 + i * 2, samples[i], Endian.little);
    }

    return byteData.buffer.asUint8List();
  }
}
