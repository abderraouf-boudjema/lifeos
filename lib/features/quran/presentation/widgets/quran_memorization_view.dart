import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../../../core/services/core_providers.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/lifeos_widgets.dart';
import '../../data/quran_repository.dart';
import '../../domain/quran_intelligence.dart';
import '../../domain/quran_models.dart';
import '../../domain/quran_reference.dart';
import 'quran_visual_tokens.dart';

/// Structured memorization passages workspace with overlap detection,
/// live page/Juz/Hizb preview, Edit, Split, Merge, Delete, adaptive Revision
/// dialog, and per-passage Revision History.
class QuranMemorizationView extends ConsumerStatefulWidget {
  const QuranMemorizationView({
    super.key,
    required this.mushaf,
    required this.passages,
    required this.revisionHistory,
    required this.prefs,
  });

  final MadinahMushafReference mushaf;
  final List<QuranProgressItem> passages;
  final List<QuranRevisionHistoryItem> revisionHistory;
  final QuranPreferencesData prefs;

  @override
  ConsumerState<QuranMemorizationView> createState() =>
      _QuranMemorizationViewState();
}

class _QuranMemorizationViewState extends ConsumerState<QuranMemorizationView> {
  MasteryLevel? _masteryFilter;
  bool _dueOnly = false;

  @override
  Widget build(BuildContext context) {
    final nowLocal = DateTime.now();

    final filtered = widget.passages.where((p) {
      if (_masteryFilter != null && p.masteryLevel != _masteryFilter) {
        return false;
      }
      if (_dueOnly) {
        final st = p.revisionStateAt(nowLocal);
        if (st != RevisionState.due &&
            st != RevisionState.overdue &&
            st != RevisionState.needsReinforcement) {
          return false;
        }
      }
      return true;
    }).toList(growable: false);

    return ListView(
      padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                LifeOsFilterChip(
                  label: 'All (${widget.passages.length})',
                  selected: _masteryFilter == null && !_dueOnly,
                  onSelected: (_) => setState(() {
                    _masteryFilter = null;
                    _dueOnly = false;
                  }),
                ),
                LifeOsFilterChip(
                  label: 'Due / Reinforce',
                  selected: _dueOnly,
                  onSelected: (_) => setState(() => _dueOnly = !_dueOnly),
                ),
                for (final m in MasteryLevel.values)
                  LifeOsFilterChip(
                    label: m.label,
                    selected: _masteryFilter == m,
                    onSelected: (_) => setState(
                      () => _masteryFilter = _masteryFilter == m ? null : m,
                    ),
                  ),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SecondaryButton(
                  height: 36,
                  icon: LifeOsIcons.sliders,
                  onPressed: () => showQuranSchedulerSettingsDialog(
                    context,
                    prefs: widget.prefs,
                  ),
                  child: const Text('Schedule rules'),
                ),
                const SizedBox(width: 8),
                PrimaryButton(
                  height: 36,
                  color: LifeOsTokens.accentQuran,
                  foregroundColor: LifeOsTokens.bgPrimary,
                  icon: LifeOsIcons.add,
                  onPressed: () => showAddOrEditPassageDialog(
                    context,
                    mushaf: widget.mushaf,
                    existingPassages: widget.passages,
                  ),
                  child: const Text('Add passage'),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: LifeOsTokens.spaceMd),
        if (filtered.isEmpty)
          ElevatedCard(
            padding: const EdgeInsets.all(LifeOsTokens.spaceXl),
            child: EmptyState(
              icon: LifeOsIcons.quran,
              iconColor: LifeOsTokens.accentQuran,
              title: widget.passages.isEmpty
                  ? 'No memorization passages yet'
                  : 'No passages match your filters',
              subtitle:
                  'Record verse ranges (e.g., Al-Qasas 1–5) to map pages, Juz, Hizb, and schedule revisions.',
            ),
          )
        else
          for (int i = 0; i < filtered.length; i++) ...[
            if (i > 0) const SizedBox(height: LifeOsTokens.spaceSm),
            _PassageCard(
              passage: filtered[i],
              mushaf: widget.mushaf,
              allPassages: widget.passages,
              history: widget.revisionHistory
                  .where((h) => h.passageId == filtered[i].id)
                  .toList(growable: false),
              prefs: widget.prefs,
            ),
          ],
      ],
    );
  }
}

