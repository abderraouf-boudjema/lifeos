import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'ai_conversation.dart';
import 'ai_settings.dart';

/// Abstraction for local-only persistence of AI settings and conversations.
///
/// Kept separate from the SQLite database schema so we do not alter the pinned
/// schema version (v8 / 38 tables) and can swap storage backends later.
abstract interface class AiStorage {
  Future<AiSettings> loadSettings();
  Future<void> saveSettings(AiSettings settings);

  Future<List<AiConversation>> loadConversations();
  Future<void> saveConversations(List<AiConversation> conversations);

  Future<void> clearConversations();
}

/// Persists AI settings and conversation history as local JSON files under
/// the platform application support directory. Falls back to in-memory storage
/// on web (where `dart:io` filesystem access is unavailable).
class FileAiStorage implements AiStorage {
  FileAiStorage({Future<Directory> Function()? directoryProvider})
      : _directoryProvider = directoryProvider ?? getApplicationSupportDirectory;

  final Future<Directory> Function() _directoryProvider;
  final InMemoryAiStorage _webFallback = InMemoryAiStorage();

  Future<Directory> _aiDir() async {
    final base = await _directoryProvider();
    final dir = Directory('${base.path}${Platform.pathSeparator}lifeos_ai');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<File> _settingsFile() async {
    final dir = await _aiDir();
    return File('${dir.path}${Platform.pathSeparator}settings.json');
  }

  Future<File> _conversationsFile() async {
    final dir = await _aiDir();
    return File('${dir.path}${Platform.pathSeparator}conversations.json');
  }

  Future<void> _atomicWrite(File target, String contents) async {
    final tmp = File('${target.path}.tmp');
    await tmp.writeAsString(contents, flush: true);
    await tmp.rename(target.path);
  }

  @override
  Future<AiSettings> loadSettings() async {
    if (kIsWeb) return _webFallback.loadSettings();
    try {
      final file = await _settingsFile();
      if (!await file.exists()) return const AiSettings();
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) return const AiSettings();
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return AiSettings.fromJson(decoded);
      }
    } catch (_) {
      // Corrupt or unreadable settings file falls back cleanly to defaults.
    }
    return const AiSettings();
  }

  @override
  Future<void> saveSettings(AiSettings settings) async {
    if (kIsWeb) return _webFallback.saveSettings(settings);
    try {
      final file = await _settingsFile();
      await _atomicWrite(file, jsonEncode(settings.toJson()));
    } catch (_) {
      // Do not crash the UI if storage is temporarily unavailable.
    }
  }

  @override
  Future<List<AiConversation>> loadConversations() async {
    if (kIsWeb) return _webFallback.loadConversations();
    try {
      final file = await _conversationsFile();
      if (!await file.exists()) return const [];
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) return const [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final result = <AiConversation>[];
      for (final entry in decoded) {
        if (entry is Map<String, dynamic>) {
          result.add(AiConversation.fromJson(entry));
        }
      }
      result.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      return result;
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<void> saveConversations(List<AiConversation> conversations) async {
    if (kIsWeb) return _webFallback.saveConversations(conversations);
    try {
      final file = await _conversationsFile();
      final encoded = jsonEncode([for (final c in conversations) c.toJson()]);
      await _atomicWrite(file, encoded);
    } catch (_) {
      // Ignore write failures silently only at the disk boundary; controller
      // retains in-memory conversation state so the user never loses text.
    }
  }

  @override
  Future<void> clearConversations() async {
    if (kIsWeb) return _webFallback.clearConversations();
    try {
      final file = await _conversationsFile();
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Already gone or locked.
    }
  }
}

/// Pure in-memory [AiStorage] used by unit/widget tests and as a web fallback.
class InMemoryAiStorage implements AiStorage {
  InMemoryAiStorage({
    AiSettings initialSettings = const AiSettings(),
    List<AiConversation> initialConversations = const [],
  })  : _settings = initialSettings,
        _conversations = List<AiConversation>.from(initialConversations);

  AiSettings _settings;
  List<AiConversation> _conversations;

  @override
  Future<AiSettings> loadSettings() async => _settings;

  @override
  Future<void> saveSettings(AiSettings settings) async {
    _settings = settings;
  }

  @override
  Future<List<AiConversation>> loadConversations() async =>
      List<AiConversation>.unmodifiable(_conversations);

  @override
  Future<void> saveConversations(List<AiConversation> conversations) async {
    _conversations = List<AiConversation>.from(conversations);
  }

  @override
  Future<void> clearConversations() async {
    _conversations = <AiConversation>[];
  }
}
