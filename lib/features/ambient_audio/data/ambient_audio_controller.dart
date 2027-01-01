import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_provider.dart';
import '../../../core/services/core_providers.dart';
import '../../quran/data/quran_radio_service.dart';
import '../domain/audio_catalog.dart';
import '../domain/audio_models.dart';
import '../domain/audio_playback_backend.dart';
import 'drift_ambient_audio_repository.dart';
import 'mpv_ipc_backend.dart';

final ambientAudioRepositoryProvider =
    Provider<DriftAmbientAudioRepository>((ref) {
  return DriftAmbientAudioRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(idGeneratorProvider),
  );
});

/// Override this provider in tests with [StubAudioBackend].
final audioPlaybackBackendProvider = Provider<AudioPlaybackBackend>((ref) {
  final backend = createPlatformAudioBackend();
  ref.onDispose(backend.dispose);
  return backend;
});

/// Complete library catalog (bundled CC0 tracks + downloaded Quran Radio files).
final audioCatalogProvider = Provider<List<AudioTrack>>((ref) {
  final downloaded =
      ref.watch(quranRadioDownloadedProvider).value ?? const [];
  if (downloaded.isEmpty) return BundledAudioCatalog.tracks;
  return <AudioTrack>[
    ...downloaded.map((e) => e.track),
    ...BundledAudioCatalog.tracks,
  ];
});

final audioFavoritesProvider = StreamProvider<Set<String>>((ref) {
  return ref.watch(ambientAudioRepositoryProvider).watchFavoriteTrackIds();
});

final audioHistoryProvider = StreamProvider<List<AudioHistoryItem>>((ref) {
  return ref.watch(ambientAudioRepositoryProvider).watchHistory(limit: 40);
});

final audioPreferencesStreamProvider =
    StreamProvider<AudioPreferencesItem>((ref) {
  return ref.watch(ambientAudioRepositoryProvider).watchPreferences();
});

/// Single global shared Ambient Audio playback controller.
///
/// Powers the Main Dashboard widget, Study Center, global Mini-Player, and
/// Full Player simultaneously. Completely independent of the Study Timer.
class AmbientAudioController extends Notifier<AudioPlayerState> {
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<Duration>? _durSub;
  StreamSubscription<void>? _doneSub;
  StreamSubscription<String>? _errSub;
  Timer? _sleepTimer;
  Timer? _persistPosTimer;
  final math.Random _rng = math.Random();
  bool _hasLoadedIntoBackend = false;
  bool _userActed = false;

  DriftAmbientAudioRepository get _repo =>
      ref.read(ambientAudioRepositoryProvider);

  AudioPlaybackBackend get _backend => ref.read(audioPlaybackBackendProvider);

  DateTime _now() => ref.read(clockProvider).nowUtc();

  @override
  AudioPlayerState build() {
    final backend = _backend;
    _posSub = backend.positionStream.listen((pos) {
      if (state.status == AudioPlaybackStatus.playing ||
          state.status == AudioPlaybackStatus.paused) {
        state = state.copyWith(position: pos);
      }
    });
    _durSub = backend.durationStream.listen((dur) {
      if (dur > Duration.zero) {
        state = state.copyWith(duration: dur);
      }
    });
    _doneSub = backend.completedStream.listen((_) => _onTrackCompleted());
    _errSub = backend.errorStream.listen((msg) {
      state = state.copyWith(
        status: AudioPlaybackStatus.error,
        errorMessage: msg,
      );
    });

    ref.onDispose(() {
      _posSub?.cancel();
      _durSub?.cancel();
      _doneSub?.cancel();
      _errSub?.cancel();
      _sleepTimer?.cancel();
      _persistPosTimer?.cancel();
    });

    // Restore persisted audio preferences & last played track cleanly.
    Future.microtask(restoreState);

    return AudioPlayerState(
      backendAvailable: backend.isSupported,
      backendNote: backend.statusNote,
    );
  }

  Future<void> restoreState() async {
    try {
      final prefs = await _repo.loadPreferences();
      if (_userActed) return; // Never overwrite active playback started on launch.
      final catalog = ref.read(audioCatalogProvider);
      AudioTrack? lastTrack;
      if (prefs.lastTrackId != null) {
        lastTrack =
            catalog.where((t) => t.id == prefs.lastTrackId).firstOrNull;
      }

      final queue = lastTrack != null
          ? catalog.where((t) => t.category == lastTrack!.category).toList()
          : <AudioTrack>[];
      final qIdx = lastTrack != null ? queue.indexOf(lastTrack) : -1;

      state = state.copyWith(
        volume: prefs.defaultVolume,
        shuffle: prefs.shuffleEnabled,
        repeatMode: prefs.repeatMode,
        currentTrack: lastTrack,
        queue: queue,
        queueIndex: qIdx,
        position: Duration(seconds: prefs.lastPositionSeconds),
        duration: lastTrack != null
            ? Duration(seconds: lastTrack.durationSeconds)
            : Duration.zero,
        status: AudioPlaybackStatus.idle,
        clearError: true,
      );
      await _backend.setVolume(prefs.defaultVolume);
    } catch (_) {
      // Never crash startup on preference read error.
    }
  }