class _PassageCard extends ConsumerWidget {
  const _PassageCard({
    required this.passage,
    required this.mushaf,
    required this.allPassages,
    required this.history,
    required this.prefs,
  });

  final QuranProgressItem passage;
  final MadinahMushafReference mushaf;
  final List<QuranProgressItem> allPassages;
  final List<QuranRevisionHistoryItem> history;
  final QuranPreferencesData prefs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final meta = mushaf.surahByNumber(passage.surahNumber);
    final loc = mushaf.locateRange(
      passage.surahNumber,
      passage.ayahFrom,
      passage.ayahTo,
    );
    final revState = passage.revisionStateAt(DateTime.now());
    final nextStr = passage.nextRevisionAt != null
        ? DateFormat('MMM d').format(passage.nextRevisionAt!.toLocal())
        : null;
    final mergeCandidates = allPassages
        .where(
          (p) => p.id != passage.id && p.surahNumber == passage.surahNumber,
        )
        .toList(growable: false);

    return ElevatedCard(
      borderColor: passage.masteryLevel == MasteryLevel.needsReinforcement
          ? LifeOsTokens.warning.withValues(alpha: 0.4)
          : surfaces.subtleBorder,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: passage.masteryLevel.color,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            '${meta.transliteration} · ${passage.ayahFrom}–${passage.ayahTo}',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Directionality(
                          textDirection: TextDirection.rtl,
                          child: Text(
                            meta.arabicName,
                            style: QuranVisualTokens.arabic(
                              size: 16,
                              color: QuranVisualTokens.emerald,
                              weight: FontWeight.w700,
                              height: 1.2,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      '${passage.verseCount} verses · ${loc.pageLabel} · ${loc.juzLabel} · ${loc.hizbLabel}'
                      ' · ${passage.revisionCount} rev'
                      '${nextStr != null ? ' · Next $nextStr' : ''}',
                      style: LifeOsTokens.caption(
                        color: surfaces.textMuted,
                        size: 11,
                      ),
                    ),
                    if (passage.startedAt != null ||
                        passage.completedAt != null)
                      Text(
                        'Started ${DateFormat('MMM d, y').format(passage.startedAt!.toLocal())}'
                        '${passage.completedAt != null ? ' · Completed ${DateFormat('MMM d, y').format(passage.completedAt!.toLocal())}' : ' · In progress'}',
                        style: LifeOsTokens.caption(
                          color: surfaces.textMuted,
                          size: 10.4,
                        ),
                      ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: revState.color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text(
                  revState.label,
                  style: LifeOsTokens.caption(
                    color: revState.color,
                    size: 10.4,
                    weight: LifeOsTokens.weightMedium,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              SecondaryButton(
                height: 30,
                onPressed: () => showRecordRevisionDialog(
                  context,
                  passage: passage,
                  prefs: prefs,
                ),
                child: const Text('Revise', style: TextStyle(fontSize: 11.5)),
              ),
              PopupMenuButton<String>(
                icon: Icon(
                  LifeOsIcons.more,
                  size: 15,
                  color: surfaces.textMuted,
                ),
                onSelected: (action) async {
                  switch (action) {
                    case 'edit':
                      await showAddOrEditPassageDialog(
                        context,
                        mushaf: mushaf,
                        existingPassages: allPassages,
                        editing: passage,
                      );
                    case 'split':
                      if (passage.ayahTo > passage.ayahFrom) {
                        await _showSplitDialog(context, ref);
                      }
                    case 'merge':
                      if (mergeCandidates.isNotEmpty) {
                        await _showMergeDialog(context, ref, mergeCandidates);
                      }
                    case 'history':
                      await _showHistoryDialog(context);
                    case 'delete':
                      await _confirmDelete(context, ref);
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'edit', child: Text('Edit passage')),
                  if (passage.ayahTo > passage.ayahFrom)
                    const PopupMenuItem(value: 'split', child: Text('Split range')),
                  if (mergeCandidates.isNotEmpty)
                    const PopupMenuItem(
                      value: 'merge',
                      child: Text('Merge with passage'),
                    ),
                  PopupMenuItem(
                    value: 'history',
                    child: Text('Revision history (${history.length})'),
                  ),
                  const PopupMenuDivider(),
                  const PopupMenuItem(
                    value: 'delete',
                    child: Text(
                      'Delete passage',
                      style: TextStyle(color: LifeOsTokens.error),
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (passage.notes.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              passage.notes,
              style: LifeOsTokens.caption(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                size: 11.5,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _showSplitDialog(BuildContext context, WidgetRef ref) async {
    var splitAt = (passage.ayahFrom + passage.ayahTo) ~/ 2;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => CustomDialog(
          title: 'Split passage',
          subtitle:
              '${passage.surahName} ${passage.ayahFrom}–$splitAt and ${splitAt + 1}–${passage.ayahTo}',
          icon: LifeOsIcons.version,
          maxWidth: 400,
          actions: [
            SecondaryButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            PrimaryButton(
              color: LifeOsTokens.accentQuran,
              foregroundColor: LifeOsTokens.bgPrimary,
              onPressed: () async {
                await ref.read(quranRepositoryProvider).splitPassage(
                      passage: passage,
                      splitAfterAyah: splitAt,
                      newPartId: ref.read(idGeneratorProvider).nextId(),
                      now: ref.read(clockProvider).nowUtc(),
                    );
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('Split'),
            ),
          ],
          child: Slider(
            value: splitAt.toDouble(),
            min: passage.ayahFrom.toDouble(),
            max: (passage.ayahTo - 1).toDouble(),
            divisions: (passage.ayahTo - passage.ayahFrom - 1).clamp(1, 300),
            label: 'After verse $splitAt',
            activeColor: LifeOsTokens.accentQuran,
            onChanged: (v) => setD(() => splitAt = v.round()),
          ),
        ),
      ),
    );
  }

  Future<void> _showMergeDialog(
    BuildContext context,
    WidgetRef ref,
    List<QuranProgressItem> candidates,
  ) async {
    var selected = candidates.first;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => CustomDialog(
          title: 'Merge passage',
          subtitle: 'Combines verse ranges safely (history preserved).',
          icon: LifeOsIcons.layers,
          maxWidth: 400,
          actions: [
            SecondaryButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            PrimaryButton(
              color: LifeOsTokens.accentQuran,
              foregroundColor: LifeOsTokens.bgPrimary,
              onPressed: () async {
                await ref.read(quranRepositoryProvider).mergePassages(
                      first: passage,
                      second: selected,
                      now: ref.read(clockProvider).nowUtc(),
                    );
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('Merge'),
            ),
          ],
          child: DropdownButtonFormField<QuranProgressItem>(
            initialValue: selected,
            decoration: const InputDecoration(labelText: 'Merge with'),
            items: [
              for (final c in candidates)
                DropdownMenuItem(
                  value: c,
                  child: Text('Verses ${c.ayahFrom}–${c.ayahTo} (${c.masteryLevel.label})'),
                ),
            ],
            onChanged: (v) {
              if (v != null) setD(() => selected = v);
            },
          ),
        ),
      ),
    );
  }

  Future<void> _showHistoryDialog(BuildContext context) {
    final df = DateFormat('MMM d, y · HH:mm');
    return showDialog<void>(
      context: context,
      builder: (ctx) => CustomDialog(
        title: 'Revision history',
        subtitle: '${passage.surahName} ${passage.ayahFrom}–${passage.ayahTo}',
        icon: LifeOsIcons.history,
        maxWidth: 460,
        actions: [
          SecondaryButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
        child: history.isEmpty
            ? const Text('No revisions recorded for this passage yet.')
            : ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 300),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: history.length,
                  itemBuilder: (_, idx) {
                    final h = history[idx];
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: h.outcome.color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      title: Text(
                        '${h.outcome.label} · ${h.previousIntervalDays}d → ${h.newIntervalDays}d',
                      ),
                      subtitle: Text(
                        '${df.format(h.reviewedAt.toLocal())}'
                        '${h.mistakesCount > 0 ? ' · ${h.mistakesCount} mistakes' : ''}'
                        '${h.difficultRange != null && h.difficultRange!.isNotEmpty ? ' · Difficult: ${h.difficultRange}' : ''}'
                        '${h.notes.isNotEmpty ? ' — ${h.notes}' : ''}',
                      ),
                    );
                  },
                ),
              ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => CustomDialog(
        title: 'Delete passage?',
        icon: LifeOsIcons.delete,
        maxWidth: 380,
        actions: [
          SecondaryButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          PrimaryButton(
            color: LifeOsTokens.error,
            foregroundColor: Colors.white,
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
        child: Text(
          '${passage.surahName} ${passage.ayahFrom}–${passage.ayahTo} will be removed. Historical revision and session logs stay intact.',
        ),
      ),
    );
    if (ok == true) {
      await ref.read(quranRepositoryProvider).softDeletePassage(
            id: passage.id,
            now: ref.read(clockProvider).nowUtc(),
          );
    }
  }
}

/// Add or edit a memorization passage with live Madinah Mushaf location preview
/// and overlap warning.
Future<void> showAddOrEditPassageDialog(
  BuildContext context, {
  required MadinahMushafReference mushaf,
  required List<QuranProgressItem> existingPassages,
  QuranProgressItem? editing,
  int initialSurah = 1,
  int? initialFrom,
  int? initialTo,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _AddEditPassageDialog(
      mushaf: mushaf,
      existingPassages: existingPassages,
      editing: editing,
      initialSurah: editing?.surahNumber ?? initialSurah,
      initialFrom: editing?.ayahFrom ?? initialFrom ?? 1,
      initialTo: editing?.ayahTo ?? initialTo ?? 5,
    ),
  );
}

class _AddEditPassageDialog extends ConsumerStatefulWidget {
  const _AddEditPassageDialog({
    required this.mushaf,
    required this.existingPassages,
    required this.initialSurah,
    required this.initialFrom,
    required this.initialTo,
    this.editing,
  });

  final MadinahMushafReference mushaf;
  final List<QuranProgressItem> existingPassages;
  final QuranProgressItem? editing;
  final int initialSurah;
  final int initialFrom;
  final int initialTo;

  @override
  ConsumerState<_AddEditPassageDialog> createState() =>
      _AddEditPassageDialogState();
}

class _AddEditPassageDialogState extends ConsumerState<_AddEditPassageDialog> {
  late int _surahNumber;
  late final TextEditingController _fromCtrl;
  late final TextEditingController _toCtrl;
  late final TextEditingController _notesCtrl;
  late MasteryLevel _mastery;
  late DateTime _startedDate;
  DateTime? _completedDate;

  @override
  void initState() {
    super.initState();
    _surahNumber = widget.initialSurah;
    final maxV = widget.mushaf.surahByNumber(_surahNumber).verseCount;
    _fromCtrl = TextEditingController(
      text: '${widget.initialFrom.clamp(1, maxV)}',
    );
    _toCtrl = TextEditingController(
      text: '${widget.initialTo.clamp(1, maxV)}',
    );
    _notesCtrl = TextEditingController(text: widget.editing?.notes ?? '');
    _mastery = widget.editing?.masteryLevel ?? MasteryLevel.learning;
    final today = ref.read(clockProvider).nowUtc().toLocal();
    _startedDate = widget.editing?.startedAt?.toLocal() ?? today;
    _completedDate = widget.editing?.completedAt?.toLocal() ??
        (_mastery == MasteryLevel.memorized ? today : null);
  }

  @override
  void dispose() {
    _fromCtrl.dispose();
    _toCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final meta = widget.mushaf.surahByNumber(_surahNumber);
    final from = (int.tryParse(_fromCtrl.text.trim()) ?? 1)
        .clamp(1, meta.verseCount);
    final to = (int.tryParse(_toCtrl.text.trim()) ?? meta.verseCount)
        .clamp(from, meta.verseCount);
    final loc = widget.mushaf.locateRange(_surahNumber, from, to);
    final overlaps = QuranScheduler.findOverlaps(
      existing: widget.existingPassages,
      surahNumber: _surahNumber,
      ayahFrom: from,
      ayahTo: to,
      excludeId: widget.editing?.id,
    );

    return CustomDialog(
      title: widget.editing == null ? 'Add memorization passage' : 'Edit passage',
      icon: LifeOsIcons.quran,
      maxWidth: 460,
      actions: [
        SecondaryButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        PrimaryButton(
          color: LifeOsTokens.accentQuran,
          foregroundColor: LifeOsTokens.bgPrimary,
          onPressed: () async {
            final repo = ref.read(quranRepositoryProvider);
            final now = ref.read(clockProvider).nowUtc();
            final started = DateTime(
              _startedDate.year,
              _startedDate.month,
              _startedDate.day,
            );
            final completed = _completedDate == null
                ? null
                : DateTime(
                    _completedDate!.year,
                    _completedDate!.month,
                    _completedDate!.day,
                  );
            if (widget.editing == null) {
              await repo.addProgress(
                id: ref.read(idGeneratorProvider).nextId(),
                surahNumber: _surahNumber,
                surahName: meta.transliteration,
                ayahFrom: from,
                ayahTo: to,
                totalAyahs: meta.verseCount,
                status: _mastery.toLegacyStatus(),
                masteryLevel: _mastery,
                startedAt: started,
                completedAt: completed,
                nextRevisionAt: _mastery == MasteryLevel.memorized
                    ? (completed ?? now).add(const Duration(days: 1))
                    : null,
                notes: _notesCtrl.text,
                now: now,
              );
            } else {
              await repo.updatePassage(
                id: widget.editing!.id,
                ayahFrom: from,
                ayahTo: to,
                masteryLevel: _mastery,
                startedAt: started,
                completedAt: completed,
                clearCompletedAt: completed == null,
                notes: _notesCtrl.text,
                now: now,
              );
            }
            if (context.mounted) Navigator.of(context).pop();
          },
          child: Text(widget.editing == null ? 'Save' : 'Update'),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<int>(
            initialValue: _surahNumber,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Surah'),
            items: [
              for (final s in widget.mushaf.surahs)
                DropdownMenuItem(
                  value: s.number,
                  child: Text(
                    '${s.number}. ${s.transliteration} — ${s.arabicName} (${s.verseCount})',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: widget.editing != null
                ? null
                : (v) {
                    if (v != null) {
                      setState(() {
                        _surahNumber = v;
                        final maxNew = widget.mushaf.surahByNumber(v).verseCount;
                        _fromCtrl.text = '1';
                        _toCtrl.text = '${maxNew.clamp(1, 10)}';
                      });
                    }
                  },
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _fromCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: 'Start verse (1–${meta.verseCount})'),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _toCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'End verse'),
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Auto-derived exact Madinah Mushaf location
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: LifeOsTokens.accentQuran.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: LifeOsTokens.accentQuran.withValues(alpha: 0.25),
              ),
            ),
            child: Text(
              'Auto-mapped: ${loc.pageLabel} · ${loc.juzLabel} · ${loc.hizbLabel} · ${to - from + 1} verses',
              style: LifeOsTokens.caption(
                color: LifeOsTokens.accentQuran,
                size: 11.4,
                weight: LifeOsTokens.weightMedium,
              ),
            ),
          ),
          if (overlaps.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: LifeOsTokens.warning.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: LifeOsTokens.warning.withValues(alpha: 0.4),
                ),
              ),
              child: Text(
                'Overlaps with existing range(s): '
                '${overlaps.map((o) => '${o.ayahFrom}–${o.ayahTo}').join(', ')}. '
                'Saving keeps both records without overwriting history.',
                style: LifeOsTokens.caption(
                  color: LifeOsTokens.warning,
                  size: 11,
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          DropdownButtonFormField<MasteryLevel>(
            initialValue: _mastery,
            decoration: const InputDecoration(labelText: 'Mastery state'),
            items: [
              for (final m in MasteryLevel.values)
                DropdownMenuItem(value: m, child: Text(m.label)),
            ],
            onChanged: (v) {
              if (v != null) {
                setState(() {
                  _mastery = v;
                  if (v == MasteryLevel.memorized) {
                    _completedDate ??=
                        ref.read(clockProvider).nowUtc().toLocal();
                  } else {
                    _completedDate = null;
                  }
                });
              }
            },
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _PassageDateField(
                  label: 'Start date',
                  date: _startedDate,
                  onPick: (d) => setState(() => _startedDate = d),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _PassageDateField(
                  label: 'Completion date',
                  date: _completedDate,
                  hint: 'Not completed',
                  onPick: (d) => setState(() => _completedDate = d),
                  onClear: _completedDate != null
                      ? () => setState(() => _completedDate = null)
                      : null,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _notesCtrl,
            maxLines: 2,
            decoration: InputDecoration(
              labelText: 'Notes (optional)',
              hintStyle: TextStyle(color: surfaces.textMuted),
            ),
          ),
        ],
      ),
    );
  }
}

/// Adaptive revision dialog with transparent interval suggestion & manual override.
Future<void> showRecordRevisionDialog(
  BuildContext context, {
  required QuranProgressItem passage,
  required QuranPreferencesData prefs,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _RecordRevisionDialog(passage: passage, prefs: prefs),
  );
}

class _RecordRevisionDialog extends ConsumerStatefulWidget {
  const _RecordRevisionDialog({required this.passage, required this.prefs});

  final QuranProgressItem passage;
  final QuranPreferencesData prefs;

  @override
  ConsumerState<_RecordRevisionDialog> createState() =>
      _RecordRevisionDialogState();
}

class _RecordRevisionDialogState extends ConsumerState<_RecordRevisionDialog> {
  RevisionOutcome _outcome = RevisionOutcome.good;
  final _mistakesCtrl = TextEditingController(text: '0');
  final _diffCtrl = TextEditingController();
  final _durCtrl = TextEditingController(text: '10');
  final _notesCtrl = TextEditingController();
  DateTime? _manualNextDate;

  @override
  void dispose() {
    _mistakesCtrl.dispose();
    _diffCtrl.dispose();
    _durCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.read(clockProvider).nowUtc();
    final preview = QuranScheduler.computeNext(
      previousIntervalDays: widget.passage.intervalDays,
      outcome: _outcome,
      currentMastery: widget.passage.masteryLevel,
      prefs: widget.prefs,
      reviewedAtUtc: now,
    );
    final effectiveDate = (_manualNextDate ?? preview.nextRevisionAt).toLocal();
    final df = DateFormat('EEE, MMM d');

    return CustomDialog(
      title: 'Record revision',
      subtitle:
          '${widget.passage.surahName} ${widget.passage.ayahFrom}–${widget.passage.ayahTo}',
      icon: LifeOsIcons.revision,
      maxWidth: 460,
      actions: [
        SecondaryButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        PrimaryButton(
          color: LifeOsTokens.accentQuran,
          foregroundColor: LifeOsTokens.bgPrimary,
          onPressed: () async {
            final ids = ref.read(idGeneratorProvider);
            await ref.read(quranRepositoryProvider).recordAdaptiveRevision(
                  historyId: ids.nextId(),
                  sessionId: ids.nextId(),
                  passage: widget.passage,
                  outcome: _outcome,
                  durationSeconds:
                      (int.tryParse(_durCtrl.text.trim()) ?? 10) * 60,
                  mistakesCount: int.tryParse(_mistakesCtrl.text.trim()) ?? 0,
                  difficultRange: _diffCtrl.text,
                  notes: _notesCtrl.text,
                  manualNextRevisionAt: _manualNextDate,
                  prefs: widget.prefs,
                  now: now,
                );
            if (context.mounted) Navigator.of(context).pop();
          },
          child: const Text('Save revision'),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final o in RevisionOutcome.values)
                ChoiceChip(
                  label: Text(o.label),
                  selected: _outcome == o,
                  selectedColor: o.color.withValues(alpha: 0.25),
                  onSelected: (_) => setState(() => _outcome = o),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _durCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Minutes'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _mistakesCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Mistakes'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _diffCtrl,
            decoration: const InputDecoration(
              labelText: 'Difficult verses (optional)',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _notesCtrl,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Notes (optional)'),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: LifeOsTokens.highlightCyan.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Next review: ${df.format(effectiveDate)} '
                    '(${_manualNextDate != null ? 'manual' : 'suggested: ${preview.newIntervalDays}d'})',
                    style: LifeOsTokens.caption(
                      color: LifeOsTokens.highlightCyan,
                      size: 11.2,
                    ),
                  ),
                ),
                GhostButton(
                  color: LifeOsTokens.highlightCyan,
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: effectiveDate,
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (picked != null && mounted) {
                      setState(() => _manualNextDate = picked.toUtc());
                    }
                  },
                  child: const Text('Override'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> showQuranSchedulerSettingsDialog(
  BuildContext context, {
  required QuranPreferencesData prefs,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _SchedulerSettingsDialog(prefs: prefs),
  );
}

class _SchedulerSettingsDialog extends ConsumerStatefulWidget {
  const _SchedulerSettingsDialog({required this.prefs});

  final QuranPreferencesData prefs;

  @override
  ConsumerState<_SchedulerSettingsDialog> createState() =>
      _SchedulerSettingsDialogState();
}

class _SchedulerSettingsDialogState
    extends ConsumerState<_SchedulerSettingsDialog> {
  late final _excCtrl = TextEditingController(
    text: widget.prefs.excellentFactor.toStringAsFixed(1),
  );
  late final _goodCtrl = TextEditingController(
    text: widget.prefs.goodFactor.toStringAsFixed(1),
  );
  late final _diffCtrl = TextEditingController(
    text: widget.prefs.difficultFactor.toStringAsFixed(1),
  );
  late final _maxCtrl = TextEditingController(
    text: '${widget.prefs.maxIntervalDays}',
  );

  @override
  void dispose() {
    _excCtrl.dispose();
    _goodCtrl.dispose();
    _diffCtrl.dispose();
    _maxCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomDialog(
      title: 'Revision scheduling rules',
      subtitle: 'Adjust multipliers used to suggest the next review date.',
      icon: LifeOsIcons.sliders,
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
            await ref.read(quranRepositoryProvider).savePreferences(
                  id: ref.read(idGeneratorProvider).nextId(),
                  prefs: QuranPreferencesData(
                    excellentFactor:
                        (double.tryParse(_excCtrl.text) ?? 2.0).clamp(1.1, 4.0),
                    goodFactor:
                        (double.tryParse(_goodCtrl.text) ?? 1.3).clamp(1.0, 3.0),
                    difficultFactor:
                        (double.tryParse(_diffCtrl.text) ?? 0.7).clamp(0.2, 1.0),
                    maxIntervalDays:
                        (int.tryParse(_maxCtrl.text) ?? 60).clamp(7, 365),
                  ),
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
            controller: _excCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Excellent multiplier (e.g. 2.0x)',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _goodCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Good multiplier (e.g. 1.3x)',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _diffCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Difficult multiplier (e.g. 0.7x)',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _maxCtrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Maximum interval (days)',
            ),
          ),
        ],
      ),
    );
  }
}

class _PassageDateField extends StatelessWidget {
  const _PassageDateField({
    required this.label,
    required this.date,
    required this.onPick,
    this.onClear,
    this.hint,
  });

  final String label;
  final DateTime? date;
  final ValueChanged<DateTime> onPick;
  final VoidCallback? onClear;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final df = DateFormat('MMM d, y');
    return OutlinedButton.icon(
      onPressed: () async {
        final now = DateTime.now();
        final picked = await showDatePicker(
          context: context,
          initialDate: date ?? now,
          firstDate: DateTime(now.year - 15),
          lastDate: DateTime(now.year + 5),
        );
        if (picked != null) onPick(picked);
      },
      icon: Icon(
        LifeOsIcons.calendar,
        size: 15,
        color: date != null ? LifeOsTokens.accentQuran : surfaces.textMuted,
      ),
      label: Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: LifeOsTokens.caption(
                color: surfaces.textMuted,
                size: 9.8,
              ),
            ),
            Text(
              date != null ? df.format(date!) : (hint ?? 'Select date'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: LifeOsTokens.caption(
                color: date != null
                    ? Theme.of(context).colorScheme.onSurface
                    : surfaces.textMuted,
                size: 11.4,
                weight: LifeOsTokens.weightMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
