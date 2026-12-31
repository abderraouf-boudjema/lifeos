import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/utils/id_generator.dart';
import '../domain/audio_models.dart';

/// Persistent offline-first Drift repository for Ambient Audio metadata,
/// favorites, playback history, and preferences.
///
/// Audio binaries are NEVER stored in SQLite.
class DriftAmbientAudioRepository {
  DriftAmbientAudioRepository(this._db, this._ids);

  static const String preferencesSingletonId = 'audio_preferences_default';

  final AppDatabase _db;
  final IdGenerator _ids;

  Stream<Set<String>> watchFavoriteTrackIds() {
    final query = _db.select(_db.audioFavorites)
      ..where((t) => t.deletedAt.isNull());
    return query.watch().map((rows) => {for (final r in rows) r.trackId});
  }

  Future<bool> toggleFavorite({
    required String trackId,
    required DateTime nowUtc,
  }) async {
    final utcNow = nowUtc.toUtc();
    return _db.transaction(() async {
      final existing = await (_db.select(_db.audioFavorites)
            ..where((t) => t.trackId.equals(trackId)))
          .getSingleOrNull();
      if (existing == null) {
        await _db.into(_db.audioFavorites).insert(
              AudioFavoritesCompanion.insert(
                id: _ids.nextId(),
                trackId: trackId,
                createdAt: utcNow,
                updatedAt: utcNow,
              ),
            );
        return true;
      }
      if (existing.deletedAt == null) {
        await (_db.update(_db.audioFavorites)
              ..where((t) => t.id.equals(existing.id)))
            .write(
          AudioFavoritesCompanion(
            deletedAt: Value(utcNow),
            updatedAt: Value(utcNow),
          ),
        );
        return false;
      }
      await (_db.update(_db.audioFavorites)
            ..where((t) => t.id.equals(existing.id)))
          .write(
        AudioFavoritesCompanion(
          deletedAt: const Value(null),
          updatedAt: Value(utcNow),
        ),
      );
      return true;
    });
  }

  Stream<List<AudioHistoryItem>> watchHistory({int limit = 40}) {
    final query = _db.select(_db.audioPlaybackHistory)
      ..where((t) => t.deletedAt.isNull())
      ..orderBy([(t) => OrderingTerm.desc(t.playedAt)])
      ..limit(limit);
    return query.watch().map(
          (rows) => rows
              .map(
                (r) => AudioHistoryItem(
                  id: r.id,
                  trackId: r.trackId,
                  title: r.title,
                  artistOrReciter: r.artistOrReciter,
                  category: AudioCategory.fromDbValue(r.category),
                  playedAt: r.playedAt,
                  durationListenedSeconds: r.durationListenedSeconds,
                ),
              )
              .toList(growable: false),
        );
  }

  Future<void> recordPlay({
    required AudioTrack track,
    int durationListenedSeconds = 0,
    required DateTime nowUtc,
  }) async {
    final utcNow = nowUtc.toUtc();
    await _db.into(_db.audioPlaybackHistory).insert(
          AudioPlaybackHistoryCompanion.insert(
            id: _ids.nextId(),
            trackId: track.id,
            title: track.title,
            artistOrReciter: Value(track.artistOrReciter),
            category: Value(track.category.dbValue),
            playedAt: utcNow,
            durationListenedSeconds: Value(
              durationListenedSeconds < 0 ? 0 : durationListenedSeconds,
            ),
            createdAt: utcNow,
            updatedAt: utcNow,
          ),
        );
  }

  Future<void> clearHistory({required DateTime nowUtc}) async {
    final utcNow = nowUtc.toUtc();
    await (_db.update(_db.audioPlaybackHistory)
          ..where((t) => t.deletedAt.isNull()))
        .write(
      AudioPlaybackHistoryCompanion(
        deletedAt: Value(utcNow),
        updatedAt: Value(utcNow),
      ),
    );
  }

  Stream<AudioPreferencesItem> watchPreferences() {
    final query = _db.select(_db.audioPreferences)
      ..where(
        (t) => t.id.equals(preferencesSingletonId) & t.deletedAt.isNull(),
      );
    return query.watchSingleOrNull().map(
          (row) => row == null
              ? const AudioPreferencesItem(id: preferencesSingletonId)
              : _mapPrefs(row),
        );
  }