  Future<void> playTrack(
    AudioTrack track, {
    List<AudioTrack>? queue,
    Duration startPosition = Duration.zero,
  }) async {
    _userActed = true;
    if (track.availability == AudioAvailability.offlinePending) {
      state = state.copyWith(
        status: AudioPlaybackStatus.error,
        errorMessage:
            '"${track.title}" (${track.artistOrReciter}) is offline-pending: '
            'place your authorized file at ~/Documents/lifeos_audio/${track.assetPath?.replaceFirst("assets/audio/", "") ?? ""} '
            'and update manifest.json.',
      );
      return;
    }
    if (!track.hasPlayableSource) {
      state = state.copyWith(
        status: AudioPlaybackStatus.error,
        errorMessage: 'No local audio file is linked for "${track.title}".',
      );
      return;
    }

    final catalog = ref.read(audioCatalogProvider);
    final effectiveQueue = (queue != null && queue.isNotEmpty)
        ? List<AudioTrack>.from(queue)
        : catalog.where((t) => t.category == track.category).toList();
    final idx = effectiveQueue.indexWhere((t) => t.id == track.id);
    if (idx < 0) {
      effectiveQueue.insert(0, track);
    }
    final resolvedIndex = idx < 0 ? 0 : idx;

    state = state.copyWith(
      status: AudioPlaybackStatus.loading,
      currentTrack: track,
      queue: effectiveQueue,
      queueIndex: resolvedIndex,
      position: startPosition,
      duration: Duration(seconds: track.durationSeconds),
      clearError: true,
    );

    try {
      final shouldLoop =
          track.isLoopingAmbience || state.repeatMode == AudioRepeatMode.one;
      await _backend.loadAndPlay(
        track,
        startPosition: startPosition,
        volume: state.volume,
        loop: shouldLoop,
      );
      _hasLoadedIntoBackend = true;

      if (state.status != AudioPlaybackStatus.error) {
        state = state.copyWith(status: AudioPlaybackStatus.playing);
      }

      await _repo.recordPlay(track: track, nowUtc: _now());
      await _repo.savePreferences(
        lastTrackId: track.id,
        lastPositionSeconds: startPosition.inSeconds,
        preferredCategory: track.category,
        nowUtc: _now(),
      );
      _startPositionPersistence();
    } catch (e) {
      state = state.copyWith(
        status: AudioPlaybackStatus.error,
        errorMessage: 'Unable to play "${track.title}": $e',
      );
    }
  }

  Future<void> togglePlayPause() async {
    final track = state.currentTrack;
    if (track == null) {
      final catalog = ref.read(audioCatalogProvider);
      if (catalog.isNotEmpty) {
        await playTrack(catalog.first);
      }
      return;
    }

    if (state.status == AudioPlaybackStatus.playing) {
      await _backend.pause();
      state = state.copyWith(status: AudioPlaybackStatus.paused);
      await _persistPositionNow();
    } else {
      if (!_hasLoadedIntoBackend || state.status == AudioPlaybackStatus.idle) {
        await playTrack(
          track,
          queue: state.queue.isNotEmpty ? state.queue : null,
          startPosition: state.position,
        );
      } else {
        await _backend.resume();
        state = state.copyWith(
          status: AudioPlaybackStatus.playing,
          clearError: true,
        );
      }
    }
  }

  Future<void> playCategoryQuick(AudioCategory category) async {
    final catalog = ref.read(audioCatalogProvider);
    final playable = catalog
        .where((t) => t.category == category && t.hasPlayableSource)
        .toList(growable: false);
    if (playable.isEmpty) {
      state = state.copyWith(
        errorMessage:
            'No bundled offline ${category.label} recordings available yet. '
            'Check docs/AUDIO_LICENSES.md for licensing status and local import steps.',
      );
      return;
    }
    await playTrack(playable.first, queue: playable);
  }

