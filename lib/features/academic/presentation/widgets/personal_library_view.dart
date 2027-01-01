import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_provider.dart';
import '../../../../core/services/core_providers.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/id_generator.dart';
import '../../../../core/widgets/lifeos_widgets.dart';
import '../../../learning_engine/data/learning_engine.dart';

/// Unified Personal Library managing Books, Textbooks, Lecture Notes, Papers,
/// Articles, PDFs, and Exercises with reading progress and local file opening.
class PersonalLibraryView extends ConsumerStatefulWidget {
  const PersonalLibraryView({super.key});

  @override
  ConsumerState<PersonalLibraryView> createState() =>
      _PersonalLibraryViewState();
}

class _PersonalLibraryViewState extends ConsumerState<PersonalLibraryView> {
  String _statusFilter = 'all';
  String _query = '';

  Future<void> _openAddResourceDialog() async {
    final titleCtrl = TextEditingController();
    final authorCtrl = TextEditingController();
    final catCtrl = TextEditingController(text: 'Physics');
    final refCtrl = TextEditingController();
    final chaptersCtrl = TextEditingController(text: '10');
    String type = 'book';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Add to Personal Library'),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: type,
                    decoration: const InputDecoration(labelText: 'Resource Type'),
                    items: const [
                      DropdownMenuItem(value: 'book', child: Text('Book / Textbook')),
                      DropdownMenuItem(value: 'paper', child: Text('Research Paper')),
                      DropdownMenuItem(value: 'notes', child: Text('Lecture Notes')),
                      DropdownMenuItem(value: 'course', child: Text('Course')),
                      DropdownMenuItem(value: 'link', child: Text('Article / Link')),
                    ],
                    onChanged: (v) => setS(() => type = v ?? 'book'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: titleCtrl,
                    autofocus: true,
                    decoration: const InputDecoration(labelText: 'Title'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: authorCtrl,
                    decoration: const InputDecoration(labelText: 'Author'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: catCtrl,
                    decoration: const InputDecoration(labelText: 'Category / Subject'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: refCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Local File Path or URL (optional)',
                      hintText: '/home/user/Books/textbook.pdf',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: chaptersCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Total Chapters / Sections',
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            GhostButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            PrimaryButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Add Resource'),
            ),
          ],
        ),
      ),
    );

