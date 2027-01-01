import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// One function call requested by a local Ollama chat model.
@immutable
class OllamaToolCall {
  const OllamaToolCall({required this.name, required this.arguments});

  final String name;
  final Map<String, dynamic> arguments;

  factory OllamaToolCall.fromJson(Map<String, dynamic> json) {
    final function =
        (json['function'] as Map<String, dynamic>?) ?? json;
    final rawArgs = function['arguments'];
    final args = switch (rawArgs) {
      Map<String, dynamic>() => rawArgs,
      String() => _decodeArguments(rawArgs),
      _ => <String, dynamic>{},
    };
    return OllamaToolCall(
      name: '${function['name'] ?? ''}',
      arguments: args,
    );
  }

  static Map<String, dynamic> _decodeArguments(String raw) {
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
    } catch (_) {
      return <String, dynamic>{};
    }
  }
}

@immutable
class OllamaChatResult {
  const OllamaChatResult({
    this.content = '',
    this.toolCalls = const [],
  });

  final String content;
  final List<OllamaToolCall> toolCalls;
}

class OllamaException implements Exception {
  const OllamaException(this.message);
  final String message;

  @override
  String toString() => 'OllamaException: $message';
}

/// Minimal, local-only client for Ollama's `/api/chat` tool-calling endpoint.
/// Nothing leaves the configured host (default: loopback 127.0.0.1).
class OllamaClient {
  OllamaClient({
    http.Client? client,
    this.baseUrl = 'http://127.0.0.1:11434',
    this.model = 'qwen2.5:1.5b',
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final String baseUrl;
  final String model;

  Uri _uri(String path) => Uri.parse('${baseUrl.replaceAll(RegExp(r'/+$'), '')}$path');

  Future<bool> isReachable() async {
    try {
      final response = await _client
          .get(_uri('/api/tags'))
          .timeout(const Duration(seconds: 3));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<OllamaChatResult> chat({
    required String system,
    required String user,
    required List<Map<String, dynamic>> tools,
  }) async {
    final body = jsonEncode(<String, dynamic>{
      'model': model,
      'stream': false,
      'messages': [
        {'role': 'system', 'content': system},
        {'role': 'user', 'content': user},
      ],
      'tools': tools,
      'options': const {
        'temperature': 0.1,
        'num_ctx': 8192,
      },
    });

    final response = await _client
        .post(
          _uri('/api/chat'),
          headers: const {'Content-Type': 'application/json'},
          body: body,
        )
        .timeout(const Duration(seconds: 180));

    if (response.statusCode != 200) {
      throw OllamaException(
        'Ollama returned HTTP ${response.statusCode}: ${response.body}',
      );
    }

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map<String, dynamic>) {
      throw const OllamaException('Unexpected response from Ollama.');
    }
    if (decoded['error'] != null) {
      throw OllamaException('${decoded['error']}');
    }
    final message = decoded['message'] as Map<String, dynamic>? ?? const {};
    final rawCalls = message['tool_calls'] as List<dynamic>? ?? const [];
    final calls = <OllamaToolCall>[];
    for (final item in rawCalls) {
      if (item is Map<String, dynamic>) {
        calls.add(OllamaToolCall.fromJson(item));
      }
    }
    return OllamaChatResult(
      content: '${message['content'] ?? ''}'.trim(),
      toolCalls: calls,
    );
  }

  void close() => _client.close();
}
