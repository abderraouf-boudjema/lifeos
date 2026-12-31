import 'package:flutter/material.dart';

import '../../../core/theme/app_icons.dart';
import '../../../core/theme/design_tokens.dart';

/// Top-level Ambient Audio categories.
enum AudioCategory {
  lofi('lofi', 'Lo-fi', 'Calm instrumental focus music', LifeOsTokens.secondary),
  quran(
    'quran',
    'Quran',
    'Recitations by reciter, surah & collection',
    LifeOsTokens.accentQuran,
  ),
  nature(
    'nature',
    'Nature',
    'Rain, forest, ocean, river, wind & birds',
    LifeOsTokens.highlightCyan,
  );

  const AudioCategory(this.dbValue, this.label, this.subtitle, this.color);

  final String dbValue;
  final String label;
  final String subtitle;
  final Color color;

  IconData get icon => switch (this) {
        AudioCategory.lofi => LifeOsIcons.sparkles,
        AudioCategory.quran => LifeOsIcons.quran,
        AudioCategory.nature => LifeOsIcons.compass,
      };

  static AudioCategory fromDbValue(String value) => AudioCategory.values
      .firstWhere((c) => c.dbValue == value, orElse: () => AudioCategory.nature);
}

enum AudioRepeatMode {
  off('off', 'Off'),
  one('one', 'Repeat one'),
  all('all', 'Repeat all');

  const AudioRepeatMode(this.dbValue, this.label);

  final String dbValue;
  final String label;

  AudioRepeatMode get next => switch (this) {
        AudioRepeatMode.off => AudioRepeatMode.all,
        AudioRepeatMode.all => AudioRepeatMode.one,
        AudioRepeatMode.one => AudioRepeatMode.off,
      };

  static AudioRepeatMode fromDbValue(String value) => AudioRepeatMode.values
      .firstWhere((m) => m.dbValue == value, orElse: () => AudioRepeatMode.all);
}

enum AudioPlaybackStatus {
  idle,
  loading,
  playing,
  paused,
  error,
}

enum AudioAvailability {
  bundled('bundled', 'Offline ready'),
  localUserFile('local_user_file', 'Local file'),
  offlinePending('offline_pending', 'Offline pending');

  const AudioAvailability(this.dbValue, this.label);

  final String dbValue;
  final String label;

  bool get isPlayable => this != AudioAvailability.offlinePending;
}

/// Immutable track metadata. Audio binaries are NEVER stored in SQLite.
@immutable
class AudioTrack {
  const AudioTrack({
    required this.id,
    required this.title,
    required this.artistOrReciter,
    required this.category,
    required this.durationSeconds,
    required this.licenseLabel,
    required this.sourceAttribution,
    this.availability = AudioAvailability.bundled,
    this.sourceUrl,
    this.assetPath,
    this.filePath,
    this.subtitle,
    this.isLoopingAmbience = false,
    this.surahNumber,
    this.surahName,
    this.arabicTitle,
    this.collection,
    this.tags = const <String>[],
  });

  final String id;
  final String title;
  final String artistOrReciter;
  final AudioCategory category;
  final int durationSeconds;
  final String licenseLabel;
  final String sourceAttribution;
  final AudioAvailability availability;
  final String? sourceUrl;

  /// Bundled offline Flutter asset path (e.g. `assets/audio/nature/rain_loop.ogg`).
  final String? assetPath;

  /// Optional absolute local filesystem path for user-supplied packs.
  final String? filePath;

  final String? subtitle;
  final bool isLoopingAmbience;

  // Quran recitation metadata
  final int? surahNumber;
  final String? surahName;
  final String? arabicTitle;
  final String? collection;

  final List<String> tags;

  bool get isQuran => category == AudioCategory.quran;
  bool get hasPlayableSource =>
      availability.isPlayable &&
      ((assetPath != null && assetPath!.isNotEmpty) ||
          (filePath != null && filePath!.isNotEmpty));
}

@immutable
class AudioPreferencesItem {
  const AudioPreferencesItem({
    required this.id,
    this.defaultVolume = 0.70,
    this.autoplay = true,
    this.shuffleEnabled = false,
    this.repeatMode = AudioRepeatMode.all,
    this.preferredCategory = AudioCategory.nature,
    this.lastTrackId,
    this.lastPositionSeconds = 0,
    this.sleepTimerMinutes = 0,
  });

  final String id;
  final double defaultVolume;
  final bool autoplay;
  final bool shuffleEnabled;
  final AudioRepeatMode repeatMode;
  final AudioCategory preferredCategory;
  final String? lastTrackId;
  final int lastPositionSeconds;
  final int sleepTimerMinutes;

