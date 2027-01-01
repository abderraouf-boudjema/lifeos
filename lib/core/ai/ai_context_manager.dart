import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

/// Identifiers for LifeOS modules that can opt in to supplying bounded context
/// to LifeOS AI. Health and other sensitive data are opt-in only.
enum AiContextModule {
  app,
  dashboard,
  goals,
  tasks,
  calendar,
  habits,
  projects,
  studyCenter,
  quran,
  prayer,
  health,
  knowledgeBase,
  monthlyReviews;

  /// Sensitive modules stay off unless explicitly authorized by the user.
  bool get requiresExplicitConsent => this == AiContextModule.health;
}

/// Bounded context fragment contributed by a single module provider.
@immutable
class AiContextSlice {
  const AiContextSlice({
    required this.module,
    required this.heading,
    required this.content,
    this.priority = 0,
  });

  final AiContextModule module;
  final String heading;
  final String content;
  final int priority;
}

/// Controlled interface implemented by each LifeOS module that exposes
/// summarized, privacy-scoped context (never a raw database dump).
abstract interface class AiContextProvider {
  AiContextModule get module;

  /// Builds a concise, human-readable summary capped to [maxCharacters].
  /// Returns `null` when the module has nothing relevant to contribute.
  Future<AiContextSlice?> provideContext({
    required String userQuery,
    int maxCharacters = 600,
  });
}

/// Registry that collects authorized [AiContextProvider] slices within a
/// strict character budget and wraps them into the system prompt.
class AiContextManager {
  AiContextManager({
    List<AiContextProvider> providers = const [],
    Set<AiContextModule> authorizedModules = const {
      AiContextModule.app,
    },
    this.maxTotalCharacters = 2400,
  })  : _providers = List<AiContextProvider>.from(providers),
        _authorizedModules = Set<AiContextModule>.from(authorizedModules);

  final List<AiContextProvider> _providers;
  final Set<AiContextModule> _authorizedModules;
  final int maxTotalCharacters;

  List<AiContextProvider> get providers =>
      List<AiContextProvider>.unmodifiable(_providers);

  Set<AiContextModule> get authorizedModules =>
      Set<AiContextModule>.unmodifiable(_authorizedModules);

  void registerProvider(AiContextProvider provider) {
    _providers.removeWhere((p) => p.module == provider.module);
    _providers.add(provider);
  }

  void setModuleAuthorized(AiContextModule module, bool authorized) {
    if (authorized) {
      _authorizedModules.add(module);
    } else {
      _authorizedModules.remove(module);
    }
  }

  /// Composes the base system prompt plus any authorized context slices.
  Future<String> buildSystemPrompt({required String userQuery}) async {
    final buffer = StringBuffer()
      ..writeln(
        'You are LifeOS AI, a calm, concise, privacy-first personal assistant '
        'running locally inside the LifeOS app.',
      )
      ..writeln(
        'Help the user organize their day, reflect on goals, summarize study '
        'progress, and think clearly. Never invent personal records you were '
        'not given. Use clean Markdown (and LaTeX with \$...\$ or \$\$...\$\$ '
        'when math helps).',
      );

    final slices = <AiContextSlice>[];
    for (final provider in _providers) {
      if (!_authorizedModules.contains(provider.module)) continue;
      if (provider.module.requiresExplicitConsent &&
          !_authorizedModules.contains(provider.module)) {
        continue;
      }
      try {
        final slice = await provider.provideContext(
          userQuery: userQuery,
          maxCharacters: 600,
        );
        if (slice != null && slice.content.trim().isNotEmpty) {
          slices.add(slice);
        }
      } catch (_) {
        // One failing context provider must never break chat generation.
      }
    }

    if (slices.isNotEmpty) {
      slices.sort((a, b) => b.priority.compareTo(a.priority));
      buffer
        ..writeln()
        ..writeln('Authorized local context:');

      var used = 0;
      for (final slice in slices) {
        final remaining = maxTotalCharacters - used;
        if (remaining <= 40) break;
        final text = slice.content.trim();
        final clipped =
            text.length <= remaining ? text : '${text.substring(0, remaining)}…';
        buffer
          ..writeln('[${slice.heading}]')
          ..writeln(clipped);
        used += clipped.length;
      }
    }

    return buffer.toString().trim();
  }
}

/// Basic application context provider shipped in the initial integration.
/// Supplies only non-sensitive metadata (active screen, local date/time).
class BasicAppContextProvider implements AiContextProvider {
  BasicAppContextProvider({
    required this.nowProvider,
    required this.activeRouteLabelProvider,
  });

  final DateTime Function() nowProvider;
  final String Function() activeRouteLabelProvider;

  @override
  AiContextModule get module => AiContextModule.app;

  @override
  Future<AiContextSlice?> provideContext({
    required String userQuery,
    int maxCharacters = 600,
  }) async {
    final now = nowProvider().toLocal();
    final routeLabel = activeRouteLabelProvider();
    final content = StringBuffer()
      ..writeln('Local time: ${DateFormat('EEEE, yyyy-MM-dd HH:mm').format(now)}')
      ..writeln('Active screen: $routeLabel')
      ..writeln('Available modules: Dashboard, Goals, Tasks, Calendar, Habits, '
          'Projects, Study Center, Quran, Prayer, Health, Academic Vault, '
          'Monthly Reviews.')
      ..writeln(
        'Note: Live module records are not attached yet; ask the user to '
        'share details if they want specifics reviewed.',
      );
    final text = content.toString().trim();
    return AiContextSlice(
      module: module,
      heading: 'LifeOS App Context',
      content: text.length <= maxCharacters
          ? text
          : text.substring(0, maxCharacters),
      priority: 100,
    );
  }
}
