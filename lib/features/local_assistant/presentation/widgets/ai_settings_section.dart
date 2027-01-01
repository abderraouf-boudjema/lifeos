import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/ai/ai_chat_controller.dart';
import '../../../../core/ai/ai_settings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/lifeos_widgets.dart';

/// LifeOS AI configuration card integrated into the existing Settings screen.
class AiSettingsSection extends ConsumerStatefulWidget {
  const AiSettingsSection({super.key});

  @override
  ConsumerState<AiSettingsSection> createState() => _AiSettingsSectionState();
}

class _AiSettingsSectionState extends ConsumerState<AiSettingsSection> {
  final TextEditingController _urlController = TextEditingController();
  final TextEditingController _modelController = TextEditingController();
  bool _syncedControllers = false;
  bool _testing = false;
  String? _feedback;
  bool _feedbackIsError = false;

  @override
  void dispose() {
    _urlController.dispose();
    _modelController.dispose();
    super.dispose();
  }

  void _syncOnce(AiSettings settings) {
    if (_syncedControllers) return;
    _syncedControllers = true;
    _urlController.text = settings.baseUrl;
    _modelController.text = settings.model;
  }

  Future<void> _saveAndTest() async {
    final notifier = ref.read(aiSettingsProvider.notifier);
    final current = ref.read(aiSettingsProvider);
    final next = current.copyWith(
      baseUrl: _urlController.text.trim().isEmpty
          ? AiSettings.defaultBaseUrl
          : _urlController.text.trim(),
      model: _modelController.text.trim().isEmpty
          ? AiSettings.defaultModel
          : _modelController.text.trim(),
    );

    final urlErr = next.validateBaseUrl();
    if (urlErr != null) {
      setState(() {
        _feedback = urlErr;
        _feedbackIsError = true;
      });
      return;
    }

    setState(() {
      _testing = true;
      _feedback = null;
    });
    await notifier.updateSettings(next);
    final result = await ref
        .read(aiConnectionProvider.notifier)
        .checkConnection(overrideSettings: next);
    if (!mounted) return;
    setState(() {
      _testing = false;
      _feedbackIsError = !result.isReady;
      _feedback = result.isReady
          ? 'Connected to ${next.normalizedBaseUrl} · ${next.model} is ready.'
          : (result.errorHint == null
              ? result.errorMessage
              : '${result.errorMessage} ${result.errorHint}');
    });
  }