  AudioPreferencesItem copyWith({
    double? defaultVolume,
    bool? autoplay,
    bool? shuffleEnabled,
    AudioRepeatMode? repeatMode,
    AudioCategory? preferredCategory,
    String? lastTrackId,
    bool clearLastTrack = false,
    int? lastPositionSeconds,
    int? sleepTimerMinutes,
  }) {
    return AudioPreferencesItem(
      id: id,
      defaultVolume: defaultVolume ?? this.defaultVolume,
      autoplay: autoplay ?? this.autoplay,
      shuffleEnabled: shuffleEnabled ?? this.shuffleEnabled,
      repeatMode: repeatMode ?? this.repeatMode,
      preferredCategory: preferredCategory ?? this.preferredCategory,
      lastTrackId: clearLastTrack ? null : (lastTrackId ?? this.lastTrackId),
      lastPositionSeconds: lastPositionSeconds ?? this.lastPositionSeconds,
      sleepTimerMinutes: sleepTimerMinutes ?? this.sleepTimerMinutes,
    );
  }
}

@immutable
class AudioHistoryItem {
  const AudioHistoryItem({
    required this.id,
    required this.trackId,
    required this.title,
    required this.artistOrReciter,
    required this.category,
    required this.playedAt,
    required this.durationListenedSeconds,
  });

  final String id;
  final String trackId;
  final String title;
  final String artistOrReciter;
  final AudioCategory category;
  final DateTime playedAt;
  final int durationListenedSeconds;
}

@immutable
class AudioPlayerState {
  const AudioPlayerState({
    this.status = AudioPlaybackStatus.idle,
    this.currentTrack,
    this.queue = const <AudioTrack>[],
    this.queueIndex = -1,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.volume = 0.70,
    this.shuffle = false,
    this.repeatMode = AudioRepeatMode.all,
    this.sleepTimerEndsAt,
    this.errorMessage,
    this.backendAvailable = true,
    this.backendNote,
  });

  final AudioPlaybackStatus status;
  final AudioTrack? currentTrack;
  final List<AudioTrack> queue;
  final int queueIndex;
  final Duration position;
  final Duration duration;
  final double volume;
  final bool shuffle;
  final AudioRepeatMode repeatMode;
  final DateTime? sleepTimerEndsAt;
  final String? errorMessage;
  final bool backendAvailable;
  final String? backendNote;

  bool get isPlaying => status == AudioPlaybackStatus.playing;
  bool get hasTrack => currentTrack != null;

  double get progress {
    final totalMs = duration.inMilliseconds;
    if (totalMs <= 0) return 0.0;
    return (position.inMilliseconds / totalMs).clamp(0.0, 1.0);
  }

  AudioPlayerState copyWith({
    AudioPlaybackStatus? status,
    AudioTrack? currentTrack,
    bool clearTrack = false,
    List<AudioTrack>? queue,
    int? queueIndex,
    Duration? position,
    Duration? duration,
    double? volume,
    bool? shuffle,
    AudioRepeatMode? repeatMode,
    DateTime? sleepTimerEndsAt,
    bool clearSleepTimer = false,
    String? errorMessage,
    bool clearError = false,
    bool? backendAvailable,
    String? backendNote,
  }) {
    return AudioPlayerState(
      status: status ?? this.status,
      currentTrack: clearTrack ? null : (currentTrack ?? this.currentTrack),
      queue: queue ?? this.queue,
      queueIndex: queueIndex ?? this.queueIndex,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      volume: volume ?? this.volume,
      shuffle: shuffle ?? this.shuffle,
      repeatMode: repeatMode ?? this.repeatMode,
      sleepTimerEndsAt:
          clearSleepTimer ? null : (sleepTimerEndsAt ?? this.sleepTimerEndsAt),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      backendAvailable: backendAvailable ?? this.backendAvailable,
      backendNote: backendNote ?? this.backendNote,
    );
  }
}

/// Formats seconds cleanly as `MM:SS` or `HH:MM:SS`.
String formatAudioDuration(Duration d) {
  final total = d.inSeconds < 0 ? 0 : d.inSeconds;
  final h = total ~/ 3600;
  final m = (total % 3600) ~/ 60;
  final s = total % 60;
  if (h > 0) {
    return '${h.toString().padLeft(2, '0')}:'
        '${m.toString().padLeft(2, '0')}:'
        '${s.toString().padLeft(2, '0')}';
  }
  return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
}
