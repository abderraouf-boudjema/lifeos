import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'ai_message.dart';
import 'ai_settings.dart';

/// Token used to cancel an active streaming request immediately.
class AiCancellationToken {
  bool _isCancelled = false;
  final List<void Function()> _listeners = [];

  bool get isCancelled => _isCancelled;

  void addListener(void Function() listener) {
    if (_isCancelled) {
      listener();
      return;
    }
    _listeners.add(listener);
  }

  void cancel() {
    if (_isCancelled) return;
    _isCancelled = true;
    final snapshot = List<void Function()>.from(_listeners);
    _listeners.clear();
    for (final listener in snapshot) {
      listener();
    }
  }
}

/// Model metadata reported by Ollama's `GET /api/tags` endpoint.
@immutable
class OllamaModelInfo {
  const OllamaModelInfo({
    required this.name,
    this.sizeBytes,
    this.parameterSize,
    this.quantization,
  });

  final String name;
  final int? sizeBytes;
  final String? parameterSize;
  final String? quantization;

  bool matches(String requested) {
    final target = requested.trim().toLowerCase();
    final actual = name.trim().toLowerCase();
    if (actual == target) return true;
    if (!target.contains(':') && actual == '$target:latest') return true;
    return false;
  }

  factory OllamaModelInfo.fromJson(Map<String, dynamic> json) {
    final details = json['details'] as Map<String, dynamic>?;
    final rawName = (json['name'] as String?) ?? (json['model'] as String?) ?? '';
    return OllamaModelInfo(
      name: rawName,
      sizeBytes: json['size'] is int ? json['size'] as int : null,
      parameterSize: details?['parameter_size'] as String?,
      quantization: details?['quantization_level'] as String?,
    );
  }
}

/// Local-first HTTP client for Ollama's official REST API.
///
/// Endpoints used:
/// - `GET /api/tags` for availability checks and installed model listing.
/// - `POST /api/chat` with `stream: true` for progressive NDJSON responses.
///
/// Android networking notes:
/// - On Android emulators, `localhost` points at the emulator itself; configure
///   `http://10.0.2.2:11434` instead.
/// - On physical Android devices, start Ollama with `OLLAMA_HOST=0.0.0.0` on
///   the host machine and configure `http://<host-lan-ip>:11434`.
class OllamaClient {
  OllamaClient({
    http.Client Function()? clientFactory,
    this.connectTimeout = const Duration(seconds: 6),
    this.streamHeaderTimeout = const Duration(seconds: 20),
    this.streamChunkTimeout = const Duration(seconds: 90),
  }) : _clientFactory = clientFactory ?? http.Client.new;

  final http.Client Function() _clientFactory;
  final Duration connectTimeout;
  final Duration streamHeaderTimeout;
  final Duration streamChunkTimeout;

  Uri _buildUri(String baseUrl, String path) {
    final normalized = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final parsed = Uri.tryParse('$normalized$path');
    if (parsed == null ||
        !parsed.hasScheme ||
        !parsed.hasAuthority ||
        (parsed.scheme != 'http' && parsed.scheme != 'https')) {
      throw const AiException(
        kind: AiErrorKind.invalidEndpoint,
        message: 'Invalid Ollama server URL.',
        hint: 'Use an HTTP URL such as http://localhost:11434.',
      );
    }
    return parsed;
  }

