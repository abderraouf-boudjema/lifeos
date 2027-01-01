import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lifeos/core/ai/ai_chat_controller.dart';
import 'package:lifeos/core/ai/ai_context_manager.dart';
import 'package:lifeos/core/ai/ai_conversation.dart';
import 'package:lifeos/core/ai/ai_message.dart';
import 'package:lifeos/core/ai/ai_service.dart';
import 'package:lifeos/core/ai/ai_settings.dart';
import 'package:lifeos/core/ai/ai_storage.dart';
import 'package:lifeos/core/ai/ai_tool_framework.dart';
import 'package:lifeos/core/ai/ollama_client.dart';
import 'package:lifeos/core/theme/app_theme.dart';
import 'package:lifeos/features/local_assistant/presentation/widgets/ai_chat_panel.dart';
import 'package:lifeos/features/local_assistant/presentation/widgets/ai_floating_button.dart';
import 'package:lifeos/features/local_assistant/presentation/widgets/ai_settings_section.dart';

class _FakeAiService implements AiService {
  _FakeAiService({
    this.ready = true,
    this.chunks = const [
      AiStreamChunk(delta: 'Hello '),
      AiStreamChunk(delta: 'from **LifeOS AI**!', done: true),
    ],
    this.chunkDelay = Duration.zero,
  });

  bool ready;
  List<AiStreamChunk> chunks;
  Duration chunkDelay;

  @override
  Future<AiConnectionCheckResult> checkConnection(AiSettings settings) async {
    if (!settings.enabled) {
      return const AiConnectionCheckResult(
        serverReachable: false,
        modelAvailable: false,
        errorMessage: 'Disabled',
      );
    }
    return ready
        ? AiConnectionCheckResult(
            serverReachable: true,
            modelAvailable: true,
            installedModels: [settings.model],
          )
        : const AiConnectionCheckResult(
            serverReachable: false,
            modelAvailable: false,
            errorMessage: 'Ollama offline',
            errorHint: 'Run ollama serve',
          );
  }

  @override
  Stream<AiStreamChunk> streamChat({
    required AiSettings settings,
    required List<AiMessage> messages,
    AiCancellationToken? cancellationToken,
  }) async* {
    for (final chunk in chunks) {
      if (cancellationToken?.isCancelled == true) return;
      if (chunkDelay > Duration.zero) {
        await Future<void>.delayed(chunkDelay);
      }
      if (cancellationToken?.isCancelled == true) return;
      yield chunk;
    }
  }
}

