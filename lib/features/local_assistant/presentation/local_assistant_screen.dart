import 'package:flutter/material.dart';

import '../../../core/theme/design_tokens.dart';
import 'widgets/ai_chat_panel.dart';

/// Full-page route hosting the shared [AiChatPanel].
///
/// The primary entry point is the persistent global floating button inside
/// `AppShell`; this screen simply reuses the same widget without duplicating
/// any inference or UI logic.
class LocalAssistantScreen extends StatelessWidget {
  const LocalAssistantScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 880),
        child: Padding(
          padding: const EdgeInsets.all(LifeOsTokens.spaceMd),
          child: ClipRRect(
            borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusXl),
            child: const AiChatPanel(showBorder: true),
          ),
        ),
      ),
    );
  }
}