  /// Queries `GET /api/tags` and returns all locally installed models.
  Future<List<OllamaModelInfo>> listModels({required String baseUrl}) async {
    final uri = _buildUri(baseUrl, '/api/tags');
    final client = _clientFactory();
    try {
      final response = await client.get(uri).timeout(connectTimeout);
      if (response.statusCode != 200) {
        throw AiException(
          kind: AiErrorKind.invalidResponse,
          statusCode: response.statusCode,
          message: 'Ollama returned HTTP ${response.statusCode}.',
          hint: 'Make sure the Ollama server is running normally at $baseUrl.',
        );
      }

      final dynamic decoded;
      try {
        decoded = jsonDecode(utf8.decode(response.bodyBytes));
      } catch (_) {
        throw const AiException(
          kind: AiErrorKind.invalidResponse,
          message: 'Ollama returned malformed JSON from /api/tags.',
          hint: 'Verify that the configured URL actually points to Ollama.',
        );
      }
      if (decoded is! Map<String, dynamic>) {
        throw const AiException(
          kind: AiErrorKind.invalidResponse,
          message: 'Unexpected response format from /api/tags.',
        );
      }
      final rawModels = decoded['models'];
      if (rawModels is! List) return const [];
      final models = <OllamaModelInfo>[];
      for (final item in rawModels) {
        if (item is Map<String, dynamic>) {
          final info = OllamaModelInfo.fromJson(item);
          if (info.name.isNotEmpty) models.add(info);
        }
      }
      return models;
    } on AiException {
      rethrow;
    } on TimeoutException {
      throw AiException(
        kind: AiErrorKind.timeout,
        message: 'Timed out connecting to Ollama at $baseUrl.',
        hint: _connectionHint(baseUrl),
      );
    } on SocketException catch (e) {
      throw AiException(
        kind: AiErrorKind.connectionRefused,
        message: 'Could not reach Ollama at $baseUrl (${e.message}).',
        hint: _connectionHint(baseUrl),
      );
    } on http.ClientException catch (e) {
      throw AiException(
        kind: AiErrorKind.connectionRefused,
        message: 'Connection error talking to Ollama: ${e.message}',
        hint: _connectionHint(baseUrl),
      );
    } finally {
      client.close();
    }
  }

