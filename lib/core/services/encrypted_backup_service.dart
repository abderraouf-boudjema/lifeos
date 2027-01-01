import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:archive/archive.dart' hide Sha256;
import 'package:cryptography/cryptography.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/app_database.dart';
import '../database/database_provider.dart';
import '../utils/id_generator.dart';
import 'backup_service.dart';
import 'core_providers.dart';

class EncryptedBackupException implements Exception {
  const EncryptedBackupException(this.message);

  final String message;

  @override
  String toString() => message;
}

class EncryptedBackupPackage {
  const EncryptedBackupPackage({
    required this.encryptedJson,
    required this.sha256Hex,
    required this.sizeBytes,
    required this.summary,
  });

  final String encryptedJson;
  final String sha256Hex;
  final int sizeBytes;
  final BackupSummary summary;
}

class DecryptedBackupPreview {
  const DecryptedBackupPreview({
    required this.innerJson,
    required this.schemaVersion,
    required this.exportedAt,
    required this.totalRows,
    required this.tableCounts,
    required this.sha256Hex,
  });

  final String innerJson;
  final int schemaVersion;
  final DateTime exportedAt;
  final int totalRows;
  final Map<String, int> tableCounts;
  final String sha256Hex;
}

/// Reviewed AES-256-GCM + PBKDF2-HMAC-SHA256 encrypted backup service.
///
/// Explicitly documents excluded ephemeral data (caches, rebuildable
/// thumbnails, auth tokens/secrets, OS temp files).
class EncryptedBackupService {
  EncryptedBackupService(this._db, this._backupService);

  final AppDatabase _db;
  final BackupService _backupService;

  static const String encryptedFormatId = 'lifeos-encrypted-backup';
  static const int encryptedFormatVersion = 1;
  static const int pbkdf2Iterations = 120000;

  static const List<String> includedContents = <String>[
    'All normalized SQLite tables (goals, tasks, projects, study, knowledge, library, spiritual, personal)',
    'Obsidian-style Academic Notes & Wikilinks',
    'Study Garden trees, Growth Events, XP Ledger & Achievements',
    'Knowledge World, Constellation relations & Study Space items',
    'Quick Capture Inbox & Dashboard layouts',
    'User preferences & settings stored in SQLite',
  ];

  static const List<String> excludedContents = <String>[
    'Temporary caches & HTTP response caches',
    'Rebuildable thumbnails & rendered previews',
    'GitHub tokens, encryption passphrases & authentication secrets',
    'Operating-system & window-manager state files',
  ];

