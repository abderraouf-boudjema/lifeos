import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

class GitHubBackupException implements Exception {
  const GitHubBackupException(this.message);

  final String message;

  @override
  String toString() => message;
}

class GitHubRepoInfo {
  const GitHubRepoInfo({
    required this.fullName,
    required this.isPrivate,
    required this.defaultBranch,
  });

  final String fullName;
  final bool isPrivate;
  final String defaultBranch;
}

class GitHubRemoteBackupFile {
  const GitHubRemoteBackupFile({
    required this.name,
    required this.path,
    required this.sha,
    required this.size,
  });

  final String name;
  final String path;
  final String sha;
  final int size;
}

/// Client for backing up encrypted LifeOS archives to a private GitHub repo.
///
/// Tokens and encryption keys are NEVER stored in the repository.
class GitHubBackupService {
  GitHubBackupService([http.Client? client]) : _client = client ?? http.Client();

  final http.Client _client;
  static const String _apiBase = 'https://api.github.com';

  Map<String, String> _headers(String token) => <String, String>{
        'Authorization': 'Bearer ${token.trim()}',
        'Accept': 'application/vnd.github+json',
        'X-GitHub-Api-Version': '2022-11-28',
        'Content-Type': 'application/json',
      };

  Future<List<GitHubRepoInfo>> listPrivateRepositories(String token) async {
    final res = await _client.get(
      Uri.parse('$_apiBase/user/repos?visibility=private&affiliation=owner&per_page=50'),
      headers: _headers(token),
    );
    if (res.statusCode != 200) {
      throw GitHubBackupException(
        'GitHub auth failed (${res.statusCode}): check token permissions (repo scope).',
      );
    }
    final list = jsonDecode(res.body) as List<Object?>;
    return list
        .whereType<Map<String, Object?>>()
        .map(
          (r) => GitHubRepoInfo(
            fullName: r['full_name'] as String,
            isPrivate: (r['private'] as bool?) ?? true,
            defaultBranch: (r['default_branch'] as String?) ?? 'main',
          ),
        )
        .toList(growable: false);
  }

  Future<GitHubRemoteBackupFile> uploadEncryptedBackup({
    required String token,
    required String repoFullName,
    required String fileName,
    required String encryptedContent,
  }) async {
    final path = 'backups/$fileName';
    final uri = Uri.parse('$_apiBase/repos/$repoFullName/contents/$path');

    String? existingSha;
    final check = await _client.get(uri, headers: _headers(token));
    if (check.statusCode == 200) {
      final body = jsonDecode(check.body) as Map<String, Object?>;
      existingSha = body['sha'] as String?;
    }

    final payload = <String, Object?>{
      'message': 'LifeOS encrypted backup: $fileName',
      'content': base64Encode(utf8.encode(encryptedContent)),
      if (existingSha != null) 'sha': existingSha,
    };

    final put = await _client.put(
      uri,
      headers: _headers(token),
      body: jsonEncode(payload),
    );
    if (put.statusCode != 200 && put.statusCode != 201) {
      throw GitHubBackupException(
        'Upload failed (${put.statusCode}): ${put.body}',
      );
    }

    // Verify upload by reading back metadata.
    final verify = await _client.get(uri, headers: _headers(token));
    if (verify.statusCode != 200) {
      throw const GitHubBackupException(
        'Backup uploaded but verification read-back failed.',
      );
    }
    final verified = jsonDecode(verify.body) as Map<String, Object?>;
    return GitHubRemoteBackupFile(
      name: (verified['name'] as String?) ?? fileName,
      path: (verified['path'] as String?) ?? path,
      sha: (verified['sha'] as String?) ?? '',
      size: (verified['size'] as int?) ?? encryptedContent.length,
    );
  }

  Future<List<GitHubRemoteBackupFile>> listRemoteBackups({
    required String token,
    required String repoFullName,
  }) async {
    final uri = Uri.parse('$_apiBase/repos/$repoFullName/contents/backups');
    final res = await _client.get(uri, headers: _headers(token));
    if (res.statusCode == 404) {
      return const [];
    }
    if (res.statusCode != 200) {
      throw GitHubBackupException(
        'Failed to list backups (${res.statusCode}).',
      );
    }
    final list = jsonDecode(res.body) as List<Object?>;
    return list
        .whereType<Map<String, Object?>>()
        .where((e) => e['type'] == 'file')
        .map(
          (e) => GitHubRemoteBackupFile(
            name: e['name'] as String,
            path: e['path'] as String,
            sha: e['sha'] as String,
            size: (e['size'] as int?) ?? 0,
          ),
        )
        .toList(growable: false)
        .reversed
        .toList(growable: false);
  }

  Future<String> downloadRemoteBackup({
    required String token,
    required String repoFullName,
    required String path,
  }) async {
    final uri = Uri.parse('$_apiBase/repos/$repoFullName/contents/$path');
    final res = await _client.get(uri, headers: _headers(token));
    if (res.statusCode != 200) {
      throw GitHubBackupException(
        'Failed to download backup (${res.statusCode}).',
      );
    }
    final body = jsonDecode(res.body) as Map<String, Object?>;
    final rawBase64 = (body['content'] as String).replaceAll('\n', '');
    return utf8.decode(base64Decode(rawBase64));
  }
}

final githubBackupServiceProvider = Provider<GitHubBackupService>((ref) {
  return GitHubBackupService();
});
