import 'package:flutter/foundation.dart';

import 'ai_message.dart';

/// A locally stored conversation thread with LifeOS AI.
@immutable
class AiConversation {
  const AiConversation({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
    this.messages = const [],
  });

  final String id;
  final String title;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<AiMessage> messages;

  bool get isEmpty => messages.isEmpty;

  AiConversation copyWith({
    String? id,
    String? title,
    DateTime? createdAt,
    DateTime? updatedAt,
    List<AiMessage>? messages,
  }) {
    return AiConversation(
      id: id ?? this.id,
      title: title ?? this.title,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      messages: messages ?? this.messages,
    );
  }

  /// Derives a concise display title from the first user prompt.
  static String titleFromPrompt(String prompt) {
    final normalized = prompt.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (normalized.isEmpty) return 'New conversation';
    return normalized.length <= 42
        ? normalized
        : '${normalized.substring(0, 41)}…';
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'title': title,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
        'messages': [for (final m in messages) m.toJson()],
      };

  factory AiConversation.fromJson(Map<String, dynamic> json) {
    final createdRaw = json['createdAt'];
    final updatedRaw = json['updatedAt'];
    final created = (createdRaw is String ? DateTime.tryParse(createdRaw) : null) ??
        DateTime.now();
    final updated = (updatedRaw is String ? DateTime.tryParse(updatedRaw) : null) ??
        created;
    final rawMessages = json['messages'];
    final messages = <AiMessage>[];
    if (rawMessages is List) {
      for (final item in rawMessages) {
        if (item is Map<String, dynamic>) {
          messages.add(AiMessage.fromJson(item));
        }
      }
    }
    return AiConversation(
      id: '${json['id'] ?? ''}',
      title: (json['title'] as String?)?.trim().isNotEmpty == true
          ? (json['title'] as String).trim()
          : 'New conversation',
      createdAt: created.toUtc(),
      updatedAt: updated.toUtc(),
      messages: messages,
    );
  }
}