  Future<void> _confirmClearHistory() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => CustomDialog(
        title: 'Clear AI conversation history?',
        subtitle: 'Removes all locally saved LifeOS AI chats.',
        icon: LifeOsIcons.delete,
        maxWidth: 420,
        actions: [
          SecondaryButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          PrimaryButton(
            color: LifeOsTokens.error,
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Clear history'),
          ),
        ],
        child: const Text(
          'This action cannot be undone. Your tasks, goals, notes, and other '
          'LifeOS data will not be affected.',
        ),
      ),
    );
    if (confirmed == true && mounted) {
      await ref.read(aiChatControllerProvider.notifier).clearHistory();
      setState(() {
        _feedback = 'AI conversation history cleared.';
        _feedbackIsError = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(aiSettingsProvider);
    final connection = ref.watch(aiConnectionProvider);
    final chat = ref.watch(aiChatControllerProvider);
    final surfaces = LifeOsSurfaceColors.of(context);
    final theme = Theme.of(context);

    _syncOnce(settings);

    final statusColor = switch (connection.status) {
      AiConnectionStatus.connected => LifeOsTokens.success,
      AiConnectionStatus.connecting => LifeOsTokens.warning,
      AiConnectionStatus.disconnected || AiConnectionStatus.disabled =>
        LifeOsTokens.textMuted,
    };

    return DashboardCard(
      title: 'LifeOS AI (local Ollama)',
      subtitle: 'Private on-device assistant · ${connection.status.label}',
      icon: LifeOsIcons.sparkles,
      iconColor: LifeOsTokens.secondary,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Enable LifeOS AI',
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Shows the floating chat button across LifeOS modules.',
                      style: LifeOsTokens.caption(
                        color: surfaces.textMuted,
                        size: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: settings.enabled,
                onChanged: (value) async {
                  await ref.read(aiSettingsProvider.notifier).setEnabled(value);
                  if (value && mounted) {
                    await ref
                        .read(aiConnectionProvider.notifier)
                        .checkConnection();
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          // Status badge row
          Container(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: 12,
              vertical: 9,
            ),
            decoration: BoxDecoration(
              color: surfaces.cardElevated,
              borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusMd),
              border: Border.all(color: surfaces.subtleBorder),
            ),
            child: Row(
              children: [
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: statusColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Status: ${connection.status.label} · Model: ${settings.model}',
                    style: LifeOsTokens.caption(
                      color: theme.colorScheme.onSurface,
                      weight: LifeOsTokens.weightMedium,
                      size: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          TextField(
            controller: _urlController,
            decoration: const InputDecoration(
              labelText: 'Ollama server address',
              hintText: AiSettings.defaultBaseUrl,
            ),
          ),
          const SizedBox(height: LifeOsTokens.spaceSm),
          TextField(
            controller: _modelController,
            decoration: const InputDecoration(
              labelText: 'Selected model',
              hintText: AiSettings.defaultModel,
            ),
          ),
          if (connection.installedModels.isNotEmpty) ...[
            const SizedBox(height: LifeOsTokens.spaceSm),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final name in connection.installedModels)
                  LifeOsFilterChip(
                    label: name,
                    selected: settings.model == name,
                    onSelected: (_) {
                      _modelController.text = name;
                      ref.read(aiSettingsProvider.notifier).setModel(name);
                    },
                  ),
              ],
            ),
          ],
          const SizedBox(height: LifeOsTokens.spaceMd),
          Row(
            children: [
              Text(
                'Temperature',
                style: LifeOsTokens.label(
                  color: theme.colorScheme.onSurface,
                ),
              ),
              const Spacer(),
              Text(
                settings.temperature.toStringAsFixed(2),
                style: LifeOsTokens.caption(color: surfaces.textMuted),
              ),
            ],
          ),
          Slider(
            value: settings.temperature,
            min: AiSettings.minTemperature,
            max: AiSettings.maxTemperature,
            divisions: 15,
            onChanged: (value) =>
                ref.read(aiSettingsProvider.notifier).setTemperature(value),
          ),
          const SizedBox(height: LifeOsTokens.spaceSm),
          Text(
            'Context length (tokens)',
            style: LifeOsTokens.label(color: theme.colorScheme.onSurface),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final preset in AiSettings.contextLengthPresets)
                LifeOsFilterChip(
                  label: '$preset',
                  selected: settings.contextLength == preset,
                  onSelected: (_) => ref
                      .read(aiSettingsProvider.notifier)
                      .setContextLength(preset),
                ),
            ],
          ),
          if (_feedback != null) ...[
            const SizedBox(height: LifeOsTokens.spaceMd),
            Text(
              _feedback!,
              style: LifeOsTokens.caption(
                color: _feedbackIsError ? surfaces.error : surfaces.success,
                size: 11.5,
              ),
            ),
          ],
          const SizedBox(height: LifeOsTokens.spaceMd),
          Wrap(
            spacing: LifeOsTokens.spaceSm,
            runSpacing: LifeOsTokens.spaceSm,
            children: [
              PrimaryButton(
                onPressed: _testing ? null : _saveAndTest,
                isLoading: _testing,
                icon: LifeOsIcons.refresh,
                child: const Text('Save & test connection'),
              ),
              SecondaryButton(
                onPressed: chat.conversations.isEmpty && chat.messages.isEmpty
                    ? null
                    : _confirmClearHistory,
                icon: LifeOsIcons.delete,
                child: Text(
                  chat.conversations.isEmpty
                      ? 'Clear history'
                      : 'Clear history (${chat.conversations.length})',
                ),
              ),
            ],
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          Container(
            padding: const EdgeInsetsDirectional.all(12),
            decoration: BoxDecoration(
              color: surfaces.success.withValues(alpha: 0.06),
              borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusMd),
              border: Border.all(
                color: surfaces.success.withValues(alpha: 0.22),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      LifeOsIcons.shieldCheck,
                      size: 14,
                      color: surfaces.success,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Local-first privacy',
                      style: LifeOsTokens.label(
                        color: theme.colorScheme.onSurface,
                        weight: LifeOsTokens.weightSemibold,
                        size: 12,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'All prompts and replies are sent directly to your configured '
                  'Ollama server and saved locally on this device. LifeOS never '
                  'sends AI conversations to cloud services or external accounts.',
                  style: LifeOsTokens.caption(
                    color: surfaces.textMuted,
                    size: 11.2,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: LifeOsTokens.spaceSm),
          Material(
            type: MaterialType.transparency,
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(bottom: 8),
              title: Text(
                'Android networking guide',
                style: LifeOsTokens.label(
                  color: theme.colorScheme.onSurfaceVariant,
                  size: 12,
                ),
              ),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    AiSettings.androidNetworkingNote,
                    style: LifeOsTokens.caption(
                      color: surfaces.textMuted,
                      size: 11.2,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