    if (ok == true && titleCtrl.text.trim().isNotEmpty) {
      final db = ref.read(appDatabaseProvider);
      final now = ref.read(clockProvider).nowUtc();
      await db.into(db.academicResources).insert(
            AcademicResourcesCompanion.insert(
              id: const UuidV4Generator().nextId(),
              title: titleCtrl.text.trim(),
              author: Value(authorCtrl.text.trim()),
              category: Value(catCtrl.text.trim()),
              resourceType: Value(type),
              reference: Value(refCtrl.text.trim()),
              totalChapters: Value(int.tryParse(chaptersCtrl.text.trim()) ?? 0),
              status: const Value('planned'),
              createdAt: now,
              updatedAt: now,
            ),
          );
    }
    titleCtrl.dispose();
    authorCtrl.dispose();
    catCtrl.dispose();
    refCtrl.dispose();
    chaptersCtrl.dispose();
  }

  Future<void> _updateProgress(AcademicResourceRow r, String nextStatus, int completedChapters) async {
    final db = ref.read(appDatabaseProvider);
    final now = ref.read(clockProvider).nowUtc();
    final progress = r.totalChapters > 0
        ? (completedChapters / r.totalChapters).clamp(0.0, 1.0)
        : (nextStatus == 'completed' ? 1.0 : r.readingProgress);

    await (db.update(db.academicResources)..where((t) => t.id.equals(r.id)))
        .write(
      AcademicResourcesCompanion(
        status: Value(nextStatus),
        completedChapters: Value(completedChapters),
        readingProgress: Value(progress),
        updatedAt: Value(now),
      ),
    );

    if (nextStatus == 'completed') {
      await ref.read(learningEngineProvider).processBookCompleted(
            resourceId: r.id,
            title: r.title,
            nowUtc: now,
          );
    }
  }

  Future<void> _openLocalOrUrl(String reference) async {
    final refStr = reference.trim();
    if (refStr.isEmpty) return;
    if (!kIsWeb && (refStr.startsWith('/') || refStr.startsWith('~'))) {
      final expanded = refStr.startsWith('~')
          ? refStr.replaceFirst('~', Platform.environment['HOME'] ?? '')
          : refStr;
      await Process.start('xdg-open', [expanded]);
      return;
    }
    final uri = Uri.tryParse(refStr);
    if (uri != null) {
      await launchUrl(uri);
    }
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final db = ref.watch(appDatabaseProvider);

    return StreamBuilder<List<AcademicResourceRow>>(
      stream: (db.select(db.academicResources)
            ..where((t) => t.deletedAt.isNull()))
          .watch(),
      builder: (context, snapshot) {
        final all = snapshot.data ?? const [];
        final filtered = all.where((r) {
          if (_statusFilter != 'all' && r.status != _statusFilter) return false;
          if (_query.isNotEmpty &&
              !r.title.toLowerCase().contains(_query) &&
              !r.author.toLowerCase().contains(_query)) {
            return false;
          }
          return true;
        }).toList();

        return ListView(
          padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              children: [
                SizedBox(
                  width: 260,
                  child: TextField(
                    onChanged: (v) => setState(() => _query = v.toLowerCase()),
                    decoration: const InputDecoration(
                      prefixIcon: Icon(LifeOsIcons.search, size: 16),
                      hintText: 'Search books, papers, notes...',
                      isDense: true,
                    ),
                  ),
                ),
                PrimaryButton(
                  onPressed: _openAddResourceDialog,
                  icon: LifeOsIcons.add,
                  child: const Text('Add Resource'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final st in const [
                    'all',
                    'planned',
                    'in_progress',
                    'completed',
                    'paused',
                    'archived',
                  ]) ...[
                    ChoiceChip(
                      label: Text(st.replaceAll('_', ' ').toUpperCase()),
                      selected: _statusFilter == st,
                      onSelected: (_) => setState(() => _statusFilter = st),
                    ),
                    const SizedBox(width: 6),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (filtered.isEmpty)
              ElevatedCard(
                padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceXl),
                child: EmptyState(
                  icon: LifeOsIcons.quran,
                  title: 'Personal Library is empty',
                  subtitle:
                      'Track books, textbooks, papers, and local PDFs with chapter progress.',
                  actionLabel: 'Add Resource',
                  onAction: _openAddResourceDialog,
                ),
              )
            else
              for (final r in filtered)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: ElevatedCard(
                    padding: const EdgeInsetsDirectional.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            StatusBadge(
                              label: r.resourceType.toUpperCase(),
                              color: LifeOsTokens.secondary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                r.title,
                                style: LifeOsTokens.heading3(
                                  color:
                                      Theme.of(context).colorScheme.onSurface,
                                ),
                              ),
                            ),
                            if (r.reference.isNotEmpty)
                              SecondaryButton(
                                onPressed: () => _openLocalOrUrl(r.reference),
                                icon: LifeOsIcons.externalLink,
                                child: const Text('Open'),
                              ),
                          ],
                        ),
                        if (r.author.isNotEmpty || r.category.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            '${r.author.isEmpty ? 'Unknown author' : r.author} · ${r.category}',
                            style: LifeOsTokens.bodySmall(
                              color: surfaces.textMuted,
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),
                        LinearProgressIndicator(value: r.readingProgress),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Text(
                              '${r.completedChapters}/${r.totalChapters} chapters · ${(r.readingProgress * 100).round()}% · ${r.status}',
                              style: LifeOsTokens.caption(
                                color: surfaces.textMuted,
                              ),
                            ),
                            const Spacer(),
                            if (r.status != 'completed') ...[
                              GhostButton(
                                onPressed: () => _updateProgress(
                                  r,
                                  'in_progress',
                                  (r.completedChapters + 1).clamp(
                                    0,
                                    r.totalChapters > 0 ? r.totalChapters : 999,
                                  ),
                                ),
                                child: const Text('+1 Chapter'),
                              ),
                              SecondaryButton(
                                onPressed: () => _updateProgress(
                                  r,
                                  'completed',
                                  r.totalChapters,
                                ),
                                child: const Text('Mark Completed'),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
          ],
        );
      },
    );
  }
}
