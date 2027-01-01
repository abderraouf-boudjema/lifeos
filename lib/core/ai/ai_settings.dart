import 'package:flutter/foundation.dart';

/// Connection state between LifeOS and the local inference backend.
enum AiConnectionStatus {
  /// Assistant is switched off in Settings.
  disabled,

  /// Currently probing the local backend or verifying model availability.
  connecting,

  /// Backend is reachable and the selected model is installed locally.
  connected,

  /// Backend is unreachable, offline, or the selected model is missing.
  disconnected;

  bool get isReady => this == AiConnectionStatus.connected;

  String get label => switch (this) {
        AiConnectionStatus.disabled => 'Disabled',
        AiConnectionStatus.connecting => 'Connecting...',
        AiConnectionStatus.connected => 'Connected',
        AiConnectionStatus.disconnected => 'Disconnected',
      };
}

/// Persistent, local-only configuration for LifeOS AI.
///
/// Defaults strictly to loopback inference (`http://localhost:11434`) with
/// `qwen2.5:1.5b` so no conversation data leaves the user's machine unless they
/// explicitly point the server URL at another host on their own LAN.
@immutable
class AiSettings {
  const AiSettings({
    this.enabled = true,
    this.baseUrl = defaultBaseUrl,
    this.model = defaultModel,
    this.temperature = defaultTemperature,
    this.contextLength = defaultContextLength,
  });

  static const String defaultBaseUrl = 'http://localhost:11434';
  static const String defaultModel = 'qwen2.5:1.5b';
  static const double defaultTemperature = 0.6;
  static const int defaultContextLength = 4096;

  static const double minTemperature = 0.0;
  static const double maxTemperature = 1.5;
  static const List<int> contextLengthPresets = [2048, 4096, 8192, 16384];

  /// Android networking guidance surfaced in Settings and error states.
  static const String androidNetworkingNote =
      'On Android, "localhost" refers to the phone/emulator itself — not your '
      'computer.\n'
      '• Android emulator: use http://10.0.2.2:11434\n'
      '• Physical device on same Wi-Fi: run Ollama with OLLAMA_HOST=0.0.0.0 '
      'on your computer and enter http://<computer-lan-ip>:11434';

  /// Whether LifeOS AI is enabled (shows the global button and allows checks).
  final bool enabled;

  /// Base URL of the local Ollama server (no trailing slash required).
  final String baseUrl;

  /// Ollama model identifier (e.g. `qwen2.5:1.5b`).
  final String model;

  /// Sampling temperature passed to Ollama's `options.temperature`.
  final double temperature;

  /// Context window size passed to Ollama's `options.num_ctx`.
  final int contextLength;

  String get normalizedBaseUrl {
    final trimmed = baseUrl.trim();
    if (trimmed.isEmpty) return defaultBaseUrl;
    return trimmed.replaceAll(RegExp(r'/+$'), '');
  }

  /// Validates the server address format without making a network request.
  String? validateBaseUrl() {
    final uri = Uri.tryParse(normalizedBaseUrl);
    if (uri == null || !uri.hasScheme || !uri.hasAuthority) {
      return 'Enter a valid HTTP URL such as http://localhost:11434';
    }
    if (uri.scheme != 'http' && uri.scheme != 'https') {
      return 'Only http:// and https:// URLs are supported.';
    }
    return null;
  }

  /// True when the configured host points at loopback or a typical private LAN.
  bool get isLocalAddress {
    final host = Uri.tryParse(normalizedBaseUrl)?.host.toLowerCase() ?? '';
    if (host == 'localhost' ||
        host == '127.0.0.1' ||
        host == '::1' ||
        host == '10.0.2.2') {
      return true;
    }
    if (host.startsWith('192.168.') || host.startsWith('10.')) return true;
    final match172 = RegExp(r'^172\.(\d{1,2})\.').firstMatch(host);
    if (match172 != null) {
      final second = int.tryParse(match172.group(1)!) ?? 0;
      if (second >= 16 && second <= 31) return true;
    }
    return false;
  }

  AiSettings copyWith({
    bool? enabled,
    String? baseUrl,
    String? model,
    double? temperature,
    int? contextLength,
  }) {
    return AiSettings(
      enabled: enabled ?? this.enabled,
      baseUrl: baseUrl ?? this.baseUrl,
      model: model ?? this.model,
      temperature: temperature ?? this.temperature,
      contextLength: contextLength ?? this.contextLength,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'enabled': enabled,
        'baseUrl': normalizedBaseUrl,
        'model': model.trim().isEmpty ? defaultModel : model.trim(),
        'temperature': temperature,
        'contextLength': contextLength,
      };

  factory AiSettings.fromJson(Map<String, dynamic> json) {
    final rawTemp = json['temperature'];
    final temp = switch (rawTemp) {
      num() => rawTemp.toDouble().clamp(minTemperature, maxTemperature),
      _ => defaultTemperature,
    };
    final rawCtx = json['contextLength'];
    final ctx = switch (rawCtx) {
      int() => rawCtx.clamp(512, 32768),
      num() => rawCtx.toInt().clamp(512, 32768),
      _ => defaultContextLength,
    };
    final rawUrl = json['baseUrl'];
    final rawModel = json['model'];
    return AiSettings(
      enabled: json['enabled'] is bool ? json['enabled'] as bool : true,
      baseUrl: rawUrl is String && rawUrl.trim().isNotEmpty
          ? rawUrl.trim()
          : defaultBaseUrl,
      model: rawModel is String && rawModel.trim().isNotEmpty
          ? rawModel.trim()
          : defaultModel,
      temperature: temp,
      contextLength: ctx,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AiSettings &&
        other.enabled == enabled &&
        other.baseUrl == baseUrl &&
        other.model == model &&
        other.temperature == temperature &&
        other.contextLength == contextLength;
  }

  @override
  int get hashCode =>
      Object.hash(enabled, baseUrl, model, temperature, contextLength);
}
