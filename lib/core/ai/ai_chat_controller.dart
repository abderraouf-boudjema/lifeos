import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/core_providers.dart';
import 'ai_context_manager.dart';
import 'ai_conversation.dart';
import 'ai_message.dart';
import 'ai_service.dart';
import 'ai_settings.dart';
import 'ai_storage.dart';
import 'ai_tool_framework.dart';
import 'ollama_client.dart';

/// Immutable snapshot of connection status and installed models.
@immutable
class AiConnectionState {
  const AiConnectionState({
    this.status = AiConnectionStatus.disconnected,
    this.installedModels = const [],
    this.errorMessage,
    this.errorHint,
    this.lastCheckedAt,
  });

  final AiConnectionStatus status;
  final List<String> installedModels;
  final String? errorMessage;
  final String? errorHint;
  final DateTime? lastCheckedAt;

  bool get isReady => status == AiConnectionStatus.connected;

  AiConnectionState copyWith({
    AiConnectionStatus? status,
    List<String>? installedModels,
    String? errorMessage,
    String? errorHint,
    bool clearError = false,
    DateTime? lastCheckedAt,
  }) {
    return AiConnectionState(
      status: status ?? this.status,
      installedModels: installedModels ?? this.installedModels,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      errorHint: clearError ? null : (errorHint ?? this.errorHint),
      lastCheckedAt: lastCheckedAt ?? this.lastCheckedAt,
    );
  }
}

/// Manages persistent [AiSettings].
class AiSettingsController extends Notifier<AiSettings> {
  bool _loaded = false;

  @override
  AiSettings build() {
    if (!_loaded) {
      _loaded = true;
      Future.microtask(_load);
    }
    return const AiSettings();
  }

  Future<void> _load() async {
    final storage = ref.read(aiStorageProvider);
    final loaded = await storage.loadSettings();
    if (!ref.mounted) return;
    state = loaded;
    if (!loaded.enabled) {
      ref.read(aiConnectionProvider.notifier).markDisabled();
    }
  }

  Future<void> updateSettings(AiSettings next) async {
    state = next;
    await ref.read(aiStorageProvider).saveSettings(next);
    if (!ref.mounted) return;
    if (!next.enabled) {
      ref.read(aiChatControllerProvider.notifier).stopGeneration();
      ref.read(aiConnectionProvider.notifier).markDisabled();
    }
  }

  Future<void> setEnabled(bool enabled) =>
      updateSettings(state.copyWith(enabled: enabled));

  Future<void> setBaseUrl(String baseUrl) =>
      updateSettings(state.copyWith(baseUrl: baseUrl.trim()));

  Future<void> setModel(String model) =>
      updateSettings(state.copyWith(model: model.trim()));

  Future<void> setTemperature(double temperature) => updateSettings(
        state.copyWith(
          temperature: temperature.clamp(
            AiSettings.minTemperature,
            AiSettings.maxTemperature,
          ),
        ),
      );

  Future<void> setContextLength(int contextLength) =>
      updateSettings(state.copyWith(contextLength: contextLength));
}

/// Tracks availability of the configured local AI backend and model.
class AiConnectionController extends Notifier<AiConnectionState> {
  int _checkNonce = 0;

  @override
  AiConnectionState build() => const AiConnectionState();

  void markDisabled() {
    _checkNonce++;
    state = const AiConnectionState(
      status: AiConnectionStatus.disabled,
      errorMessage: 'LifeOS AI is disabled.',
      errorHint: 'Enable it in Settings → LifeOS AI to connect.',
    );
  }

  Future<AiConnectionCheckResult> checkConnection({
    AiSettings? overrideSettings,
  }) async {
    final AiSettings settings =
        overrideSettings ?? ref.read(aiSettingsProvider);
    if (!settings.enabled) {
      markDisabled();
      return const AiConnectionCheckResult(
        serverReachable: false,
        modelAvailable: false,
        errorMessage: 'LifeOS AI is disabled.',
        errorHint: 'Enable it in Settings → LifeOS AI to connect.',
      );
    }

    final nonce = ++_checkNonce;
    state = state.copyWith(
      status: AiConnectionStatus.connecting,
      clearError: true,
    );

    final service = ref.read(aiServiceProvider);
    final result = await service.checkConnection(settings);
    if (!ref.mounted || nonce != _checkNonce) return result;

    state = AiConnectionState(
      status: result.isReady
          ? AiConnectionStatus.connected
          : AiConnectionStatus.disconnected,
      installedModels: result.installedModels,
      errorMessage: result.errorMessage,
      errorHint: result.errorHint,
      lastCheckedAt: ref.read(clockProvider).nowUtc(),
    );
    return result;
  }
}

