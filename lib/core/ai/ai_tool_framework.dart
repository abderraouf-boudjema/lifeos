import 'package:flutter/foundation.dart';

/// Permission tier controlling whether a tool can ever run automatically.
enum AiToolPermission {
  /// Read-only lookup (still subject to module authorization).
  readOnly,

  /// Creates or modifies local data; requires explicit user confirmation.
  requiresConfirmation,

  /// Deletes, archives, or mutates locked records; always requires explicit
  /// confirmation and clear preview.
  destructive,
}

/// Declarative definition of a controlled LifeOS tool.
///
/// NOTE: Tool definitions live separately from chat generation so model text
/// can never execute database operations directly. Future module actions
/// (tasks, calendar time blocks, goals, notes, study reviews) plug in here
/// with strict validation and user-confirmation gates.
@immutable
class AiToolDefinition {
  const AiToolDefinition({
    required this.name,
    required this.description,
    required this.permission,
    required this.parametersSchema,
    this.requiresUserConfirmation = true,
  });

  final String name;
  final String description;
  final AiToolPermission permission;
  final Map<String, dynamic> parametersSchema;
  final bool requiresUserConfirmation;
}

/// A validated tool call request awaiting explicit permission / confirmation.
@immutable
class AiToolInvocation {
  const AiToolInvocation({
    required this.toolName,
    required this.arguments,
  });

  final String toolName;
  final Map<String, dynamic> arguments;
}

/// Outcome of validating a tool request against registered definitions.
@immutable
class AiToolValidationResult {
  const AiToolValidationResult._({
    required this.isValid,
    this.definition,
    this.error,
  });

  const AiToolValidationResult.valid(AiToolDefinition def)
      : this._(isValid: true, definition: def);

  const AiToolValidationResult.invalid(String message)
      : this._(isValid: false, error: message);

  final bool isValid;
  final AiToolDefinition? definition;
  final String? error;
}

/// Registry enforcing separation between conversation generation, request
/// validation, and user-approved execution.
class AiToolRegistry {
  final Map<String, AiToolDefinition> _definitions = {};

  /// Global kill-switch: stays `false` until tool execution UX and explicit
  /// confirmation dialogs are enabled for the selected model.
  bool executionEnabled = false;

  List<AiToolDefinition> get definitions =>
      List<AiToolDefinition>.unmodifiable(_definitions.values);

  void register(AiToolDefinition definition) {
    _definitions[definition.name] = definition;
  }

  /// Validates that [invocation] references a registered tool and has all
  /// required parameters before it can even be shown to the user.
  AiToolValidationResult validate(AiToolInvocation invocation) {
    if (!executionEnabled) {
      return const AiToolValidationResult.invalid(
        'Tool execution is currently disabled in LifeOS AI.',
      );
    }
    final def = _definitions[invocation.toolName];
    if (def == null) {
      return AiToolValidationResult.invalid(
        'Unknown or disallowed tool "${invocation.toolName}".',
      );
    }
    final requiredFields = def.parametersSchema['required'];
    if (requiredFields is List) {
      for (final key in requiredFields) {
        if (key is String && !invocation.arguments.containsKey(key)) {
          return AiToolValidationResult.invalid(
            'Missing required argument "$key" for ${def.name}.',
          );
        }
      }
    }
    return AiToolValidationResult.valid(def);
  }
}
