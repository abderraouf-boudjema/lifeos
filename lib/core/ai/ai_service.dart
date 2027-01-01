import 'package:flutter/foundation.dart';

import 'ai_message.dart';
import 'ai_settings.dart';
import 'ollama_client.dart';

/// Result of probing the configured local AI backend.
@immutable
class AiConnectionCheckResult {
  const AiConnectionCheckResult({
    required this.serverReachable,
    required this.modelAvailable,
    this.installedModels = const [],
    this.errorMessage,
    this.errorHint,
  });

  final bool serverReachable;
  final bool modelAvailable;
  final List<String> installedModels;
  final String? errorMessage;
  final String? errorHint;

  bool get isReady => serverReachable && modelAvailable;
}

/// Unified, backend-agnostic interface for local AI inference.
///
/// Separating UI and controllers from [OllamaClient] allows future local
/// runtimes (e.g., llama.cpp, MLX, or ONNX) without touching widgets.
abstract interface class AiService {
  /// Probes whether the backend is reachable and the selected model is ready.
  Future<AiConnectionCheckResult> checkConnection(AiSettings settings);

  /// Streams assistant tokens for [messages] using the configured backend.
  Stream<AiStreamChunk> streamChat({
    required AiSettings settings,
    required List<AiMessage> messages,
    AiCancellationToken? cancellationToken,
  });
}

/// Default [AiService] implementation backed by a local Ollama server.
class OllamaAiService implements AiService {
  OllamaAiService({OllamaClient? client}) : _client = client ?? OllamaClient();

  final OllamaClient _client;

  @override
  Future<AiConnectionCheckResult> checkConnection(AiSettings settings) async {
    if (!settings.enabled) {
      return const AiConnectionCheckResult(
        serverReachable: false,
        modelAvailable: false,
        errorMessage: 'LifeOS AI is currently disabled.',
        errorHint: 'Enable it in Settings → LifeOS AI to connect.',
      );
    }

    final urlError = settings.validateBaseUrl();
    if (urlError != null) {
      return AiConnectionCheckResult(
        serverReachable: false,
        modelAvailable: false,
        errorMessage: urlError,
      );
    }

    try {
      final models = await _client.listModels(baseUrl: settings.normalizedBaseUrl);
      final names = [for (final m in models) m.name];
      final hasModel = models.any((m) => m.matches(settings.model));
      if (!hasModel) {
        return AiConnectionCheckResult(
          serverReachable: true,
          modelAvailable: false,
          installedModels: names,
          errorMessage:
              'Connected to Ollama, but "${settings.model}" is not installed.',
          errorHint: 'Download it locally with: ollama pull ${settings.model}',
        );
      }
      return AiConnectionCheckResult(
        serverReachable: true,
        modelAvailable: true,
        installedModels: names,
      );
    } on AiException catch (e) {
      return AiConnectionCheckResult(
        serverReachable: false,
        modelAvailable: false,
        errorMessage: e.message,
        errorHint: e.hint,
      );
    } catch (e) {
      return AiConnectionCheckResult(
        serverReachable: false,
        modelAvailable: false,
        errorMessage: 'Could not reach Ollama: $e',
        errorHint: 'Ensure Ollama is installed and running locally.',
      );
    }
  }

  @override
  Stream<AiStreamChunk> streamChat({
    required AiSettings settings,
    required List<AiMessage> messages,
    AiCancellationToken? cancellationToken,
  }) {
    if (!settings.enabled) {
      return Stream<AiStreamChunk>.error(
        const AiException(
          kind: AiErrorKind.disabled,
          message: 'LifeOS AI is disabled.',
          hint: 'Turn it on in Settings → LifeOS AI.',
        ),
      );
    }
    final urlError = settings.validateBaseUrl();
    if (urlError != null) {
      return Stream<AiStreamChunk>.error(
        AiException(
          kind: AiErrorKind.invalidEndpoint,
          message: urlError,
        ),
      );
    }
    return _client.streamChat(
      settings: settings,
      messages: messages,
      cancellationToken: cancellationToken,
    );
  }
}