  Future<AudioPreferencesItem> loadPreferences() async {
    final row = await (_db.select(_db.audioPreferences)
          ..where(
            (t) => t.id.equals(preferencesSingletonId) & t.deletedAt.isNull(),
          ))
        .getSingleOrNull();
    return row == null
        ? const AudioPreferencesItem(id: preferencesSingletonId)
        : _mapPrefs(row);
  }

  Future<AudioPreferencesItem> savePreferences({
    double? defaultVolume,
    bool? autoplay,
    bool? shuffleEnabled,
    AudioRepeatMode? repeatMode,
    AudioCategory? preferredCategory,
    String? lastTrackId,
    bool clearLastTrack = false,
    int? lastPositionSeconds,
    int? sleepTimerMinutes,
    required DateTime nowUtc,
  }) async {
    final utcNow = nowUtc.toUtc();
    return _db.transaction(() async {
      final existing = await (_db.select(_db.audioPreferences)
            ..where((t) => t.id.equals(preferencesSingletonId)))
          .getSingleOrNull();
      final base = existing == null
          ? const AudioPreferencesItem(id: preferencesSingletonId)
          : _mapPrefs(existing);
      final next = base.copyWith(
        defaultVolume: defaultVolume?.clamp(0.0, 1.0),
        autoplay: autoplay,
        shuffleEnabled: shuffleEnabled,
        repeatMode: repeatMode,
        preferredCategory: preferredCategory,
        lastTrackId: lastTrackId,
        clearLastTrack: clearLastTrack,
        lastPositionSeconds: lastPositionSeconds != null && lastPositionSeconds < 0
            ? 0
            : lastPositionSeconds,
        sleepTimerMinutes: sleepTimerMinutes != null && sleepTimerMinutes < 0
            ? 0
            : sleepTimerMinutes,
      );

      if (existing == null) {
        await _db.into(_db.audioPreferences).insert(
              AudioPreferencesCompanion.insert(
                id: preferencesSingletonId,
                defaultVolume: Value(next.defaultVolume),
                autoplay: Value(next.autoplay),
                shuffleEnabled: Value(next.shuffleEnabled),
                repeatMode: Value(next.repeatMode.dbValue),
                preferredCategory: Value(next.preferredCategory.dbValue),
                lastTrackId: Value(next.lastTrackId),
                lastPositionSeconds: Value(next.lastPositionSeconds),
                sleepTimerMinutes: Value(next.sleepTimerMinutes),
                createdAt: utcNow,
                updatedAt: utcNow,
              ),
            );
      } else {
        await (_db.update(_db.audioPreferences)
              ..where((t) => t.id.equals(preferencesSingletonId)))
            .write(
          AudioPreferencesCompanion(
            defaultVolume: Value(next.defaultVolume),
            autoplay: Value(next.autoplay),
            shuffleEnabled: Value(next.shuffleEnabled),
            repeatMode: Value(next.repeatMode.dbValue),
            preferredCategory: Value(next.preferredCategory.dbValue),
            lastTrackId: Value(next.lastTrackId),
            lastPositionSeconds: Value(next.lastPositionSeconds),
            sleepTimerMinutes: Value(next.sleepTimerMinutes),
            deletedAt: const Value(null),
            updatedAt: Value(utcNow),
          ),
        );
      }
      return next;
    });
  }

  AudioPreferencesItem _mapPrefs(AudioPreferenceRow r) => AudioPreferencesItem(
        id: r.id,
        defaultVolume: r.defaultVolume,
        autoplay: r.autoplay,
        shuffleEnabled: r.shuffleEnabled,
        repeatMode: AudioRepeatMode.fromDbValue(r.repeatMode),
        preferredCategory: AudioCategory.fromDbValue(r.preferredCategory),
        lastTrackId: r.lastTrackId,
        lastPositionSeconds: r.lastPositionSeconds,
        sleepTimerMinutes: r.sleepTimerMinutes,
      );
}