/// UI state for the LifeOS AI chat experience.
@immutable
class AiChatState {
  const AiChatState({
    required this.activeConversation,
    this.conversations = const [],
    this.isGenerating = false,
    this.isOverlayOpen = false,
    this.isHydrated = false,
    this.lastError,
    this.lastErrorHint,
  });

  final AiConversation activeConversation;
  final List<AiConversation> conversations;
  final bool isGenerating;
  final bool isOverlayOpen;
  final bool isHydrated;
  final String? lastError;
  final String? lastErrorHint;

  List<AiMessage> get messages => activeConversation.messages;

  AiChatState copyWith({
    AiConversation? activeConversation,
    List<AiConversation>? conversations,
    bool? isGenerating,
    bool? isOverlayOpen,
    bool? isHydrated,
    String? lastError,
    String? lastErrorHint,
    bool clearError = false,
  }) {
    return AiChatState(
      activeConversation: activeConversation ?? this.activeConversation,
      conversations: conversations ?? this.conversations,
      isGenerating: isGenerating ?? this.isGenerating,
      isOverlayOpen: isOverlayOpen ?? this.isOverlayOpen,
      isHydrated: isHydrated ?? this.isHydrated,
      lastError: clearError ? null : (lastError ?? this.lastError),
      lastErrorHint: clearError ? null : (lastErrorHint ?? this.lastErrorHint),
    );
  }
}

/// Manages conversations, streaming generation, cancellation, and local storage.
class AiChatController extends Notifier<AiChatState> {
  StreamSubscription<AiStreamChunk>? _activeSubscription;
  AiCancellationToken? _cancellationToken;
  Completer<void>? _activeCompleter;
  bool _hydrated = false;

  @override
  AiChatState build() {
    ref.onDispose(() {
      _cancellationToken?.cancel();
      _activeSubscription?.cancel();
      final completer = _activeCompleter;
      if (completer != null && !completer.isCompleted) {
        completer.complete();
      }
      _activeCompleter = null;
    });

    final now = ref.read(clockProvider).nowUtc();
    final initial = _blankConversation(now);
    if (!_hydrated) {
      _hydrated = true;
      Future.microtask(_hydrate);
    }
    return AiChatState(activeConversation: initial);
  }

  AiConversation _blankConversation(DateTime nowUtc) => AiConversation(
        id: ref.read(idGeneratorProvider).nextId(),
        title: 'New conversation',
        createdAt: nowUtc,
        updatedAt: nowUtc,
      );

  Future<void> _hydrate() async {
    final storage = ref.read(aiStorageProvider);
    final loaded = await storage.loadConversations();
    if (!ref.mounted) return;
    if (loaded.isEmpty) {
      state = state.copyWith(isHydrated: true);
      return;
    }
    // Only replace the blank initial conversation if the user hasn't started
    // chatting yet while disk hydration completed.
    if (state.activeConversation.messages.isEmpty) {
      state = state.copyWith(
        conversations: loaded,
        activeConversation: loaded.first,
        isHydrated: true,
      );
    } else {
      state = state.copyWith(
        conversations: _upsertConversation(loaded, state.activeConversation),
        isHydrated: true,
      );
    }
  }

  void setOverlayOpen(bool open) {
    if (state.isOverlayOpen == open) return;
    state = state.copyWith(isOverlayOpen: open);
  }

