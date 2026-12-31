import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeos/core/database/app_database.dart';
import 'package:lifeos/core/database/database_provider.dart';
import 'package:lifeos/core/services/core_providers.dart';
import 'package:lifeos/core/utils/clock.dart';
import 'package:lifeos/features/ambient_audio/data/ambient_audio_controller.dart';
import 'package:lifeos/features/ambient_audio/domain/audio_catalog.dart';
import 'package:lifeos/features/ambient_audio/domain/audio_models.dart';
import 'package:lifeos/features/ambient_audio/domain/audio_playback_backend.dart';
import 'package:lifeos/features/study_center/data/study_center_providers.dart';
import 'package:lifeos/features/study_center/domain/study_models.dart';

class _FixedClock implements Clock {
  const _FixedClock(this._now);

  final DateTime _now;

  @override
  DateTime nowUtc() => _now;
}

class _FakeBackend implements AudioPlaybackBackend {
  final _posCtrl = StreamController<Duration>.broadcast();
  final _durCtrl = StreamController<Duration>.broadcast();
  final _doneCtrl = StreamController<void>.broadcast();
  final _errCtrl = StreamController<String>.broadcast();

  AudioTrack? lastLoaded;
  bool paused = false;
  double lastVolume = 0.7;
  Duration lastSeek = Duration.zero;
  int stopCount = 0;

  @override
  bool get isSupported => true;

  @override
  String get backendName => 'fake';