  /// Sends a streaming chat completion request to `POST /api/chat`.
  ///
  /// Yields incremental [AiStreamChunk] values as tokens arrive without
  /// blocking the Flutter UI isolate. Cancelling [cancellationToken] closes
  /// the underlying HTTP client immediately so Ollama stops generating.
  Stream<AiStreamChunk> streamChat({
    required AiSettings settings,
    required List<AiMessage> messages,
    AiCancellationToken? cancellationToken,
  }) async* {
    final uri = _buildUri(settings.baseUrl, '/api/chat');
    final client = _clientFactory();
    var closed = false;

    void closeClient() {
      if (!closed) {
        closed = true;
        client.close();
      }
    }

    cancellationToken?.addListener(closeClient);

    try {
      final request = http.Request('POST', uri)
        ..headers['Content-Type'] = 'application/json'
        ..headers['Accept'] = 'application/x-ndjson, application/json'
        ..body = jsonEncode(<String, dynamic>{
          'model': settings.model.trim(),
          'messages': [for (final m in messages) m.toApiMessage()],
          'stream': true,
          'options': <String, dynamic>{
            'temperature': settings.temperature,
            'num_ctx': settings.contextLength,
          },
        });

      final streamedResponse =
          await client.send(request).timeout(streamHeaderTimeout);

      if (cancellationToken?.isCancelled == true) {
        return;
      }

      if (streamedResponse.statusCode != 200) {
        final rawError = await streamedResponse.stream
            .bytesToString()
            .timeout(connectTimeout, onTimeout: () => '');
        throw _mapHttpError(
          statusCode: streamedResponse.statusCode,
          body: rawError,
          model: settings.model,
          baseUrl: settings.normalizedBaseUrl,
        );
      }

      final lines = streamedResponse.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter());

      var receivedContent = false;
      var receivedDone = false;

      await for (final line in lines.timeout(streamChunkTimeout)) {
        if (cancellationToken?.isCancelled == true) {
          return;
        }
        final trimmed = line.trim();
        if (trimmed.isEmpty) continue;

        final dynamic decoded;
        try {
          decoded = jsonDecode(trimmed);
        } catch (_) {
          throw const AiException(
            kind: AiErrorKind.invalidResponse,
            message: 'Received a malformed streaming chunk from Ollama.',
            hint: 'Try again or restart Ollama if the issue persists.',
          );
        }

        if (decoded is! Map<String, dynamic>) {
          throw const AiException(
            kind: AiErrorKind.invalidResponse,
            message: 'Unexpected streaming payload from Ollama.',
          );
        }

        if (decoded['error'] != null) {
          final errText = '${decoded['error']}';
          if (errText.toLowerCase().contains('not found')) {
            throw AiException(
              kind: AiErrorKind.modelNotFound,
              message: 'Model "${settings.model}" is not downloaded.',
              hint: 'Run: ollama pull ${settings.model}',
            );
          }
          throw AiException(
            kind: AiErrorKind.invalidResponse,
            message: errText,
          );
        }

        final messageObj = decoded['message'];
        final delta = messageObj is Map<String, dynamic>
            ? '${messageObj['content'] ?? ''}'
            : '${decoded['response'] ?? ''}';
        final done = decoded['done'] == true;
        final doneReason = decoded['done_reason'] as String?;

        if (delta.isNotEmpty) {
          receivedContent = true;
        }
        if (done) {
          receivedDone = true;
        }

        yield AiStreamChunk(
          delta: delta,
          done: done,
          doneReason: doneReason,
        );

        if (done) break;
      }

      if (cancellationToken?.isCancelled == true) {
        return;
      }
      if (!receivedDone && !receivedContent) {
        throw const AiException(
          kind: AiErrorKind.emptyResponse,
          message: 'The model returned an empty response.',
          hint: 'Verify the model is loaded properly and try sending again.',
        );
      }
      if (!receivedDone) {
        throw const AiException(
          kind: AiErrorKind.streamInterrupted,
          message: 'The response stream ended before finishing.',
          hint: 'Ollama may have been stopped or restarted. Retry your prompt.',
        );
      }
      if (!receivedContent) {
        throw const AiException(
          kind: AiErrorKind.emptyResponse,
          message: 'The model finished without generating any text.',
          hint: 'Try rephrasing your prompt or adjusting temperature.',
        );
      }
    } on AiException {
      if (cancellationToken?.isCancelled == true) return;
      rethrow;
    } on TimeoutException {
      if (cancellationToken?.isCancelled == true) return;
      throw const AiException(
        kind: AiErrorKind.timeout,
        message: 'Timed out waiting for a response from Ollama.',
        hint: 'Local 1.5B models can take longer on the first load. '
            'Check Ollama and retry.',
      );
    } on SocketException catch (e) {
      if (cancellationToken?.isCancelled == true) return;
      throw AiException(
        kind: AiErrorKind.connectionRefused,
        message: 'Lost connection to Ollama (${e.message}).',
        hint: _connectionHint(settings.normalizedBaseUrl),
      );
    } on http.ClientException catch (e) {
      if (cancellationToken?.isCancelled == true) return;
      throw AiException(
        kind: AiErrorKind.streamInterrupted,
        message: 'Streaming connection interrupted: ${e.message}',
        hint: _connectionHint(settings.normalizedBaseUrl),
      );
    } finally {
      closeClient();
    }
  }

  AiException _mapHttpError({
    required int statusCode,
    required String body,
    required String model,
    required String baseUrl,
  }) {
    var detail = '';
    if (body.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(body);
        if (decoded is Map<String, dynamic> && decoded['error'] != null) {
          detail = '${decoded['error']}';
        }
      } catch (_) {
        detail = body.trim();
      }
    }

    final lower = detail.toLowerCase();
    if (statusCode == 404 || lower.contains('not found')) {
      return AiException(
        kind: AiErrorKind.modelNotFound,
        statusCode: statusCode,
        message: 'Model "$model" was not found on Ollama.',
        hint: 'Download it locally with: ollama pull $model',
      );
    }
    return AiException(
      kind: AiErrorKind.invalidResponse,
      statusCode: statusCode,
      message: detail.isNotEmpty
          ? 'Ollama error ($statusCode): $detail'
          : 'Ollama returned HTTP $statusCode.',
      hint: 'Check that Ollama is running at $baseUrl and up to date.',
    );
  }

  String _connectionHint(String baseUrl) {
    final host = Uri.tryParse(baseUrl)?.host.toLowerCase() ?? '';
    if (!kIsWeb &&
        defaultTargetPlatform == TargetPlatform.android &&
        (host == 'localhost' || host == '127.0.0.1')) {
      return 'On Android, localhost points to the device itself. '
          'Use http://10.0.2.2:11434 (emulator) or your computer\'s LAN IP '
          'with OLLAMA_HOST=0.0.0.0 (physical device).';
    }
    return 'Make sure Ollama is installed and running ("ollama serve").';
  }
}