  Future<void> sendMessage(String rawText) async {
    final text = rawText.trim();
    if (text.isEmpty || state.isGenerating) return;

    final settings = ref.read(aiSettingsProvider);
    if (!settings.enabled) {
      state = state.copyWith(
        lastError: 'LifeOS AI is currently disabled.',
        lastErrorHint: 'Enable it in Settings → LifeOS AI to chat.',
      );
      return;
    }

    final now = ref.read(clockProvider).nowUtc();
    final idGen = ref.read(idGeneratorProvider);

    final userMsg = AiMessage(
      id: idGen.nextId(),
      role: AiMessageRole.user,
      content: text,
      createdAt: now,
    );
    final assistantId = idGen.nextId();
    final placeholder = AiMessage(
      id: assistantId,
      role: AiMessageRole.assistant,
      content: '',
      createdAt: now,
      isStreaming: true,
      model: settings.model,
    );

    final previousConv = state.activeConversation;
    final nextTitle = previousConv.messages.isEmpty
        ? AiConversation.titleFromPrompt(text)
        : previousConv.title;
    final updatedConv = previousConv.copyWith(
      title: nextTitle,
      updatedAt: now,
      messages: [...previousConv.messages, userMsg, placeholder],
    );

    state = state.copyWith(
      activeConversation: updatedConv,
      conversations: _upsertConversation(state.conversations, updatedConv),
      isGenerating: true,
      clearError: true,
    );

    final systemPrompt = await ref
        .read(aiContextManagerProvider)
        .buildSystemPrompt(userQuery: text);

    if (!ref.mounted) return;

    // Exclude error bubbles from the API conversation history sent to Ollama.
    final apiMessages = <AiMessage>[
      AiMessage(
        id: 'sys',
        role: AiMessageRole.system,
        content: systemPrompt,
        createdAt: now,
      ),
      for (final m in updatedConv.messages)
        if (!m.isError && m.id != assistantId && m.content.trim().isNotEmpty) m,
    ];

    final token = AiCancellationToken();
    _cancellationToken = token;
    final buffer = StringBuffer();
    final completer = Completer<void>();
    _activeCompleter = completer;

    try {
      final stream = ref.read(aiServiceProvider).streamChat(
            settings: settings,
            messages: apiMessages,
            cancellationToken: token,
          );

      _activeSubscription = stream.listen(
        (chunk) {
          if (token.isCancelled || !ref.mounted) return;
          if (chunk.delta.isNotEmpty) {
            buffer.write(chunk.delta);
            _replaceMessage(
              assistantId,
              placeholder.copyWith(
                content: buffer.toString(),
                isStreaming: !chunk.done,
              ),
              persist: false,
            );
          }
        },
        onError: (Object err) {
          if (!ref.mounted || token.isCancelled) {
            if (!completer.isCompleted) completer.complete();
            return;
          }
          final aiErr = err is AiException
              ? err
              : AiException(
                  kind: AiErrorKind.unknown,
                  message: 'Unexpected AI error: $err',
                );
          final partial = buffer.toString().trim();
          _replaceMessage(
            assistantId,
            placeholder.copyWith(
              content: partial.isNotEmpty ? partial : aiErr.message,
              isStreaming: false,
              isError: true,
              errorHint: aiErr.hint,
            ),
            persist: true,
          );
          state = state.copyWith(
            isGenerating: false,
            lastError: aiErr.message,
            lastErrorHint: aiErr.hint,
          );
          if (aiErr.kind == AiErrorKind.connectionRefused ||
              aiErr.kind == AiErrorKind.modelNotFound) {
            ref.read(aiConnectionProvider.notifier).checkConnection();
          }
          if (!completer.isCompleted) completer.complete();
        },
        onDone: () {
          if (!ref.mounted) {
            if (!completer.isCompleted) completer.complete();
            return;
          }
          final finalText = buffer.toString();
          if (token.isCancelled) {
            if (finalText.trim().isEmpty) {
              _removeMessage(assistantId, persist: true);
            } else {
              _replaceMessage(
                assistantId,
                placeholder.copyWith(
                  content: finalText,
                  isStreaming: false,
                ),
                persist: true,
              );
            }
          } else {
            _replaceMessage(
              assistantId,
              placeholder.copyWith(
                content: finalText,
                isStreaming: false,
              ),
              persist: true,
            );
          }
          state = state.copyWith(isGenerating: false);
          if (!completer.isCompleted) completer.complete();
        },
        cancelOnError: true,
      );

      await completer.future;
    } finally {
      if (identical(_cancellationToken, token)) {
        _cancellationToken = null;
        _activeSubscription = null;
      }
      if (identical(_activeCompleter, completer)) {
        _activeCompleter = null;
      }
      if (ref.mounted && state.isGenerating) {
        state = state.copyWith(isGenerating: false);
      }
    }
  }

  /// Immediately stops the active token stream and preserves any partial text.
  void stopGeneration() {
    if (!state.isGenerating && _cancellationToken == null) return;
    final token = _cancellationToken;
    _cancellationToken = null;
    token?.cancel();
    _activeSubscription?.cancel();
    _activeSubscription = null;
    final completer = _activeCompleter;
    _activeCompleter = null;
    if (completer != null && !completer.isCompleted) {
      completer.complete();
    }

    final messages = state.activeConversation.messages;
    if (messages.isNotEmpty && messages.last.isStreaming) {
      final last = messages.last;
      if (last.content.trim().isEmpty) {
        _removeMessage(last.id, persist: true);
      } else {
        _replaceMessage(
          last.id,
          last.copyWith(isStreaming: false),
          persist: true,
        );
      }
    }
    state = state.copyWith(isGenerating: false);
  }

  /// Retries the latest user message (removing any trailing error bubble first).
  Future<void> retryLastMessage() async {
    if (state.isGenerating) return;
    final messages = List<AiMessage>.from(state.activeConversation.messages);
    if (messages.isEmpty) return;

    while (messages.isNotEmpty && messages.last.isError) {
      messages.removeLast();
    }
    if (messages.isEmpty) return;
    final lastUserIndex = messages.lastIndexWhere((m) => m.isUser);
    if (lastUserIndex == -1) return;

    final prompt = messages[lastUserIndex].content;
    final trimmed = messages.sublist(0, lastUserIndex);
    final updated = state.activeConversation.copyWith(
      messages: trimmed,
      updatedAt: ref.read(clockProvider).nowUtc(),
    );
    state = state.copyWith(
      activeConversation: updated,
      conversations: _upsertConversation(state.conversations, updated),
      clearError: true,
    );
    await sendMessage(prompt);
  }

