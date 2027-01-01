import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/services/core_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/lifeos_widgets.dart';
import '../data/quick_capture_repository.dart';

Future<void> showQuickCaptureDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const _QuickCaptureDialog(),
  );
}

Future<void> showQuickCaptureInboxDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const _InboxTriageDialog(),
  );
}

class _QuickCaptureDialog extends ConsumerStatefulWidget {
  const _QuickCaptureDialog();

  @override
  ConsumerState<_QuickCaptureDialog> createState() =>
      _QuickCaptureDialogState();
}

class _QuickCaptureDialogState extends ConsumerState<_QuickCaptureDialog> {
  final _titleController = TextEditingController();
  final _contentController = TextEditingController();
  final _urlController = TextEditingController();
  final _tagsController = TextEditingController();
  CaptureType _type = CaptureType.idea;
  bool _saving = false;

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    _urlController.dispose();
    _tagsController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) return;
    setState(() => _saving = true);
    final tags = _tagsController.text
        .split(',')
        .map((e) => e.trim().toLowerCase())
        .where((e) => e.isNotEmpty)
        .toList();
    await ref.read(quickCaptureRepositoryProvider).capture(
          title: title,
          content: _contentController.text,
          type: _type,
          sourceUrl: _urlController.text,
          tags: tags,
          nowUtc: ref.read(clockProvider).nowUtc(),
        );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    return AlertDialog(
      title: const Row(
        children: [
          Icon(LifeOsIcons.sparkles, size: 18, color: LifeOsTokens.highlightCyan),
          SizedBox(width: 8),
          Text('Quick Capture → Inbox'),
        ],
      ),
      content: SizedBox(
        width: 500,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final t in CaptureType.values)
                    ChoiceChip(
                      label: Text(t.label),
                      selected: _type == t,
                      onSelected: (_) => setState(() => _type = t),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _titleController,
                autofocus: true,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'What is on your mind?',
                  hintText: 'Idea, task, research observation, link...',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _contentController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Details (optional)',
                ),
              ),
              if (_type == CaptureType.link || _type == CaptureType.research) ...[
                const SizedBox(height: 10),
                TextField(
                  controller: _urlController,
                  decoration: const InputDecoration(
                    labelText: 'URL or local reference (optional)',
                  ),
                ),
              ],
              const SizedBox(height: 10),
              TextField(
                controller: _tagsController,
                decoration: const InputDecoration(
                  labelText: 'Tags (comma-separated, optional)',
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Captured items go to your Inbox for calm triage later.',
                style: LifeOsTokens.caption(color: surfaces.textMuted),
              ),
            ],
          ),
        ),
      ),
      actions: [
        GhostButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        PrimaryButton(
          onPressed: _saving ? null : _save,
          icon: LifeOsIcons.add,
          child: const Text('Capture'),
        ),
      ],
    );
  }
}

class _InboxTriageDialog extends ConsumerWidget {
  const _InboxTriageDialog();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final inboxAsync = ref.watch(inboxItemsStreamProvider);

    return AlertDialog(
      title: const Row(
        children: [
          Icon(LifeOsIcons.inbox, size: 18, color: LifeOsTokens.primary),
          SizedBox(width: 8),
          Text('Capture Inbox'),
        ],
      ),
      content: SizedBox(
        width: 560,
        height: 420,
        child: inboxAsync.when(
          data: (items) {
            if (items.isEmpty) {
              return const EmptyState(
                icon: LifeOsIcons.completed,
                title: 'Inbox is clear',
                subtitle: 'Use Quick Capture anytime to jot down thoughts.',
              );
            }
            return ListView.separated(
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final item = items[index];
                final type = CaptureType.fromDb(item.captureType);
                return ElevatedCard(
                  padding: const EdgeInsetsDirectional.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          StatusBadge(
                            label: type.label,
                            color: LifeOsTokens.highlightCyan,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              item.title,
                              style: LifeOsTokens.heading3(
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                          ),
                          Text(
                            DateFormat.MMMd().add_Hm().format(
                                  item.createdAt.toLocal(),
                                ),
                            style: LifeOsTokens.caption(
                              color: surfaces.textMuted,
                            ),
                          ),
                        ],
                      ),
                      if (item.content.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          item.content,
                          style: LifeOsTokens.bodySmall(
                            color: surfaces.textMuted,
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        children: [
                          SecondaryButton(
                            onPressed: () => ref
                                .read(quickCaptureRepositoryProvider)
                                .promoteToTask(
                                  item: item,
                                  nowUtc: ref.read(clockProvider).nowUtc(),
                                ),
                            child: const Text('→ Task'),
                          ),
                          SecondaryButton(
                            onPressed: () => ref
                                .read(quickCaptureRepositoryProvider)
                                .promoteToNote(
                                  item: item,
                                  nowUtc: ref.read(clockProvider).nowUtc(),
                                ),
                            child: const Text('→ Knowledge Note'),
                          ),
                          GhostButton(
                            onPressed: () => ref
                                .read(quickCaptureRepositoryProvider)
                                .archive(
                                  id: item.id,
                                  nowUtc: ref.read(clockProvider).nowUtc(),
                                ),
                            child: const Text('Archive'),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('$e')),
        ),
      ),
      actions: [
        GhostButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
        PrimaryButton(
          onPressed: () {
            Navigator.of(context).pop();
            showQuickCaptureDialog(context);
          },
          icon: LifeOsIcons.add,
          child: const Text('New Capture'),
        ),
      ],
    );
  }
}
