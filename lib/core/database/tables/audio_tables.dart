import 'package:drift/drift.dart';

import 'table_mixins.dart';

/// Persisted favorite track IDs for the global Ambient Audio library.
/// Never stores audio binary blobs inside SQLite.
@DataClassName('AudioFavoriteRow')
@TableIndex(name: 'idx_audio_favorites_track_id', columns: {#trackId})
@TableIndex(name: 'idx_audio_favorites_deleted_at', columns: {#deletedAt})
class AudioFavorites extends Table with SyncableTable {
  TextColumn get trackId => text()();
}

/// Chronological playback history for recently played & statistics.
@DataClassName('AudioPlaybackHistoryRow')
@TableIndex(name: 'idx_audio_history_played_at', columns: {#playedAt})
@TableIndex(name: 'idx_audio_history_track_id', columns: {#trackId})
@TableIndex(name: 'idx_audio_history_deleted_at', columns: {#deletedAt})
class AudioPlaybackHistory extends Table with SyncableTable {
  TextColumn get trackId => text()();
  TextColumn get title => text().withLength(min: 1, max: 200)();
  TextColumn get artistOrReciter => text().withDefault(const Constant(''))();

  /// `lofi`, `quran`, `nature`.
  TextColumn get category => text().withDefault(const Constant('nature'))();
  DateTimeColumn get playedAt => dateTime()();
  IntColumn get durationListenedSeconds =>
      integer().withDefault(const Constant(0))();
}

/// Single-row persistent global Ambient Audio preferences & restore pointer.
@DataClassName('AudioPreferenceRow')
@TableIndex(name: 'idx_audio_preferences_deleted_at', columns: {#deletedAt})
class AudioPreferences extends Table with SyncableTable {
  RealColumn get defaultVolume => real().withDefault(const Constant(0.7))();
  BoolColumn get autoplay => boolean().withDefault(const Constant(true))();
  BoolColumn get shuffleEnabled => boolean().withDefault(const Constant(false))();

  /// `off`, `one`, `all`.
  TextColumn get repeatMode => text().withDefault(const Constant('all'))();

  /// `lofi`, `quran`, `nature`.
  TextColumn get preferredCategory =>
      text().withDefault(const Constant('nature'))();
  TextColumn get lastTrackId => text().nullable()();
  IntColumn get lastPositionSeconds =>
      integer().withDefault(const Constant(0))();
  IntColumn get sleepTimerMinutes => integer().withDefault(const Constant(0))();
}
