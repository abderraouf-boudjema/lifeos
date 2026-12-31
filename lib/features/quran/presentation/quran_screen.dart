import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/core_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_key.dart';
import '../../../core/widgets/lifeos_widgets.dart';
import '../../../l10n/app_localizations.dart';
import '../data/quran_repository.dart';
import '../domain/quran_models.dart';

class QuranScreen extends ConsumerWidget {
  const QuranScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progressCount = ref.watch(quranProgressProvider).value?.length ?? 0;

    return DefaultTabController(
      length: 4,
      child: Align(
        alignment: AlignmentDirectional.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: LifeOsTokens.maxContentWidth,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  LifeOsTokens.spaceLg,
                  LifeOsTokens.spaceLg,
                  LifeOsTokens.spaceLg,
                  LifeOsTokens.spaceMd,
                ),
                child: ModuleHeroBanner(
                  assetPath: 'assets/images/quran_banner.jpg',
                  overline: 'Module · Reflection',
                  title: 'Quran',
                  subtitle: AppLocalizations.of(context)
                      .quranHeroSubtitle(progressCount),
                  accentColor: LifeOsTokens.accentQuran,
                ),
              ),
              const Padding(
                padding: EdgeInsetsDirectional.symmetric(
                  horizontal: LifeOsTokens.spaceLg,
                ),
                child: TabBar(
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  tabs: [
                    Tab(text: 'Memorization'),
                    Tab(text: 'Revisions'),
                    Tab(text: 'Daily targets'),
                    Tab(text: 'Reading history'),
                  ],
                ),
              ),
              const Expanded(
                child: TabBarView(
                  children: [
                    _MemorizationTab(),
                    _RevisionsTab(),
                    _TargetsTab(),
                    _ReadingTab(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MemorizationTab extends ConsumerWidget {
  const _MemorizationTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progressAsync = ref.watch(quranProgressProvider);

    return ListView(
      padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
      children: [
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: PrimaryButton(
            color: LifeOsTokens.accentQuran,
            foregroundColor: LifeOsTokens.bgPrimary,
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => const _AddProgressDialog(),
            ),
            icon: LifeOsIcons.add,
            child: const Text('Add surah'),
          ),
        ),
        const SizedBox(height: LifeOsTokens.spaceMd),
        progressAsync.when(
          data: (items) {
            if (items.isEmpty) {
              return ElevatedCard(
                padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceXl),
                child: EmptyState(
                  icon: LifeOsIcons.quran,
                  iconColor: LifeOsTokens.accentQuran,
                  title: 'No memorization records yet',
                  subtitle:
                      AppLocalizations.of(context).quranProgressEmptySubtitle,
                ),
              );
            }
            return Column(
              children: [
                for (int i = 0; i < items.length; i++) ...[
                  if (i > 0) const SizedBox(height: LifeOsTokens.spaceSm),
                  ElevatedCard(
                    padding: const EdgeInsetsDirectional.all(
                      LifeOsTokens.cardContentPadding,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${items[i].surahNumber}. ${items[i].surahName}',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                            DropdownButton<MemorizationStatus>(
                              value: items[i].status,
                              underline: const SizedBox.shrink(),
                              items: [
                                for (final s in MemorizationStatus.values)
                                  DropdownMenuItem(
                                    value: s,
                                    child: Text(s.label),
                                  ),
                              ],
                              onChanged: (status) {
                                if (status == null) return;
                                ref
                                    .read(quranRepositoryProvider)
                                    .updateProgressStatus(
                                      id: items[i].id,
                                      status: status,
                                      now: ref.read(clockProvider).nowUtc(),
                                    );
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: LifeOsTokens.spaceSm),
                        ProgressBar(
                          value: items[i].totalAyahs > 0
                              ? (items[i].ayahTo / items[i].totalAyahs)
                                  .clamp(0.0, 1.0)
                              : 0.0,
                          color: LifeOsTokens.accentQuran,
                          label:
                              'Ayahs ${items[i].ayahFrom}–${items[i].ayahTo} of ${items[i].totalAyahs}',
                          showPercentage: true,
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            );
          },
          loading: () => const LoadingSkeleton(height: 90),
          error: (e, _) => Text('Unable to load progress: $e'),
        ),
      ],
    );
  }
}

class _RevisionsTab extends ConsumerWidget {
  const _RevisionsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final revisionsAsync = ref.watch(quranRevisionsProvider);
    final surfaces = LifeOsSurfaceColors.of(context);

    return ListView(
      padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
      children: [
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: PrimaryButton(
            color: LifeOsTokens.accentQuran,
            foregroundColor: LifeOsTokens.bgPrimary,
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => const _LogRevisionDialog(),
            ),
            icon: LifeOsIcons.add,
            child: const Text('Log revision'),
          ),
        ),
        const SizedBox(height: LifeOsTokens.spaceMd),
        revisionsAsync.when(
          data: (entries) {
            if (entries.isEmpty) {
              return ElevatedCard(
                padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceXl),
                child: EmptyState(
                  icon: LifeOsIcons.revision,
                  iconColor: LifeOsTokens.accentQuran,
                  title: 'No revision sessions yet',
                  subtitle:
                      AppLocalizations.of(context).quranRevisionEmptySubtitle,
                ),
              );
            }
            return Column(
              children: [
                for (int i = 0; i < entries.length; i++) ...[
                  if (i > 0) const SizedBox(height: LifeOsTokens.spaceSm),
                  ElevatedCard(
                    borderRadius:
                        LifeOsTokens.borderRadius(LifeOsTokens.radiusMd),
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: LifeOsTokens.spaceMd,
                      vertical: LifeOsTokens.spaceMdSm,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          LifeOsIcons.revision,
                          size: 16,
                          color: LifeOsTokens.accentQuran,
                        ),
                        const SizedBox(width: LifeOsTokens.spaceMdSm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                entries[i].surahRange,
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              Text(
                                '${entries[i].logDate} · ${entries[i].revisionType.label} · ${entries[i].durationMinutes} min',
                                style: LifeOsTokens.caption(
                                  color: surfaces.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            );
          },
          loading: () => const LoadingSkeleton(height: 80),
          error: (e, _) => Text('Unable to load revisions: $e'),
        ),
      ],
    );
  }
}

class _TargetsTab extends ConsumerWidget {
  const _TargetsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final targetsAsync = ref.watch(quranTargetsProvider);
    final surfaces = LifeOsSurfaceColors.of(context);

    return ListView(
      padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
      children: [
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: PrimaryButton(
            color: LifeOsTokens.accentQuran,
            foregroundColor: LifeOsTokens.bgPrimary,
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => const _AddTargetDialog(),
            ),
            icon: LifeOsIcons.add,
            child: const Text('Add target'),
          ),
        ),
        const SizedBox(height: LifeOsTokens.spaceMd),
        targetsAsync.when(
          data: (targets) {
            if (targets.isEmpty) {
              return ElevatedCard(
                padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceXl),
                child: EmptyState(
                  icon: LifeOsIcons.goals,
                  iconColor: LifeOsTokens.accentQuran,
                  title: 'No daily targets set',
                  subtitle:
                      AppLocalizations.of(context).quranTargetsEmptySubtitle,
                ),
              );
            }
            return Column(
              children: [
                for (int i = 0; i < targets.length; i++) ...[
                  if (i > 0) const SizedBox(height: LifeOsTokens.spaceSm),
                  ElevatedCard(
                    padding: const EdgeInsetsDirectional.all(
                      LifeOsTokens.cardContentPadding,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          targets[i].description,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${targets[i].targetType} · ${targets[i].dailyAmount} ${targets[i].unit} daily',
                          style: LifeOsTokens.caption(
                            color: surfaces.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            );
          },
          loading: () => const LoadingSkeleton(height: 80),
          error: (e, _) => Text('Unable to load targets: $e'),
        ),
      ],
    );
  }
}

class _ReadingTab extends ConsumerWidget {
  const _ReadingTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final readingAsync = ref.watch(quranReadingLogsProvider);
    final surfaces = LifeOsSurfaceColors.of(context);

    return ListView(
      padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
      children: [
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: PrimaryButton(
            color: LifeOsTokens.accentQuran,
            foregroundColor: LifeOsTokens.bgPrimary,
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => const _LogReadingDialog(),
            ),
            icon: LifeOsIcons.add,
            child: const Text('Log reading'),
          ),
        ),
        const SizedBox(height: LifeOsTokens.spaceMd),
        readingAsync.when(
          data: (entries) {
            if (entries.isEmpty) {
              return const ElevatedCard(
                padding: EdgeInsetsDirectional.all(LifeOsTokens.spaceXl),
                child: EmptyState(
                  icon: LifeOsIcons.quran,
                  iconColor: LifeOsTokens.accentQuran,
                  title: 'No reading history yet',
                  subtitle: 'Log daily reading portions to maintain continuity.',
                ),
              );
            }
            return Column(
              children: [
                for (int i = 0; i < entries.length; i++) ...[
                  if (i > 0) const SizedBox(height: LifeOsTokens.spaceSm),
                  ElevatedCard(
                    borderRadius:
                        LifeOsTokens.borderRadius(LifeOsTokens.radiusMd),
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: LifeOsTokens.spaceMd,
                      vertical: LifeOsTokens.spaceMdSm,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          LifeOsIcons.quran,
                          size: 16,
                          color: LifeOsTokens.accentQuran,
                        ),
                        const SizedBox(width: LifeOsTokens.spaceMdSm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${entries[i].startReference} → ${entries[i].endReference}',
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              Text(
                                '${entries[i].logDate} · ${entries[i].pagesRead} pages',
                                style: LifeOsTokens.caption(
                                  color: surfaces.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            );
          },
          loading: () => const LoadingSkeleton(height: 80),
          error: (e, _) => Text('Unable to load reading history: $e'),
        ),
      ],
    );
  }
}

class _AddProgressDialog extends ConsumerStatefulWidget {
  const _AddProgressDialog();

  @override
  ConsumerState<_AddProgressDialog> createState() => _AddProgressDialogState();
}

class _AddProgressDialogState extends ConsumerState<_AddProgressDialog> {
  final _numController = TextEditingController();
  final _nameController = TextEditingController();
  final _toController = TextEditingController();
  final _totalController = TextEditingController();
  MemorizationStatus _status = MemorizationStatus.inProgress;

  @override
  void dispose() {
    _numController.dispose();
    _nameController.dispose();
    _toController.dispose();
    _totalController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomDialog(
      title: 'Add memorization progress',
      icon: LifeOsIcons.memorization,
      maxWidth: 420,
      actions: [
        SecondaryButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        PrimaryButton(
          color: LifeOsTokens.accentQuran,
          foregroundColor: LifeOsTokens.bgPrimary,
          onPressed: () async {
            final num = int.tryParse(_numController.text.trim()) ?? 0;
            final name = _nameController.text.trim();
            final to = int.tryParse(_toController.text.trim()) ?? 0;
            final total = int.tryParse(_totalController.text.trim()) ?? to;
            if (num < 1 || num > 114 || name.isEmpty || to < 1) return;
            await ref.read(quranRepositoryProvider).addProgress(
                  id: ref.read(idGeneratorProvider).nextId(),
                  surahNumber: num,
                  surahName: name,
                  ayahFrom: 1,
                  ayahTo: to,
                  totalAyahs: total,
                  status: _status,
                  now: ref.read(clockProvider).nowUtc(),
                );
            if (context.mounted) Navigator.of(context).pop();
          },
          child: const Text('Save'),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _numController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Surah #'),
                ),
              ),
              const SizedBox(width: LifeOsTokens.spaceSm),
              Expanded(
                flex: 2,
                child: TextField(
                  controller: _nameController,
                  decoration: const InputDecoration(labelText: 'Surah name'),
                ),
              ),
            ],
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _toController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Up to ayah'),
                ),
              ),
              const SizedBox(width: LifeOsTokens.spaceSm),
              Expanded(
                child: TextField(
                  controller: _totalController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Total ayahs'),
                ),
              ),
            ],
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          DropdownButtonFormField<MemorizationStatus>(
            initialValue: _status,
            decoration: const InputDecoration(labelText: 'Status'),
            items: [
              for (final s in MemorizationStatus.values)
                DropdownMenuItem(value: s, child: Text(s.label)),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _status = value);
            },
          ),
        ],
      ),
    );
  }
}

class _LogRevisionDialog extends ConsumerStatefulWidget {
  const _LogRevisionDialog();

  @override
  ConsumerState<_LogRevisionDialog> createState() => _LogRevisionDialogState();
}

class _LogRevisionDialogState extends ConsumerState<_LogRevisionDialog> {
  final _rangeController = TextEditingController();
  final _minutesController = TextEditingController(text: '20');
  RevisionType _type = RevisionType.recentRevision;

  @override
  void dispose() {
    _rangeController.dispose();
    _minutesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomDialog(
      title: 'Log revision',
      icon: LifeOsIcons.revision,
      maxWidth: 420,
      actions: [
        SecondaryButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        PrimaryButton(
          color: LifeOsTokens.accentQuran,
          foregroundColor: LifeOsTokens.bgPrimary,
          onPressed: () async {
            if (_rangeController.text.trim().isEmpty) return;
            final now = ref.read(clockProvider).nowUtc();
            await ref.read(quranRepositoryProvider).logRevision(
                  id: ref.read(idGeneratorProvider).nextId(),
                  logDate: formatDateKey(now.toLocal()),
                  surahRange: _rangeController.text,
                  revisionType: _type,
                  durationMinutes:
                      int.tryParse(_minutesController.text.trim()) ?? 0,
                  now: now,
                );
            if (context.mounted) Navigator.of(context).pop();
          },
          child: const Text('Save'),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _rangeController,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Surah / ayah range',
              hintText: 'e.g. Juz 30 (An-Naba – An-Nas)',
            ),
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          DropdownButtonFormField<RevisionType>(
            initialValue: _type,
            decoration: const InputDecoration(labelText: 'Type'),
            items: [
              for (final t in RevisionType.values)
                DropdownMenuItem(value: t, child: Text(t.label)),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _type = value);
            },
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          TextField(
            controller: _minutesController,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Duration (minutes)'),
          ),
        ],
      ),
    );
  }
}

class _AddTargetDialog extends ConsumerStatefulWidget {
  const _AddTargetDialog();

  @override
  ConsumerState<_AddTargetDialog> createState() => _AddTargetDialogState();
}

class _AddTargetDialogState extends ConsumerState<_AddTargetDialog> {
  final _descController = TextEditingController();
  final _amountController = TextEditingController(text: '2');
  String _type = 'revision';
  String _unit = 'pages';

  @override
  void dispose() {
    _descController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomDialog(
      title: 'Add daily target',
      icon: LifeOsIcons.goals,
      maxWidth: 420,
      actions: [
        SecondaryButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        PrimaryButton(
          color: LifeOsTokens.accentQuran,
          foregroundColor: LifeOsTokens.bgPrimary,
          onPressed: () async {
            if (_descController.text.trim().isEmpty) return;
            await ref.read(quranRepositoryProvider).addTarget(
                  id: ref.read(idGeneratorProvider).nextId(),
                  targetType: _type,
                  description: _descController.text,
                  dailyAmount: int.tryParse(_amountController.text.trim()) ?? 1,
                  unit: _unit,
                  now: ref.read(clockProvider).nowUtc(),
                );
            if (context.mounted) Navigator.of(context).pop();
          },
          child: const Text('Save'),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _descController,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Description'),
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          DropdownButtonFormField<String>(
            initialValue: _type,
            decoration: const InputDecoration(labelText: 'Type'),
            items: const [
              DropdownMenuItem(
                value: 'memorization',
                child: Text('Memorization'),
              ),
              DropdownMenuItem(value: 'revision', child: Text('Revision')),
              DropdownMenuItem(value: 'reading', child: Text('Reading')),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _type = value);
            },
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _amountController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Amount'),
                ),
              ),
              const SizedBox(width: LifeOsTokens.spaceSm),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _unit,
                  decoration: const InputDecoration(labelText: 'Unit'),
                  items: const [
                    DropdownMenuItem(value: 'pages', child: Text('Pages')),
                    DropdownMenuItem(value: 'ayahs', child: Text('Ayahs')),
                    DropdownMenuItem(value: 'minutes', child: Text('Minutes')),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _unit = value);
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LogReadingDialog extends ConsumerStatefulWidget {
  const _LogReadingDialog();

  @override
  ConsumerState<_LogReadingDialog> createState() => _LogReadingDialogState();
}

class _LogReadingDialogState extends ConsumerState<_LogReadingDialog> {
  final _startController = TextEditingController();
  final _endController = TextEditingController();
  final _pagesController = TextEditingController(text: '2');

  @override
  void dispose() {
    _startController.dispose();
    _endController.dispose();
    _pagesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomDialog(
      title: 'Log reading',
      icon: LifeOsIcons.quran,
      maxWidth: 420,
      actions: [
        SecondaryButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        PrimaryButton(
          color: LifeOsTokens.accentQuran,
          foregroundColor: LifeOsTokens.bgPrimary,
          onPressed: () async {
            if (_startController.text.trim().isEmpty ||
                _endController.text.trim().isEmpty) {
              return;
            }
            final now = ref.read(clockProvider).nowUtc();
            await ref.read(quranRepositoryProvider).logReading(
                  id: ref.read(idGeneratorProvider).nextId(),
                  logDate: formatDateKey(now.toLocal()),
                  startReference: _startController.text,
                  endReference: _endController.text,
                  pagesRead: double.tryParse(_pagesController.text.trim()) ?? 0,
                  now: now,
                );
            if (context.mounted) Navigator.of(context).pop();
          },
          child: const Text('Save'),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _startController,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'From'),
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          TextField(
            controller: _endController,
            decoration: const InputDecoration(labelText: 'To'),
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          TextField(
            controller: _pagesController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Pages read'),
          ),
        ],
      ),
    );
  }
}
