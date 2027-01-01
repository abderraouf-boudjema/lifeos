import 'package:flutter/foundation.dart';

/// Role of a single turn in an AI conversation.
enum AiMessageRole {
  system,
  user,
  assistant;

  String get apiValue => name;

  static AiMessageRole fromApiValue(String? raw) => switch (raw) {
        'system' => AiMessageRole.system,
        'user' => AiMessageRole.user,
        _ => AiMessageRole.assistant,
      };
}

/// Specific error categories so the UI can show actionable recovery guidance.
enum AiErrorKind {
  disabled,
  invalidEndpoint,
  connectionRefused,
  timeout,
  modelNotFound,
  invalidResponse,
  streamInterrupted,
  emptyResponse,
  cancelled,
  unknown,
}

/// Structured exception raised by [AiService] / [OllamaClient].
class AiException implements Exception {
  const AiException({
    required this.kind,
    required this.message,
    this.hint,
    this.statusCode,
  });

  final AiErrorKind kind;
  final String message;
  final String? hint;
  final int? statusCode;

  String get userFacingMessage =>
      hint == null || hint!.isEmpty ? message : '$message\n$hint';

  @override
  String toString() => 'AiException($kind): $message';
}

/// A single chat message persisted locally as part of an [AiConversation].
@immutable
class AiMessage {
  const AiMessage({
    required this.id,
    required this.role,
    required this.content,
    required this.createdAt,
    this.isStreaming = false,
    this.isError = false,
    this.errorHint,
    this.model,
  });

  final String id;
  final AiMessageRole role;
  final String content;
  final DateTime createdAt;

  /// True while tokens are actively streaming into this message.
  final bool isStreaming;

  /// True when this message represents a surfaced failure that can be retried.
  final bool isError;

  /// Optional troubleshooting guidance displayed beneath an error message.
  final String? errorHint;

  /// Model identifier that produced this reply (assistant messages only).
  final String? model;

  bool get isUser => role == AiMessageRole.user;
  bool get isAssistant => role == AiMessageRole.assistant;

  AiMessage copyWith({
    String? id,
    AiMessageRole? role,
    String? content,
    DateTime? createdAt,
    bool? isStreaming,
    bool? isError,
    String? errorHint,
    bool clearErrorHint = false,
    String? model,
  }) {
    return AiMessage(
      id: id ?? this.id,
      role: role ?? this.role,
      content: content ?? this.content,
      createdAt: createdAt ?? this.createdAt,
      isStreaming: isStreaming ?? this.isStreaming,
      isError: isError ?? this.isError,
      errorHint: clearErrorHint ? null : (errorHint ?? this.errorHint),
      model: model ?? this.model,
    );
  }

  /// Minimal payload format expected by Ollama's `/api/chat`.
  Map<String, String> toApiMessage() => <String, String>{
        'role': role.apiValue,
        'content': content,
      };

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'role': role.apiValue,
        'content': content,
        'createdAt': createdAt.toUtc().toIso8601String(),
        if (isError) 'isError': true,
        if (errorHint != null) 'errorHint': errorHint,
        if (model != null) 'model': model,
      };

  factory AiMessage.fromJson(Map<String, dynamic> json) {
    final rawDate = json['createdAt'];
    final parsed = rawDate is String ? DateTime.tryParse(rawDate) : null;
    return AiMessage(
      id: '${json['id'] ?? ''}',
      role: AiMessageRole.fromApiValue(json['role'] as String?),
      content: '${json['content'] ?? ''}',
      createdAt: (parsed ?? DateTime.now()).toUtc(),
      isStreaming: false,
      isError: json['isError'] == true,
      errorHint: json['errorHint'] as String?,
      model: json['model'] as String?,
    );
  }
}

/// One incremental chunk emitted while streaming an assistant reply.
@immutable
class AiStreamChunk {
  const AiStreamChunk({
    required this.delta,
    this.done = false,
    this.doneReason,
  });

  final String delta;
  final bool done;
  final String? doneReason;
}
