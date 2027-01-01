import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/database/database_provider.dart';
import '../../../core/services/core_providers.dart';
import '../../../core/services/encrypted_backup_service.dart';
import '../../../core/services/github_backup_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/lifeos_widgets.dart';

class BackupCenterSection extends ConsumerStatefulWidget {
  const BackupCenterSection({super.key});

  @override
  ConsumerState<BackupCenterSection> createState() =>
      _BackupCenterSectionState();
}

class _BackupCenterSectionState extends ConsumerState<BackupCenterSection> {
  final _passphraseController = TextEditingController();
  final _githubTokenController = TextEditingController();

  List<GitHubRepoInfo> _repos = const [];
  String? _selectedRepo;
  List<GitHubRemoteBackupFile> _remoteBackups = const [];
  bool _busy = false;
  String? _status;
  bool _isError = false;

  @override
  void dispose() {
    _passphraseController.dispose();
    _githubTokenController.dispose();
    super.dispose();
  }

  void _setStatus(String message, {bool error = false}) {
    if (!mounted) return;
    setState(() {
      _status = message;
      _isError = error;
    });
  }

  Future<String> _localBackupDir() async {
    if (kIsWeb) return '';
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/LifeOS_Backups');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir.path;
  }

  Future<void> _createLocalEncryptedBackup() async {
    final pass = _passphraseController.text;
    setState(() => _busy = true);
    try {
      final now = ref.read(clockProvider).nowUtc();
      final enc = ref.read(encryptedBackupServiceProvider);
      final pkg = await enc.createEncryptedBackup(
        passphrase: pass,
        nowUtc: now,
      );
      final stamp = DateFormat('yyyyMMdd-HHmmss').format(now);
      final fileName = 'lifeos-backup-$stamp.lifeosbak';

      String savedLocation = 'clipboard';
      if (!kIsWeb) {
        final dir = await _localBackupDir();
        final file = File('$dir/$fileName');
        await file.writeAsString(pkg.encryptedJson);
        savedLocation = file.path;
      } else {
        await Clipboard.setData(ClipboardData(text: pkg.encryptedJson));
      }

      await enc.recordBackupHistory(
        destination: 'local',
        fileName: fileName,
        sizeBytes: pkg.sizeBytes,
        checksumSha256: pkg.sha256Hex,
        isEncrypted: true,
        status: 'verified',
        nowUtc: now,
      );
      _setStatus(
        'Encrypted backup created (${pkg.summary.totalRows} rows, '
        '${(pkg.sizeBytes / 1024).toStringAsFixed(1)} KB) at $savedLocation.',
      );
    } catch (e) {
      _setStatus('Local backup failed: $e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _connectGitHub() async {
    final token = _githubTokenController.text.trim();
    if (token.isEmpty) {
      _setStatus('Enter a GitHub Personal Access Token first.', error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final gh = ref.read(githubBackupServiceProvider);
      final repos = await gh.listPrivateRepositories(token);
      if (!mounted) return;
      setState(() {
        _repos = repos;
        _selectedRepo = repos.isNotEmpty ? repos.first.fullName : null;
      });
      if (_selectedRepo != null) {
        await _loadRemoteBackups();
      }
      _setStatus(
        repos.isEmpty
            ? 'Connected to GitHub, but no private repositories were found.'
            : 'Connected to GitHub. Found ${repos.length} private repositories.',
      );
    } catch (e) {
      _setStatus('$e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _loadRemoteBackups() async {
    final token = _githubTokenController.text.trim();
    final repo = _selectedRepo;
    if (token.isEmpty || repo == null) return;
    try {
      final files = await ref
          .read(githubBackupServiceProvider)
          .listRemoteBackups(token: token, repoFullName: repo);
      if (mounted) {
        setState(() => _remoteBackups = files);
      }
    } catch (e) {
      _setStatus('$e', error: true);
    }
  }

  Future<void> _uploadToGitHub() async {
    final token = _githubTokenController.text.trim();
    final repo = _selectedRepo;
    final pass = _passphraseController.text;
    if (token.isEmpty || repo == null) {
      _setStatus('Connect GitHub and select a private repository.', error: true);
      return;
    }
    setState(() => _busy = true);
    final now = ref.read(clockProvider).nowUtc();
    final enc = ref.read(encryptedBackupServiceProvider);
    final stamp = DateFormat('yyyyMMdd-HHmmss').format(now);
    final fileName = 'lifeos-backup-$stamp.lifeosbak';
    try {
      final pkg = await enc.createEncryptedBackup(
        passphrase: pass,
        nowUtc: now,
      );
      final remote = await ref.read(githubBackupServiceProvider).uploadEncryptedBackup(
            token: token,
            repoFullName: repo,
            fileName: fileName,
            encryptedContent: pkg.encryptedJson,
          );
      await enc.recordBackupHistory(
        destination: 'github',
        repository: repo,
        fileName: remote.name,
        sizeBytes: pkg.sizeBytes,
        checksumSha256: pkg.sha256Hex,
        isEncrypted: true,
        status: 'verified',
        nowUtc: now,
      );
      await _loadRemoteBackups();
      _setStatus(
        'Encrypted backup uploaded & verified on $repo (${remote.path}).',
      );
    } catch (e) {
      await enc.recordBackupHistory(
        destination: 'github',
        repository: repo,
        fileName: fileName,
        sizeBytes: 0,
        checksumSha256: '',
        isEncrypted: true,
        status: 'failed',
        errorMessage: '$e',
        nowUtc: now,
      );
      _setStatus('GitHub backup failed: $e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openRestoreEncryptedDialog({String? preloadedJson}) async {
    final controller = TextEditingController(text: preloadedJson ?? '');
    final passController = TextEditingController(
      text: _passphraseController.text,
    );
    DecryptedBackupPreview? preview;
    String? dialogError;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Verify & Restore Encrypted Backup'),
              content: SizedBox(
                width: 560,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!kIsWeb && preloadedJson == null)
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Load from local backup folder or paste encrypted JSON below:',
                                style: LifeOsTokens.bodySmall(
                                  color: LifeOsSurfaceColors.of(context)
                                      .textMuted,
                                ),
                              ),
                            ),
                            SecondaryButton(
                              onPressed: () async {
                                final dir = Directory(await _localBackupDir());
                                if (!await dir.exists()) return;
                                final files = dir
                                    .listSync()
                                    .whereType<File>()
                                    .where((f) => f.path.endsWith('.lifeosbak'))
                                    .toList()
                                  ..sort((a, b) => b.path.compareTo(a.path));
                                if (files.isNotEmpty) {
                                  final content = await files.first.readAsString();
                                  setDialogState(() {
                                    controller.text = content;
                                    dialogError = null;
                                  });
                                }
                              },
                              child: const Text('Load Latest Local'),
                            ),
                          ],
                        ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: controller,
                        maxLines: 5,
                        decoration: const InputDecoration(
                          labelText: 'Encrypted backup payload (.lifeosbak)',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: passController,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Encryption passphrase',
                        ),
                      ),
                      if (dialogError != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          dialogError!,
                          style: LifeOsTokens.bodySmall(
                            color: LifeOsTokens.error,
                          ),
                        ),
                      ],
                      if (preview != null) ...[
                        const SizedBox(height: 12),
                        ElevatedCard(
                          borderColor: LifeOsTokens.warning.withValues(alpha: 0.4),
                          padding: const EdgeInsetsDirectional.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Restore Preview (Verified AES-256-GCM)',
                                style: LifeOsTokens.heading3(
                                  color: LifeOsTokens.success,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Schema v${preview!.schemaVersion} · ${preview!.totalRows} records\n'
                                'Exported: ${DateFormat.yMMMd().add_Hm().format(preview!.exportedAt.toLocal())}\n'
                                'SHA-256: ${preview!.sha256Hex.substring(0, 16)}…\n\n'
                                'Warning: Restoring replaces all current LifeOS tables. '
                                'A pre-restore safety backup will be created automatically.',
                                style: LifeOsTokens.bodySmall(
                                  color: LifeOsSurfaceColors.of(context)
                                      .textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                GhostButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancel'),
                ),
                SecondaryButton(
                  onPressed: () async {
                    try {
                      final p = await ref
                          .read(encryptedBackupServiceProvider)
                          .decryptAndVerify(
                            encryptedJson: controller.text,
                            passphrase: passController.text,
                          );
                      setDialogState(() {
                        preview = p;
                        dialogError = null;
                      });
                    } catch (e) {
                      setDialogState(() {
                        preview = null;
                        dialogError = '$e';
                      });
                    }
                  },
                  child: const Text('Verify & Preview'),
                ),
                if (preview != null)
                  PrimaryButton(
                    onPressed: () async {
                      try {
                        final now = ref.read(clockProvider).nowUtc();
                        String? safetyPath;
                        if (!kIsWeb) {
                          final dir = await _localBackupDir();
                          safetyPath =
                              '$dir/pre-restore-safety-${DateFormat('yyyyMMdd-HHmmss').format(now)}.json';
                        }
                        final res = await ref
                            .read(encryptedBackupServiceProvider)
                            .restoreEncryptedSafely(
                              encryptedJson: controller.text,
                              passphrase: passController.text,
                              nowUtc: now,
                              safetyBackupFilePath: safetyPath,
                            );
                        if (dialogContext.mounted) {
                          Navigator.of(dialogContext).pop();
                        }
                        ref.invalidate(databaseSummaryProvider);
                        _setStatus(
                          'Restored ${res.restored.totalRows} records safely. '
                          '${safetyPath != null ? 'Safety backup saved to $safetyPath.' : ''}',
                        );
                      } catch (e) {
                        setDialogState(() => dialogError = '$e');
                      }
                    },
                    child: const Text('Confirm Restore'),
                  ),
              ],
            );
          },
        );
      },
    );
    controller.dispose();
    passController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final history = ref.watch(backupHistoryStreamProvider).value ?? const [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ElevatedCard(
          padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    LifeOsIcons.locked,
                    size: 18,
                    color: LifeOsTokens.highlightCyan,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Backup Center (Local & Private GitHub)',
                      style: LifeOsTokens.heading2(
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ),
                  if (_busy)
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'AES-256-GCM encrypted archives with PBKDF2-HMAC-SHA256 key derivation. '
                'Keys and tokens are never uploaded to GitHub.',
                style: LifeOsTokens.bodySmall(color: surfaces.textMuted),
              ),
              if (_status != null) ...[
                const SizedBox(height: 10),
                ElevatedCard(
                  color: (_isError ? LifeOsTokens.error : LifeOsTokens.success)
                      .withValues(alpha: 0.08),
                  borderColor:
                      (_isError ? LifeOsTokens.error : LifeOsTokens.success)
                          .withValues(alpha: 0.35),
                  padding: const EdgeInsetsDirectional.all(10),
                  child: Text(
                    _status!,
                    style: LifeOsTokens.bodySmall(
                      color:
                          _isError ? LifeOsTokens.error : LifeOsTokens.success,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              TextField(
                controller: _passphraseController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Backup Encryption Passphrase (min 8 chars)',
                  helperText:
                      'Warning: If you lose this passphrase, encrypted backups cannot be recovered.',
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  PrimaryButton(
                    onPressed: _busy ? null : _createLocalEncryptedBackup,
                    icon: LifeOsIcons.download,
                    child: const Text('Create Local Encrypted Backup'),
                  ),
                  SecondaryButton(
                    onPressed: _busy
                        ? null
                        : () => _openRestoreEncryptedDialog(),
                    icon: LifeOsIcons.refresh,
                    child: const Text('Verify & Restore Encrypted'),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Divider(color: surfaces.subtleBorder),
              const SizedBox(height: 14),
              Text(
                'Private GitHub Repository Backup',
                style: LifeOsTokens.heading3(
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _githubTokenController,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'GitHub Personal Access Token (repo scope)',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SecondaryButton(
                    onPressed: _busy ? null : _connectGitHub,
                    child: const Text('Connect'),
                  ),
                ],
              ),
              if (_repos.isNotEmpty) ...[
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _selectedRepo,
                  items: [
                    for (final r in _repos)
                      DropdownMenuItem(
                        value: r.fullName,
                        child: Text('${r.fullName} (private)'),
                      ),
                  ],
                  onChanged: (v) {
                    setState(() => _selectedRepo = v);
                    _loadRemoteBackups();
                  },
                  decoration: const InputDecoration(
                    labelText: 'Private Backup Repository',
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    PrimaryButton(
                      onPressed: _busy ? null : _uploadToGitHub,
                      icon: LifeOsIcons.upload,
                      child: const Text('Encrypt & Upload to GitHub'),
                    ),
                    SecondaryButton(
                      onPressed: _busy ? null : _loadRemoteBackups,
                      child: const Text('Refresh Remote Backups'),
                    ),
                  ],
                ),
              ],
              if (_remoteBackups.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  'Remote Backups in $_selectedRepo',
                  style: LifeOsTokens.label(color: surfaces.textMuted),
                ),
                const SizedBox(height: 6),
                for (final file in _remoteBackups.take(5))
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(file.name),
                    subtitle: Text(
                      '${(file.size / 1024).toStringAsFixed(1)} KB',
                    ),
                    trailing: SecondaryButton(
                      onPressed: _busy
                          ? null
                          : () async {
                              setState(() => _busy = true);
                              try {
                                final content = await ref
                                    .read(githubBackupServiceProvider)
                                    .downloadRemoteBackup(
                                      token: _githubTokenController.text.trim(),
                                      repoFullName: _selectedRepo!,
                                      path: file.path,
                                    );
                                if (mounted) {
                                  setState(() => _busy = false);
                                  await _openRestoreEncryptedDialog(
                                    preloadedJson: content,
                                  );
                                }
                              } catch (e) {
                                _setStatus('$e', error: true);
                                if (mounted) setState(() => _busy = false);
                              }
                            },
                      child: const Text('Restore'),
                    ),
                  ),
              ],
              const SizedBox(height: 16),
              Divider(color: surfaces.subtleBorder),
              const SizedBox(height: 10),
              Text(
                'Included vs Excluded & Syncthing Guidance',
                style: LifeOsTokens.label(color: surfaces.textMuted),
              ),
              const SizedBox(height: 4),
              Text(
                'Included: ${EncryptedBackupService.includedContents.join(' · ')}\n'
                'Excluded: ${EncryptedBackupService.excludedContents.join(' · ')}\n'
                'Device Sync: Do not sync an actively written SQLite file directly via Syncthing. '
                'Sync the LifeOS_Backups folder of encrypted .lifeosbak snapshots instead.',
                style: LifeOsTokens.caption(color: surfaces.textMuted),
              ),
              if (history.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  'Recent Backup History',
                  style: LifeOsTokens.label(color: surfaces.textMuted),
                ),
                const SizedBox(height: 6),
                for (final rec in history.take(6))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        StatusBadge(
                          label: rec.status.toUpperCase(),
                          color: rec.status == 'failed'
                              ? LifeOsTokens.error
                              : LifeOsTokens.success,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${rec.destination.toUpperCase()} · ${rec.fileName}',
                            overflow: TextOverflow.ellipsis,
                            style: LifeOsTokens.caption(
                              color: surfaces.textMuted,
                            ),
                          ),
                        ),
                        Text(
                          DateFormat.MMMd()
                              .add_Hm()
                              .format(rec.createdAtUtc.toLocal()),
                          style: LifeOsTokens.caption(color: surfaces.textMuted),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
