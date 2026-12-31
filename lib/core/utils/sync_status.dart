/// Sync state reserved for future cloud synchronization (Phase 6).
///
/// Version 1 operates entirely offline and stores rows as [localOnly].
enum SyncStatus {
  localOnly('local_only'),
  pendingSync('pending_sync'),
  synced('synced'),
  conflict('conflict');

  const SyncStatus(this.dbValue);

  final String dbValue;

  static SyncStatus fromDbValue(String value) {
    return SyncStatus.values.firstWhere(
      (status) => status.dbValue == value,
      orElse: () => SyncStatus.localOnly,
    );
  }
}