  @override
  String? get statusNote => 'fake test backend';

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
    lastLoaded = track;
    lastVolume = volume;
    lastSeek = startPosition;
    paused = false;
    _durCtrl.add(Duration(seconds: track.durationSeconds));
    _posCtrl.add(startPosition);
  }

  @override
  Future<void> pause() async => paused = true;

  @override
  Future<void> resume() async => paused = false;

  @override
  Future<void> seek(Duration position) async {
    lastSeek = position;
    _posCtrl.add(position);
  }

  @override
  Future<void> setVolume(double volume) async => lastVolume = volume;

  @override
  Future<void> stop() async {
    stopCount++;
    _posCtrl.add(Duration.zero);
  }

  void simulateEof() => _doneCtrl.add(null);

  @override
  void dispose() {
    _posCtrl.close();
    _durCtrl.close();
    _doneCtrl.close();
    _errCtrl.close();
  }
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final now = DateTime.utc(2026, 12, 31, 7, 30);

  test('manifest and catalog match; all 26 CC0 bundled audio files exist on disk',
      () {
    expect(BundledAudioCatalog.tracks, hasLength(29));

    // Check manifest JSON validity and ID parity.
    final manifestJson =
        jsonDecode(File('assets/audio/manifest.json').readAsStringSync())
            as Map<String, Object?>;
    final manifestTracks =
        (manifestJson['tracks'] as List).cast<Map<String, Object?>>();
    expect(manifestTracks.length, BundledAudioCatalog.tracks.length);

    final bundled = BundledAudioCatalog.tracks
        .where((t) => t.category != AudioCategory.quran)
        .toList();
    expect(bundled, hasLength(26));
    for (final t in bundled) {
      expect(t.availability, AudioAvailability.bundled);
      expect(t.hasPlayableSource, isTrue);
      expect(t.assetPath, isNotNull);
      expect(
        File(t.assetPath!).existsSync(),
        isTrue,
        reason: 'Missing bundled audio asset: ${t.assetPath}',
      );
      expect(t.durationSeconds, greaterThan(0));
      expect(t.licenseLabel, contains('CC0'));
    }

    // Quran entries are offline-pending in the MIT open-source repository.
    final quran = BundledAudioCatalog.tracks
        .where((t) => t.category == AudioCategory.quran)
        .toList();
    expect(quran, hasLength(3));
    expect(
      quran.map((t) => t.surahNumber).toSet(),
      equals(<int>{28, 23, 15}),
    );
    for (final q in quran) {
      expect(q.artistOrReciter, 'Yasser Al-Dosari');
      expect(q.arabicTitle, isNotNull);
      expect(q.availability, AudioAvailability.offlinePending);
    }

    // Verify docs/AUDIO_LICENSES.md exists.
    expect(File('docs/AUDIO_LICENSES.md').existsSync(), isTrue);
  });

  test('shared controller handles play, pause, next, prev, seek, volume, favorites & history',
      () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final backend = _FakeBackend();

    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(_FixedClock(now)),
        audioPlaybackBackendProvider.overrideWithValue(backend),
      ],
    );
    addTearDown(container.dispose);

    final ctrl = container.read(ambientAudioControllerProvider.notifier);
    final lofiTracks = BundledAudioCatalog.tracks
        .where((t) => t.category == AudioCategory.lofi)
        .toList();

    // Play first Lo-fi track
    await ctrl.playTrack(lofiTracks.first, queue: lofiTracks);
    expect(container.read(ambientAudioControllerProvider).isPlaying, isTrue);
    expect(backend.lastLoaded!.id, lofiTracks.first.id);

    // Pause & resume
    await ctrl.togglePlayPause();
    expect(container.read(ambientAudioControllerProvider).status,
        AudioPlaybackStatus.paused);
    expect(backend.paused, isTrue);

    await ctrl.togglePlayPause();
    expect(container.read(ambientAudioControllerProvider).isPlaying, isTrue);
    expect(backend.paused, isFalse);

    // Seek & volume
    await ctrl.seek(const Duration(seconds: 42));
    expect(backend.lastSeek, const Duration(seconds: 42));
    await ctrl.setVolume(0.35);
    expect(backend.lastVolume, closeTo(0.35, 0.001));

    // Next & previous
    await ctrl.next();
    expect(container.read(ambientAudioControllerProvider).currentTrack!.id,
        lofiTracks[1].id);
    await ctrl.previous();
    expect(container.read(ambientAudioControllerProvider).currentTrack!.id,
        lofiTracks[0].id);

    // Toggle favorite
    final repo = container.read(ambientAudioRepositoryProvider);
    final fav1 = await repo.toggleFavorite(trackId: lofiTracks[0].id, nowUtc: now);
    expect(fav1, isTrue);
    expect(await repo.watchFavoriteTrackIds().first, contains(lofiTracks[0].id));
    final fav2 = await repo.toggleFavorite(trackId: lofiTracks[0].id, nowUtc: now);
    expect(fav2, isFalse);

    // History persisted
    final history = await repo.watchHistory().first;
    expect(history, isNotEmpty);

    // Independent of Study Timer: starting & finishing study session does NOT stop audio!
    final timerCtrl = container.read(studyTimerControllerProvider.notifier);
    await timerCtrl.start(mode: StudyTimerMode.free, subjectName: 'Maths');
    await timerCtrl.pause();
    await timerCtrl.finish();
    expect(container.read(ambientAudioControllerProvider).isPlaying, isTrue);
    expect(backend.stopCount, 0);
  });

  test('controller restores last played track, position & prefs across restarts',
      () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final b1 = _FakeBackend();
    final track = BundledAudioCatalog.tracks.first;

    final c1 = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(_FixedClock(now)),
        audioPlaybackBackendProvider.overrideWithValue(b1),
      ],
    );
    final ctrl1 = c1.read(ambientAudioControllerProvider.notifier);
    await ctrl1.playTrack(track);
    await ctrl1.setVolume(0.45);
    await ctrl1.seek(const Duration(seconds: 30));
    await ctrl1.toggleShuffle();
    c1.dispose();

    // Reopen fresh container simulating app restart
    final b2 = _FakeBackend();
    final c2 = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(_FixedClock(now)),
        audioPlaybackBackendProvider.overrideWithValue(b2),
      ],
    );
    addTearDown(c2.dispose);
    await c2.read(ambientAudioControllerProvider.notifier).restoreState();

    final restored = c2.read(ambientAudioControllerProvider);
    expect(restored.currentTrack?.id, track.id);
    expect(restored.position, const Duration(seconds: 30));
    expect(restored.volume, closeTo(0.45, 0.001));
    expect(restored.shuffle, isTrue);
    expect(restored.status, AudioPlaybackStatus.idle);
  });

  test('gracefully reports error on missing source without crashing', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(_FixedClock(now)),
        audioPlaybackBackendProvider.overrideWithValue(StubAudioBackend()),
      ],
    );
    addTearDown(container.dispose);

    const missing = AudioTrack(
      id: 'missing-1',
      title: 'Missing Track',
      artistOrReciter: 'Unknown',
      category: AudioCategory.quran,
      durationSeconds: 100,
      licenseLabel: 'Unverified',
      sourceAttribution: 'None',
    );
    await container.read(ambientAudioControllerProvider.notifier).playTrack(missing);
    final s = container.read(ambientAudioControllerProvider);
    expect(s.status, AudioPlaybackStatus.error);
    expect(s.errorMessage, isNotNull);
  });
}