  final _aesGcm = AesGcm.with256bits();
  final _pbkdf2 = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: pbkdf2Iterations,
    bits: 256,
  );
  final _sha256 = Sha256();

  List<int> _randomBytes(int length) {
    final rng = Random.secure();
    return List<int>.generate(length, (_) => rng.nextInt(256));
  }

  String _bytesToHex(List<int> bytes) {
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  Future<EncryptedBackupPackage> createEncryptedBackup({
    required String passphrase,
    required DateTime nowUtc,
  }) async {
    if (passphrase.trim().length < 8) {
      throw const EncryptedBackupException(
        'Encryption passphrase must be at least 8 characters.',
      );
    }

    final exported = await _backupService.exportBackup(nowUtc: nowUtc);
    final plaintextBytes = utf8.encode(exported.json);
    final compressedBytes = const GZipEncoder().encode(plaintextBytes);
    final digest = await _sha256.hash(plaintextBytes);
    final shaHex = _bytesToHex(digest.bytes);

    final salt = _randomBytes(16);
    final nonce = _randomBytes(12);
    final secretKey = await _pbkdf2.deriveKey(
      secretKey: SecretKey(utf8.encode(passphrase)),
      nonce: salt,
    );

    final secretBox = await _aesGcm.encrypt(
      compressedBytes,
      secretKey: secretKey,
      nonce: nonce,
    );

    final envelope = <String, Object?>{
      'format': encryptedFormatId,
      'version': encryptedFormatVersion,
      'kdf': 'pbkdf2-hmac-sha256',
      'iterations': pbkdf2Iterations,
      'cipher': 'aes-256-gcm',
      'salt': base64Encode(salt),
      'nonce': base64Encode(secretBox.nonce),
      'mac': base64Encode(secretBox.mac.bytes),
      'ciphertext': base64Encode(secretBox.cipherText),
      'plaintextSha256': shaHex,
      'schemaVersion': exported.summary.schemaVersion,
      'createdAt': nowUtc.toUtc().toIso8601String(),
    };

    final encoded = const JsonEncoder.withIndent('  ').convert(envelope);
    return EncryptedBackupPackage(
      encryptedJson: encoded,
      sha256Hex: shaHex,
      sizeBytes: utf8.encode(encoded).length,
      summary: exported.summary,
    );
  }

  Future<DecryptedBackupPreview> decryptAndVerify({
    required String encryptedJson,
    required String passphrase,
  }) async {
    final Object? decoded;
    try {
      decoded = jsonDecode(encryptedJson);
    } on FormatException catch (e) {
      throw EncryptedBackupException('Invalid backup file: ${e.message}');
    }

    if (decoded is! Map<String, Object?>) {
      throw const EncryptedBackupException('Backup root must be a JSON object.');
    }
    if (decoded['format'] != encryptedFormatId) {
      throw const EncryptedBackupException(
        'Unrecognized file format. Expected an encrypted LifeOS backup.',
      );
    }

    final iterations = (decoded['iterations'] as int?) ?? pbkdf2Iterations;
    final salt = base64Decode(decoded['salt'] as String);
    final nonce = base64Decode(decoded['nonce'] as String);
    final macBytes = base64Decode(decoded['mac'] as String);
    final cipherText = base64Decode(decoded['ciphertext'] as String);
    final expectedSha = decoded['plaintextSha256'] as String?;

    final kdf = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: iterations,
      bits: 256,
    );
    final secretKey = await kdf.deriveKey(
      secretKey: SecretKey(utf8.encode(passphrase)),
      nonce: salt,
    );

    final List<int> compressed;
    try {
      compressed = await _aesGcm.decrypt(
        SecretBox(cipherText, nonce: nonce, mac: Mac(macBytes)),
        secretKey: secretKey,
      );
    } catch (_) {
      throw const EncryptedBackupException(
        'Decryption failed. Incorrect passphrase or corrupted backup file.',
      );
    }

    final plaintextBytes = const GZipDecoder().decodeBytes(compressed);
    final digest = await _sha256.hash(plaintextBytes);
    final actualSha = _bytesToHex(digest.bytes);
    if (expectedSha != null && expectedSha != actualSha) {
      throw const EncryptedBackupException(
        'Integrity check failed: SHA-256 checksum mismatch.',
      );
    }

    final innerJson = utf8.decode(plaintextBytes);
    final innerDecoded = jsonDecode(innerJson) as Map<String, Object?>;
    final tables = innerDecoded['tables'] as Map<String, Object?>;
    final counts = <String, int>{};
    var totalRows = 0;
    for (final entry in tables.entries) {
      final list = entry.value as List<Object?>;
      counts[entry.key] = list.length;
      totalRows += list.length;
    }

    return DecryptedBackupPreview(
      innerJson: innerJson,
      schemaVersion: innerDecoded['schemaVersion'] as int,
      exportedAt: DateTime.parse(innerDecoded['exportedAt'] as String),
      totalRows: totalRows,
      tableCounts: counts,
      sha256Hex: actualSha,
    );
  }

  /// Restores an encrypted backup safely:
  /// 1. Decrypts & verifies integrity first.
  /// 2. Creates a pre-restore safety backup of the current database.
  /// 3. Restores atomically inside a transaction.
  Future<({BackupSummary restored, String? safetyBackupJson})>
  restoreEncryptedSafely({
    required String encryptedJson,
    required String passphrase,
    required DateTime nowUtc,
    String? safetyBackupFilePath,
  }) async {
    final preview = await decryptAndVerify(
      encryptedJson: encryptedJson,
      passphrase: passphrase,
    );

    final safety = await _backupService.exportBackup(nowUtc: nowUtc);
    if (safetyBackupFilePath != null && safetyBackupFilePath.isNotEmpty) {
      final file = File(safetyBackupFilePath);
      await file.parent.create(recursive: true);
      await file.writeAsString(safety.json);
    }

    final summary = await _backupService.restoreBackup(preview.innerJson);
    return (restored: summary, safetyBackupJson: safety.json);
  }

  Future<void> recordBackupHistory({
    required String destination,
    String? repository,
    required String fileName,
    required int sizeBytes,
    required String checksumSha256,
    required bool isEncrypted,
    required String status,
    String? errorMessage,
    required DateTime nowUtc,
  }) async {
    await _db.into(_db.backupRecords).insert(
          BackupRecordsCompanion.insert(
            id: const UuidV4Generator().nextId(),
            destination: destination,
            repository: Value(repository),
            fileName: fileName,
            sizeBytes: Value(sizeBytes),
            checksumSha256: Value(checksumSha256),
            isEncrypted: Value(isEncrypted),
            status: Value(status),
            errorMessage: Value(errorMessage),
            createdAtUtc: nowUtc.toUtc(),
            createdAt: nowUtc.toUtc(),
            updatedAt: nowUtc.toUtc(),
          ),
        );
  }
}

final encryptedBackupServiceProvider = Provider<EncryptedBackupService>((ref) {
  return EncryptedBackupService(
    ref.watch(appDatabaseProvider),
    ref.watch(backupServiceProvider),
  );
});

final backupHistoryStreamProvider = StreamProvider<List<BackupRecordRow>>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return (db.select(db.backupRecords)
        ..where((t) => t.deletedAt.isNull())
        ..orderBy([(t) => OrderingTerm.desc(t.createdAtUtc)]))
      .watch();
});
