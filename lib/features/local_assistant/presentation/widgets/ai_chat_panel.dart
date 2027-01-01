import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/ai/ai_chat_controller.dart';
import '../../../../core/ai/ai_settings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_buttons.dart';
import 'ai_message_bubble.dart';

/// Core conversational interface for LifeOS AI.
///
/// Reused by both the floating global [AiChatOverlay] and the dedicated
/// `LocalAssistantScreen` route so there is a single source of truth.
class AiChatPanel extends ConsumerStatefulWidget {
  const AiChatPanel({
    super.key,
    this.onClose,
    this.showBorder = false,
  });

  final VoidCallback? onClose;
  final bool showBorder;

  static const String welcomeMessage =
      "Hello! I'm LifeOS AI. I can help you understand your goals, organize "
      'your time, review your progress, and work with your LifeOS data.';

  static const List<String> suggestedPrompts = [
    'Help me organize my day.',
    'Review my current goals.',
    'What should I focus on today?',
    'Summarize my recent study activity.',
  ];

  @override
  ConsumerState<AiChatPanel> createState() => _AiChatPanelState();
}

class _AiChatPanelState extends ConsumerState<AiChatPanel> {
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _inputFocusNode = FocusNode();
  bool _stickToBottom = true;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    Future.microtask(() {
      if (!mounted) return;
      final settings = ref.read(aiSettingsProvider);
      final conn = ref.read(aiConnectionProvider);
      if (settings.enabled && conn.lastCheckedAt == null) {
        ref.read(aiConnectionProvider.notifier).checkConnection();
      }
    });
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    _stickToBottom = (pos.maxScrollExtent - pos.pixels) < 96;
  }

  void _scrollToBottom({bool force = false}) {
    if (!force && !_stickToBottom) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _inputController.dispose();
    _inputFocusNode.dispose();
    super.dispose();
  }

  Future<void> _submit([String? overrideText]) async {
    final connection = ref.read(aiConnectionProvider);
    final settings = ref.read(aiSettingsProvider);
    final chat = ref.read(aiChatControllerProvider);
    if (!settings.enabled || !connection.isReady || chat.isGenerating) return;

    final text = (overrideText ?? _inputController.text).trim();
    if (text.isEmpty) return;

    if (overrideText == null) {
      _inputController.clear();
    }
    _stickToBottom = true;
    _scrollToBottom(force: true);
    await ref.read(aiChatControllerProvider.notifier).sendMessage(text);
    _inputFocusNode.requestFocus();
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent &&
        (event.logicalKey == LogicalKeyboardKey.enter ||
            event.logicalKey == LogicalKeyboardKey.numpadEnter)) {
      final shiftHeld = HardwareKeyboard.instance.isShiftPressed;
      if (!shiftHeld) {
        _submit();
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final chat = ref.watch(aiChatControllerProvider);
    final settings = ref.watch(aiSettingsProvider);
    final connection = ref.watch(aiConnectionProvider);
    final surfaces = LifeOsSurfaceColors.of(context);
    final canSend = settings.enabled && connection.isReady && !chat.isGenerating;

    ref.listen<AiChatState>(aiChatControllerProvider, (prev, next) {
      final prevLen = prev?.messages.isNotEmpty == true
          ? prev!.messages.last.content.length
          : 0;
      final nextLen = next.messages.isNotEmpty
          ? next.messages.last.content.length
          : 0;
      if ((prev?.messages.length ?? 0) != next.messages.length ||
          prevLen != nextLen) {
        _scrollToBottom();
      }
    });

    return DecoratedBox(
      decoration: BoxDecoration(
        color: surfaces.cardBackground,
        border: widget.showBorder
            ? Border.all(color: surfaces.softBorder)
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(context, chat, settings, connection, surfaces),
          Divider(height: 1, color: surfaces.subtleBorder),
          if (!settings.enabled ||
              connection.status == AiConnectionStatus.disconnected)
            _buildStatusBanner(context, settings, connection, surfaces),
          Expanded(
            child: chat.messages.isEmpty
                ? _buildEmptyState(context, canSend, surfaces)
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      16,
                      16,
                      16,
                      10,
                    ),
                    itemCount: chat.messages.length,
                    itemBuilder: (context, index) {
                      final msg = chat.messages[index];
                      return AiMessageBubble(
                        key: ValueKey(msg.id),
                        message: msg,
                        onRetry: msg.isError && !chat.isGenerating
                            ? () => ref
                                .read(aiChatControllerProvider.notifier)
                                .retryLastMessage()
                            : null,
                      );
                    },
                  ),
          ),
          if (chat.isGenerating)
            LinearProgressIndicator(
              minHeight: 2,
              backgroundColor: surfaces.subtleBorder,
              valueColor: const AlwaysStoppedAnimation<Color>(
                LifeOsTokens.highlightCyan,
              ),
            ),
          Divider(height: 1, color: surfaces.subtleBorder),
          _buildInputArea(context, chat, settings, connection, canSend, surfaces),
        ],
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    AiChatState chat,
    AiSettings settings,
    AiConnectionState connection,
    LifeOsSurfaceColors surfaces,
  ) {
    final statusColor = switch (connection.status) {
      AiConnectionStatus.connected => LifeOsTokens.success,
      AiConnectionStatus.connecting => LifeOsTokens.warning,
      AiConnectionStatus.disconnected || AiConnectionStatus.disabled =>
        LifeOsTokens.textMuted,
    };

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 10, 12),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [LifeOsTokens.secondary, LifeOsTokens.highlightCyan],
              ),
              boxShadow: LifeOsTokens.glow(
                color: LifeOsTokens.secondary,
                blurRadius: 12,
                opacity: 0.25,
              ),
            ),
            child: const Center(
              child: Icon(
                LifeOsIcons.sparkles,
                size: 16,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'LifeOS AI',
                  style: LifeOsTokens.heading3(
                    color: Theme.of(context).colorScheme.onSurface,
                    weight: LifeOsTokens.weightSemibold,
                  ),
                ),
                const SizedBox(height: 1),
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: statusColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        '${connection.status.label} · ${settings.model}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: LifeOsTokens.caption(
                          color: surfaces.textMuted,
                          size: 11,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (chat.conversations.isNotEmpty)
            PopupMenuButton<String>(
              tooltip: 'Recent conversations',
              icon: Icon(
                LifeOsIcons.history,
                size: 16,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              onSelected: (id) => ref
                  .read(aiChatControllerProvider.notifier)
                  .selectConversation(id),
              itemBuilder: (context) => [
                for (final c in chat.conversations.take(12))
                  PopupMenuItem<String>(
                    value: c.id,
                    child: Text(
                      c.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
            ),
          LifeOsIconButton(
            icon: LifeOsIcons.add,
            tooltip: 'New conversation',
            onPressed: () => ref
                .read(aiChatControllerProvider.notifier)
                .startNewConversation(),
          ),
          if (widget.onClose != null) ...[
            const SizedBox(width: 2),
            LifeOsIconButton(
              icon: LifeOsIcons.close,
              tooltip: 'Close',
              onPressed: widget.onClose,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatusBanner(
    BuildContext context,
    AiSettings settings,
    AiConnectionState connection,
    LifeOsSurfaceColors surfaces,
  ) {
    final msg = !settings.enabled
        ? 'LifeOS AI is turned off in Settings.'
        : (connection.errorMessage ?? 'Local Ollama server is unavailable.');
    final hint = !settings.enabled ? null : connection.errorHint;

    return Container(
      margin: const EdgeInsetsDirectional.fromSTEB(14, 10, 14, 0),
      padding: const EdgeInsetsDirectional.fromSTEB(12, 9, 8, 9),
      decoration: BoxDecoration(
        color: surfaces.warning.withValues(alpha: 0.09),
        borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusMd),
        border: Border.all(color: surfaces.warning.withValues(alpha: 0.28)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(
              LifeOsIcons.alertTriangle,
              size: 14,
              color: surfaces.warning,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  msg,
                  style: LifeOsTokens.caption(
                    color: Theme.of(context).colorScheme.onSurface,
                    weight: LifeOsTokens.weightMedium,
                    size: 11.5,
                  ),
                ),
                if (hint != null && hint.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      hint,
                      style: LifeOsTokens.caption(
                        color: surfaces.textMuted,
                        size: 10.8,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (settings.enabled)
            TextButton(
              onPressed: () =>
                  ref.read(aiConnectionProvider.notifier).checkConnection(),
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                foregroundColor: surfaces.warning,
              ),
              child: const Text('Retry'),
            ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(
    BuildContext context,
    bool canSend,
    LifeOsSurfaceColors surfaces,
  ) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    LifeOsTokens.secondary.withValues(alpha: 0.25),
                    LifeOsTokens.highlightCyan.withValues(alpha: 0.22),
                  ],
                ),
                border: Border.all(
                  color: LifeOsTokens.secondary.withValues(alpha: 0.4),
                ),
              ),
              child: const Center(
                child: Icon(
                  LifeOsIcons.sparkles,
                  size: 24,
                  color: LifeOsTokens.highlightCyan,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            AiChatPanel.welcomeMessage,
            textAlign: TextAlign.center,
            style: LifeOsTokens.bodyMedium(
              color: Theme.of(context).colorScheme.onSurface,
              size: 13.5,
              height: 1.55,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'SUGGESTED PROMPTS',
            style: LifeOsTokens.sectionOverline(color: surfaces.textMuted),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final prompt in AiChatPanel.suggestedPrompts)
                ActionChip(
                  label: Text(
                    prompt,
                    style: LifeOsTokens.caption(
                      color: canSend
                          ? Theme.of(context).colorScheme.onSurface
                          : surfaces.textMuted,
                      size: 12,
                    ),
                  ),
                  avatar: Icon(
                    LifeOsIcons.arrowRight,
                    size: 13,
                    color: canSend
                        ? LifeOsTokens.highlightCyan
                        : surfaces.textMuted,
                  ),
                  backgroundColor: surfaces.cardElevated,
                  side: BorderSide(color: surfaces.subtleBorder),
                  onPressed: canSend ? () => _submit(prompt) : null,
                ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Icon(
                LifeOsIcons.shieldCheck,
                size: 13,
                color: surfaces.success,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Private & local-first — conversations stay on this device.',
                  style: LifeOsTokens.caption(
                    color: surfaces.textMuted,
                    size: 11,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInputArea(
    BuildContext context,
    AiChatState chat,
    AiSettings settings,
    AiConnectionState connection,
    bool canSend,
    LifeOsSurfaceColors surfaces,
  ) {
    final hint = !settings.enabled
        ? 'Enable LifeOS AI in Settings to send messages'
        : connection.status == AiConnectionStatus.connecting
            ? 'Connecting to Ollama…'
            : !connection.isReady
                ? 'Model unavailable — check Ollama connection'
                : 'Message LifeOS AI… (Enter to send, Shift+Enter for new line)';

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 12, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Focus(
                onKeyEvent: _handleKeyEvent,
                child: TextField(
                  controller: _inputController,
                  focusNode: _inputFocusNode,
                  minLines: 1,
                  maxLines: 5,
                  keyboardType: TextInputType.multiline,
                  textInputAction: TextInputAction.newline,
                  enabled: settings.enabled,
                  style: LifeOsTokens.bodyMedium(
                    color: Theme.of(context).colorScheme.onSurface,
                    size: 13.5,
                  ),
                  decoration: InputDecoration(
                    hintText: hint,
                    hintStyle: LifeOsTokens.caption(
                      color: surfaces.textMuted,
                      size: 12,
                    ),
                    isDense: true,
                    contentPadding: const EdgeInsetsDirectional.fromSTEB(
                      12,
                      11,
                      12,
                      11,
                    ),
                    filled: true,
                    fillColor: surfaces.cardElevated,
                    border: OutlineInputBorder(
                      borderRadius:
                          LifeOsTokens.borderRadius(LifeOsTokens.radiusMd),
                      borderSide: BorderSide(color: surfaces.subtleBorder),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius:
                          LifeOsTokens.borderRadius(LifeOsTokens.radiusMd),
                      borderSide: BorderSide(color: surfaces.subtleBorder),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius:
                          LifeOsTokens.borderRadius(LifeOsTokens.radiusMd),
                      borderSide: BorderSide(
                        color: LifeOsTokens.secondary.withValues(alpha: 0.7),
                        width: 1.2,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            if (chat.isGenerating)
              SizedBox(
                width: 40,
                height: 40,
                child: IconButton(
                  tooltip: 'Stop generating',
                  onPressed: () => ref
                      .read(aiChatControllerProvider.notifier)
                      .stopGeneration(),
                  style: IconButton.styleFrom(
                    backgroundColor: surfaces.error.withValues(alpha: 0.16),
                    foregroundColor: surfaces.error,
                    shape: RoundedRectangleBorder(
                      borderRadius:
                          LifeOsTokens.borderRadius(LifeOsTokens.radiusMd),
                      side: BorderSide(
                        color: surfaces.error.withValues(alpha: 0.4),
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.stop_rounded, size: 19),
                ),
              )
            else
              SizedBox(
                width: 40,
                height: 40,
                child: IconButton(
                  tooltip: canSend ? 'Send message' : 'Model unavailable',
                  onPressed: canSend ? _submit : null,
                  style: IconButton.styleFrom(
                    backgroundColor: canSend
                        ? LifeOsTokens.primary
                        : surfaces.cardElevated,
                    foregroundColor: canSend
                        ? Colors.white
                        : surfaces.textMuted,
                    disabledBackgroundColor: surfaces.cardElevated,
                    disabledForegroundColor: surfaces.textMuted,
                    shape: RoundedRectangleBorder(
                      borderRadius:
                          LifeOsTokens.borderRadius(LifeOsTokens.radiusMd),
                      side: BorderSide(
                        color: canSend
                            ? LifeOsTokens.secondary.withValues(alpha: 0.5)
                            : surfaces.subtleBorder,
                      ),
                    ),
                  ),
                  icon: const Icon(LifeOsIcons.send, size: 16),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