  /// Starts a fresh blank conversation while keeping previous ones persisted.
  void startNewConversation() {
    stopGeneration();
    final fresh = _blankConversation(ref.read(clockProvider).nowUtc());
    state = state.copyWith(
      activeConversation: fresh,
      clearError: true,
    );
  }

  /// Switches to a previously persisted conversation.
  void selectConversation(String conversationId) {
    stopGeneration();
    final match = state.conversations.where((c) => c.id == conversationId);
    if (match.isEmpty) return;
    state = state.copyWith(
      activeConversation: match.first,
      clearError: true,
    );
  }

  /// Permanently removes all locally persisted AI conversations.
  Future<void> clearHistory() async {
    stopGeneration();
    final fresh = _blankConversation(ref.read(clockProvider).nowUtc());
    state = state.copyWith(
      activeConversation: fresh,
      conversations: const [],
      clearError: true,
    );
    await ref.read(aiStorageProvider).clearConversations();
  }

  void _replaceMessage(
    String messageId,
    AiMessage replacement, {
    required bool persist,
  }) {
    final now = ref.read(clockProvider).nowUtc();
    final updatedMessages = [
      for (final m in state.activeConversation.messages)
        if (m.id == messageId) replacement else m,
    ];
    final updatedConv = state.activeConversation.copyWith(
      messages: updatedMessages,
      updatedAt: now,
    );
    final updatedList = _upsertConversation(state.conversations, updatedConv);
    state = state.copyWith(
      activeConversation: updatedConv,
      conversations: updatedList,
    );
    if (persist) {
      unawaited(ref.read(aiStorageProvider).saveConversations(updatedList));
    }
  }

  void _removeMessage(String messageId, {required bool persist}) {
    final now = ref.read(clockProvider).nowUtc();
    final updatedMessages = [
      for (final m in state.activeConversation.messages)
        if (m.id != messageId) m,
    ];
    final updatedConv = state.activeConversation.copyWith(
      messages: updatedMessages,
      updatedAt: now,
    );
    final updatedList = updatedMessages.isEmpty
        ? [
            for (final c in state.conversations)
              if (c.id != updatedConv.id) c,
          ]
        : _upsertConversation(state.conversations, updatedConv);
    state = state.copyWith(
      activeConversation: updatedConv,
      conversations: updatedList,
    );
    if (persist) {
      unawaited(ref.read(aiStorageProvider).saveConversations(updatedList));
    }
  }

  List<AiConversation> _upsertConversation(
    List<AiConversation> existing,
    AiConversation conv,
  ) {
    final list = [
      for (final item in existing)
        if (item.id != conv.id) item,
    ];
    list.insert(0, conv);
    // Keep local history bounded so the JSON file stays fast to read/write.
    if (list.length > 50) {
      list.removeRange(50, list.length);
    }
    return list;
  }
}

/// Holds the active screen label so [BasicAppContextProvider] stays lightweight.
class AiActiveRouteLabelNotifier extends Notifier<String> {
  @override
  String build() => 'Dashboard';

  void setLabel(String label) {
    if (state != label) state = label;
  }
}

// ── Providers ────────────────────────────────────────────────────────────────

final aiStorageProvider = Provider<AiStorage>((ref) => FileAiStorage());

final ollamaClientProvider = Provider<OllamaClient>((ref) => OllamaClient());

final aiServiceProvider = Provider<AiService>(
  (ref) => OllamaAiService(client: ref.watch(ollamaClientProvider)),
);

final aiActiveRouteLabelProvider =
    NotifierProvider<AiActiveRouteLabelNotifier, String>(
  AiActiveRouteLabelNotifier.new,
);

final aiContextManagerProvider = Provider<AiContextManager>((ref) {
  return AiContextManager(
    providers: [
      BasicAppContextProvider(
        nowProvider: () => ref.read(clockProvider).nowUtc(),
        activeRouteLabelProvider: () => ref.read(aiActiveRouteLabelProvider),
      ),
    ],
    authorizedModules: const {AiContextModule.app},
  );
});

final aiToolRegistryProvider = Provider<AiToolRegistry>(
  (ref) => AiToolRegistry(),
);

final aiSettingsProvider =
    NotifierProvider<AiSettingsController, AiSettings>(
  AiSettingsController.new,
);

final aiConnectionProvider =
    NotifierProvider<AiConnectionController, AiConnectionState>(
  AiConnectionController.new,
);

final aiChatControllerProvider =
    NotifierProvider<AiChatController, AiChatState>(
  AiChatController.new,
);
