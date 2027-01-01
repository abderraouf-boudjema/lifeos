import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../../../core/ai/ai_message.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../academic/presentation/widgets/zettel_markdown_preview.dart';

/// Polished user / assistant chat bubble with Markdown, code block, and LaTeX
/// rendering (reusing [ZettelMarkdownPreview]), timestamps, and smooth mount
/// animation.
class AiMessageBubble extends StatefulWidget {
  const AiMessageBubble({
    super.key,
    required this.message,
    this.onRetry,
  });

  final AiMessage message;
  final VoidCallback? onRetry;

  @override
  State<AiMessageBubble> createState() => _AiMessageBubbleState();
}

class _AiMessageBubbleState extends State<AiMessageBubble> {
  bool _copied = false;

  void _copyContent() {
    final text = widget.message.content;
    if (text.trim().isEmpty) return;
    Clipboard.setData(ClipboardData(text: text));
    setState(() => _copied = true);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final msg = widget.message;
    final surfaces = LifeOsSurfaceColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final timeLabel = DateFormat('HH:mm').format(msg.createdAt.toLocal());

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: LifeOsTokens.animNormal,
      curve: LifeOsTokens.curveStandard,
      builder: (context, t, child) {
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, (1 - t) * 8),
            child: child,
          ),
        );
      },
      child: Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: msg.isUser
            ? _buildUserBubble(context, msg, surfaces, isDark, timeLabel)
            : _buildAssistantBubble(context, msg, surfaces, isDark, timeLabel),
      ),
    );
  }

  Widget _buildUserBubble(
    BuildContext context,
    AiMessage msg,
    LifeOsSurfaceColors surfaces,
    bool isDark,
    String timeLabel,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width.clamp(240, 420) * 0.85,
          ),
          child: Container(
            padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 14, 10),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isDark
                    ? [
                        LifeOsTokens.primary.withValues(alpha: 0.28),
                        LifeOsTokens.secondary.withValues(alpha: 0.2),
                      ]
                    : [
                        LifeOsLightTokens.primary.withValues(alpha: 0.14),
                        LifeOsLightTokens.secondary.withValues(alpha: 0.1),
                      ],
              ),
              borderRadius: const BorderRadiusDirectional.only(
                topStart: Radius.circular(14),
                topEnd: Radius.circular(14),
                bottomStart: Radius.circular(14),
                bottomEnd: Radius.circular(4),
              ),
              border: Border.all(
                color: surfaces.accentPrimary.withValues(alpha: 0.34),
              ),
            ),
            child: SelectableText(
              msg.content,
              style: LifeOsTokens.bodyMedium(
                color: Theme.of(context).colorScheme.onSurface,
                size: 13.5,
                height: 1.48,
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          timeLabel,
          style: LifeOsTokens.caption(color: surfaces.textMuted, size: 10.5),
        ),
      ],
    );
  }

  Widget _buildAssistantBubble(
    BuildContext context,
    AiMessage msg,
    LifeOsSurfaceColors surfaces,
    bool isDark,
    String timeLabel,
  ) {
    final isWaitingFirstToken = msg.isStreaming && msg.content.trim().isEmpty;

    final borderColor = msg.isError
        ? surfaces.error.withValues(alpha: 0.38)
        : surfaces.subtleBorder;
    final bgColor = msg.isError
        ? surfaces.error.withValues(alpha: isDark ? 0.08 : 0.06)
        : (isDark ? const Color(0xFF141720) : surfaces.cardElevated);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 26,
          height: 26,
          margin: const EdgeInsets.only(top: 2),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: msg.isError
                ? null
                : const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      LifeOsTokens.secondary,
                      LifeOsTokens.highlightCyan,
                    ],
                  ),
            color: msg.isError ? surfaces.error.withValues(alpha: 0.2) : null,
          ),
          child: Center(
            child: Icon(
              msg.isError ? LifeOsIcons.alertTriangle : LifeOsIcons.sparkles,
              size: 13,
              color: msg.isError ? surfaces.error : Colors.white,
            ),
          ),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsetsDirectional.fromSTEB(13, 10, 13, 10),
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: const BorderRadiusDirectional.only(
                    topStart: Radius.circular(4),
                    topEnd: Radius.circular(14),
                    bottomStart: Radius.circular(14),
                    bottomEnd: Radius.circular(14),
                  ),
                  border: Border.all(color: borderColor),
                ),
                child: isWaitingFirstToken
                    ? _StreamingDots(color: surfaces.highlightCyan)
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (msg.isError && msg.content.isNotEmpty)
                            SelectableText(
                              msg.content,
                              style: LifeOsTokens.bodyMedium(
                                color: Theme.of(context).colorScheme.onSurface,
                                size: 13.5,
                              ),
                            )
                          else
                            ZettelMarkdownPreview(
                              content: msg.content,
                              allNotes: const [],
                              onTapWikiLink: (_) {},
                            ),
                          if (msg.errorHint != null &&
                              msg.errorHint!.trim().isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              msg.errorHint!,
                              style: LifeOsTokens.caption(
                                color: surfaces.textMuted,
                                size: 11.5,
                              ),
                            ),
                          ],
                          if (msg.isError && widget.onRetry != null) ...[
                            const SizedBox(height: 10),
                            OutlinedButton.icon(
                              onPressed: widget.onRetry,
                              icon: const Icon(LifeOsIcons.refresh, size: 13),
                              label: const Text('Retry'),
                              style: OutlinedButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                foregroundColor: surfaces.error,
                                side: BorderSide(
                                  color: surfaces.error.withValues(alpha: 0.4),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Text(
                    msg.isStreaming ? 'Generating…' : timeLabel,
                    style: LifeOsTokens.caption(
                      color: msg.isStreaming
                          ? surfaces.highlightCyan
                          : surfaces.textMuted,
                      size: 10.5,
                    ),
                  ),
                  if (!msg.isStreaming && msg.content.trim().isNotEmpty) ...[
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: _copyContent,
                      borderRadius: BorderRadius.circular(4),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 1,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _copied ? LifeOsIcons.check : LifeOsIcons.copy,
                              size: 11,
                              color: _copied
                                  ? surfaces.success
                                  : surfaces.textMuted,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              _copied ? 'Copied' : 'Copy',
                              style: LifeOsTokens.caption(
                                color: _copied
                                    ? surfaces.success
                                    : surfaces.textMuted,
                                size: 10.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StreamingDots extends StatelessWidget {
  const _StreamingDots({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (int i = 0; i < 3; i++) ...[
            if (i > 0) const SizedBox(width: 5),
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.45 + (i * 0.2)),
                shape: BoxShape.circle,
              ),
            ),
          ],
          const SizedBox(width: 8),
          Text(
            'Thinking locally…',
            style: LifeOsTokens.caption(
              color: LifeOsSurfaceColors.of(context).textMuted,
              size: 11.5,
            ),
          ),
        ],
      ),
    );
  }
}