  Future<void> next() async {
    final q = state.queue;
    if (q.isEmpty) return;

    int nextIdx;
    if (state.shuffle && q.length > 1) {
      do {
        nextIdx = _rng.nextInt(q.length);
      } while (nextIdx == state.queueIndex);
    } else {
      nextIdx = state.queueIndex + 1;
      if (nextIdx >= q.length) {
        if (state.repeatMode == AudioRepeatMode.all) {
          nextIdx = 0;
        } else {
          await stop();
          return;
        }
      }
    }
    await playTrack(q[nextIdx], queue: q);
  }

  Future<void> previous() async {
    final q = state.queue;
    if (q.isEmpty) return;
    if (state.position.inSeconds > 4) {
      await seek(Duration.zero);
      return;
    }
    final prevIdx = state.queueIndex <= 0 ? q.length - 1 : state.queueIndex - 1;
    await playTrack(q[prevIdx], queue: q);
  }

  Future<void> seek(Duration position) async {
    final clampedMs =
        position.inMilliseconds.clamp(0, state.duration.inMilliseconds > 0 ? state.duration.inMilliseconds : 1 << 30);
    final target = Duration(milliseconds: clampedMs);
    await _backend.seek(target);
    state = state.copyWith(position: target);
    await _persistPositionNow();
  }

  Future<void> setVolume(double volume) async {
    final clamped = volume.clamp(0.0, 1.0);
    state = state.copyWith(volume: clamped);
    await _backend.setVolume(clamped);
    await _repo.savePreferences(defaultVolume: clamped, nowUtc: _now());
  }

  Future<void> toggleShuffle() async {
    final nextVal = !state.shuffle;
    state = state.copyWith(shuffle: nextVal);
    await _repo.savePreferences(shuffleEnabled: nextVal, nowUtc: _now());
  }

  Future<void> cycleRepeatMode() async {
    final nextMode = state.repeatMode.next;
    state = state.copyWith(repeatMode: nextMode);
    await _repo.savePreferences(repeatMode: nextMode, nowUtc: _now());
  }

  void setSleepTimer(int minutes) {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    if (minutes <= 0) {
      state = state.copyWith(clearSleepTimer: true);
      _repo.savePreferences(sleepTimerMinutes: 0, nowUtc: _now());
      return;
    }
    final endsAt = DateTime.now().add(Duration(minutes: minutes));
    state = state.copyWith(sleepTimerEndsAt: endsAt);
    _repo.savePreferences(sleepTimerMinutes: minutes, nowUtc: _now());
    _sleepTimer = Timer(Duration(minutes: minutes), () async {
      state = state.copyWith(clearSleepTimer: true);
      if (state.isPlaying) {
        await togglePlayPause();
      }
    });
  }

  void addToQueue(AudioTrack track) {
    if (state.queue.any((t) => t.id == track.id)) return;
    final updated = [...state.queue, track];
    state = state.copyWith(queue: updated);
  }

  void removeFromQueue(String trackId) {
    final updated = state.queue.where((t) => t.id != trackId).toList();
    final idx = state.currentTrack == null
        ? -1
        : updated.indexWhere((t) => t.id == state.currentTrack!.id);
    state = state.copyWith(queue: updated, queueIndex: idx);
  }

  Future<void> stop() async {
    _persistPosTimer?.cancel();
    await _backend.stop();
    _hasLoadedIntoBackend = false;
    state = state.copyWith(
      status: AudioPlaybackStatus.idle,
      position: Duration.zero,
    );
    await _repo.savePreferences(lastPositionSeconds: 0, nowUtc: _now());
  }

  void dismissError() => state = state.copyWith(clearError: true);

  Future<void> _onTrackCompleted() async {
    final track = state.currentTrack;
    if (track == null) return;
    if (state.repeatMode == AudioRepeatMode.one || track.isLoopingAmbience) {
      await playTrack(track, queue: state.queue);
      return;
    }
    final prefs = await _repo.loadPreferences();
    if (!prefs.autoplay) {
      state = state.copyWith(
        status: AudioPlaybackStatus.paused,
        position: Duration.zero,
      );
      return;
    }
    await next();
  }

  void _startPositionPersistence() {
    _persistPosTimer?.cancel();
    _persistPosTimer = Timer.periodic(
      const Duration(seconds: 8),
      (_) => _persistPositionNow(),
    );
  }

  Future<void> _persistPositionNow() async {
    if (state.currentTrack == null) return;
    await _repo.savePreferences(
      lastTrackId: state.currentTrack!.id,
      lastPositionSeconds: state.position.inSeconds,
      nowUtc: _now(),
    );
  }
}

final ambientAudioControllerProvider =
    NotifierProvider<AmbientAudioController, AudioPlayerState>(
  AmbientAudioController.new,
);