void main() {
  group('AiSettings', () {
    test('defaults to local Ollama qwen2.5:1.5b and round-trips JSON', () {
      const defaults = AiSettings();
      expect(defaults.baseUrl, 'http://localhost:11434');
      expect(defaults.model, 'qwen2.5:1.5b');
      expect(defaults.isLocalAddress, isTrue);
      expect(defaults.validateBaseUrl(), isNull);

      final custom = defaults.copyWith(
        baseUrl: 'http://10.0.2.2:11434/',
        temperature: 0.9,
        contextLength: 8192,
      );
      expect(custom.normalizedBaseUrl, 'http://10.0.2.2:11434');
      expect(custom.isLocalAddress, isTrue);
      expect(AiSettings.fromJson(custom.toJson()), custom.copyWith(baseUrl: 'http://10.0.2.2:11434'));
      expect(
        const AiSettings(baseUrl: 'ftp://invalid').validateBaseUrl(),
        isNotNull,
      );
    });
  });

  group('OllamaClient', () {
    test('lists installed models and matches tags', () async {
      final client = OllamaClient(
        clientFactory: () => MockClient((request) async {
          expect(request.url.path, '/api/tags');
          return http.Response(
            jsonEncode({
              'models': [
                {
                  'name': 'qwen2.5:1.5b',
                  'size': 986061892,
                  'details': {
                    'parameter_size': '1.5B',
                    'quantization_level': 'Q4_K_M',
                  },
                },
              ],
            }),
            200,
          );
        }),
      );

      final models = await client.listModels(baseUrl: 'http://localhost:11434');
      expect(models, hasLength(1));
      expect(models.single.matches('qwen2.5:1.5b'), isTrue);
      expect(models.single.matches('llama3'), isFalse);
    });

    test('streams NDJSON chat chunks progressively', () async {
      final ndjson = [
        jsonEncode({'message': {'content': 'Focus '}, 'done': false}),
        jsonEncode({'message': {'content': 'first.'}, 'done': false}),
        jsonEncode({'message': {'content': ''}, 'done': true, 'done_reason': 'stop'}),
      ].join('\n');

      final client = OllamaClient(
        clientFactory: () => MockClient.streaming((request, bodyStream) async {
          expect(request.method, 'POST');
          expect(request.url.path, '/api/chat');
          final body = await bodyStream.bytesToString();
          final parsed = jsonDecode(body) as Map<String, dynamic>;
          expect(parsed['model'], 'qwen2.5:1.5b');
          expect(parsed['stream'], isTrue);
          return http.StreamedResponse(
            Stream.value(utf8.encode(ndjson)),
            200,
          );
        }),
      );

      final chunks = await client
          .streamChat(
            settings: const AiSettings(),
            messages: [
              AiMessage(
                id: '1',
                role: AiMessageRole.user,
                content: 'Help me organize my day.',
                createdAt: DateTime.utc(2026, 12, 31),
              ),
            ],
          )
          .toList();

      expect(chunks.map((c) => c.delta).join(), 'Focus first.');
      expect(chunks.last.done, isTrue);
    });

    test('maps HTTP 404 to actionable modelNotFound error', () async {
      final client = OllamaClient(
        clientFactory: () => MockClient.streaming((_, _) async {
          return http.StreamedResponse(
            Stream.value(utf8.encode('{"error":"model not found"}')),
            404,
          );
        }),
      );

      expect(
        () => client
            .streamChat(
              settings: const AiSettings(),
              messages: [
                AiMessage(
                  id: '1',
                  role: AiMessageRole.user,
                  content: 'Hi',
                  createdAt: DateTime.utc(2026, 12, 31),
                ),
              ],
            )
            .toList(),
        throwsA(
          isA<AiException>().having(
            (e) => e.kind,
            'kind',
            AiErrorKind.modelNotFound,
          ),
        ),
      );
    });

    test('handles malformed streaming JSON and interrupted streams', () async {
      final badClient = OllamaClient(
        clientFactory: () => MockClient.streaming((_, _) async {
          return http.StreamedResponse(
            Stream.value(utf8.encode('{not valid json\n')),
            200,
          );
        }),
      );

      expect(
        () => badClient
            .streamChat(settings: const AiSettings(), messages: const [])
            .toList(),
        throwsA(
          isA<AiException>().having(
            (e) => e.kind,
            'kind',
            AiErrorKind.invalidResponse,
          ),
        ),
      );

      final truncatedClient = OllamaClient(
        clientFactory: () => MockClient.streaming((_, _) async {
          return http.StreamedResponse(
            Stream.value(
              utf8.encode('${jsonEncode({'message': {'content': 'Hi'}, 'done': false})}\n'),
            ),
            200,
          );
        }),
      );

      expect(
        () => truncatedClient
            .streamChat(settings: const AiSettings(), messages: const [])
            .toList(),
        throwsA(
          isA<AiException>().having(
            (e) => e.kind,
            'kind',
            AiErrorKind.streamInterrupted,
          ),
        ),
      );
    });
  });

  group('FileAiStorage & models', () {
    test('persists settings and conversations locally as JSON', () async {
      final tempDir = await Directory.systemTemp.createTemp('lifeos_ai_test');
      addTearDown(() => tempDir.delete(recursive: true));

      final storage = FileAiStorage(directoryProvider: () async => tempDir);
      const settings = AiSettings(model: 'qwen2.5:1.5b', temperature: 0.4);
      await storage.saveSettings(settings);
      expect(await storage.loadSettings(), settings);

      final conv = AiConversation(
        id: 'c1',
        title: AiConversation.titleFromPrompt('Help me organize my day.'),
        createdAt: DateTime.utc(2026, 12, 31),
        updatedAt: DateTime.utc(2026, 12, 31),
        messages: [
          AiMessage(
            id: 'm1',
            role: AiMessageRole.user,
            content: 'Help me organize my day.',
            createdAt: DateTime.utc(2026, 12, 31),
          ),
        ],
      );
      await storage.saveConversations([conv]);
      final reloaded = await storage.loadConversations();
      expect(reloaded, hasLength(1));
      expect(reloaded.single.messages.single.content, 'Help me organize my day.');

      await storage.clearConversations();
      expect(await storage.loadConversations(), isEmpty);
    });
  });

  group('ContextManager & ToolRegistry', () {
    test('includes authorized app context and blocks unauthorized health', () async {
      final manager = AiContextManager(
        providers: [
          BasicAppContextProvider(
            nowProvider: () => DateTime.utc(2026, 12, 31, 10, 0),
            activeRouteLabelProvider: () => 'Goals',
          ),
          _StaticContextProvider(AiContextModule.health, 'Private Health Data'),
        ],
      );

      final prompt = await manager.buildSystemPrompt(userQuery: 'review');
      expect(prompt, contains('Active screen: Goals'));
      expect(prompt, isNot(contains('Private Health Data')));
    });

    test('tool execution is disabled by default and validates arguments', () {
      final registry = AiToolRegistry();
      registry.register(
        const AiToolDefinition(
          name: 'create_task',
          description: 'Create a task',
          permission: AiToolPermission.requiresConfirmation,
          parametersSchema: {
            'type': 'object',
            'required': ['title'],
          },
        ),
      );

      expect(
        registry
            .validate(const AiToolInvocation(toolName: 'create_task', arguments: {'title': 'Read'}))
            .isValid,
        isFalse,
      );

      registry.executionEnabled = true;
      expect(
        registry
            .validate(const AiToolInvocation(toolName: 'create_task', arguments: {}))
            .isValid,
        isFalse,
      );
      expect(
        registry
            .validate(const AiToolInvocation(toolName: 'create_task', arguments: {'title': 'Read'}))
            .isValid,
        isTrue,
      );
    });
  });

  group('AiChatController', () {
    test('streams replies, persists history, supports retry and clear', () async {
      final storage = InMemoryAiStorage();
      final fake = _FakeAiService();
      final container = ProviderContainer(
        overrides: [
          aiStorageProvider.overrideWithValue(storage),
          aiServiceProvider.overrideWithValue(fake),
        ],
      );
      addTearDown(container.dispose);

      await container.read(aiChatControllerProvider.notifier).sendMessage('Hi!');
      final state = container.read(aiChatControllerProvider);
      expect(state.messages, hasLength(2));
      expect(state.messages.last.content, 'Hello from **LifeOS AI**!');
      expect(await storage.loadConversations(), hasLength(1));

      await container.read(aiChatControllerProvider.notifier).clearHistory();
      expect(container.read(aiChatControllerProvider).messages, isEmpty);
      expect(await storage.loadConversations(), isEmpty);
    });

    test('stopGeneration preserves streamed partial output', () async {
      final storage = InMemoryAiStorage();
      final fake = _FakeAiService(
        chunkDelay: const Duration(milliseconds: 40),
        chunks: const [
          AiStreamChunk(delta: 'Part 1 '),
          AiStreamChunk(delta: 'Part 2 '),
          AiStreamChunk(delta: 'Part 3', done: true),
        ],
      );
      final container = ProviderContainer(
        overrides: [
          aiStorageProvider.overrideWithValue(storage),
          aiServiceProvider.overrideWithValue(fake),
        ],
      );
      addTearDown(container.dispose);

      final future = container
          .read(aiChatControllerProvider.notifier)
          .sendMessage('Long answer');
      await Future<void>.delayed(const Duration(milliseconds: 65));
      container.read(aiChatControllerProvider.notifier).stopGeneration();
      await future;

      final state = container.read(aiChatControllerProvider);
      expect(state.isGenerating, isFalse);
      expect(state.messages.last.content, contains('Part 1'));
      expect(state.messages.last.isStreaming, isFalse);
    });
  });

  group('LifeOS AI widgets', () {
    testWidgets('empty state shows welcome message and suggested prompts', (
      tester,
    ) async {
      final storage = InMemoryAiStorage();
      final fake = _FakeAiService(ready: true);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            aiStorageProvider.overrideWithValue(storage),
            aiServiceProvider.overrideWithValue(fake),
          ],
          child: MaterialApp(
            theme: LifeOsTheme.dark(),
            home: const Scaffold(
              body: SizedBox(
                width: 440,
                height: 680,
                child: AiChatPanel(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(AiChatPanel.welcomeMessage), findsOneWidget);
      for (final prompt in AiChatPanel.suggestedPrompts) {
        expect(find.text(prompt), findsOneWidget);
      }

      // Tap a suggested prompt and verify streaming output renders.
      await tester.tap(find.text('Help me organize my day.'));
      await tester.pumpAndSettle();
      expect(find.textContaining('from'), findsWidgets);
    });

    testWidgets('floating button hides when disabled and renders when enabled', (
      tester,
    ) async {
      final disabledStorage = InMemoryAiStorage(
        initialSettings: const AiSettings(enabled: false),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            aiStorageProvider.overrideWithValue(disabledStorage),
            aiServiceProvider.overrideWithValue(_FakeAiService(ready: false)),
          ],
          child: MaterialApp(
            theme: LifeOsTheme.dark(),
            home: Scaffold(body: AiFloatingButton(onPressed: () {})),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(Tooltip), findsNothing);

      final enabledStorage = InMemoryAiStorage();
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            aiStorageProvider.overrideWithValue(enabledStorage),
            aiServiceProvider.overrideWithValue(_FakeAiService(ready: true)),
          ],
          child: MaterialApp(
            theme: LifeOsTheme.dark(),
            home: Scaffold(body: AiFloatingButton(onPressed: () {})),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(Tooltip), findsOneWidget);
    });

    testWidgets('settings section renders local privacy and config controls', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            aiStorageProvider.overrideWithValue(InMemoryAiStorage()),
            aiServiceProvider.overrideWithValue(_FakeAiService(ready: true)),
          ],
          child: MaterialApp(
            theme: LifeOsTheme.dark(),
            home: const Scaffold(
              body: SingleChildScrollView(child: AiSettingsSection()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('LifeOS AI (local Ollama)'), findsOneWidget);
      expect(find.text('Ollama server address'), findsOneWidget);
      expect(find.text('Selected model'), findsOneWidget);
      expect(find.text('Save & test connection'), findsOneWidget);
      expect(find.text('Local-first privacy'), findsOneWidget);
      expect(find.text('Android networking guide'), findsOneWidget);
    });
  });
}

class _StaticContextProvider implements AiContextProvider {
  _StaticContextProvider(this.module, this.text);

  @override
  final AiContextModule module;
  final String text;

  @override
  Future<AiContextSlice?> provideContext({
    required String userQuery,
    int maxCharacters = 600,
  }) async {
    return AiContextSlice(
      module: module,
      heading: module.name,
      content: text,
    );
  }
}
