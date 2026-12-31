import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/lifeos_widgets.dart';
import '../../data/study_center_providers.dart';
import '../../domain/study_models.dart';
import '../../domain/study_timer_math.dart';

/// Subject management view: create, rename, assign colors & Lucide icons,
/// archive/unarchive, and inspect accumulated study time per subject.
class StudySubjectsView extends ConsumerStatefulWidget {
  const StudySubjectsView({super.key});

  @override
  ConsumerState<StudySubjectsView> createState() => _StudySubjectsViewState();
}

class _StudySubjectsViewState extends ConsumerState<StudySubjectsView> {
  bool _showArchived = false;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final subjectsAsync = ref.watch(studySubjectsStreamProvider);
    final sessions = ref.watch(studySessionsStreamProvider).value ?? const [];
    final completed = sessions
        .where((s) => s.status == StudySessionStatus.completed)
        .toList(growable: false);

    final allSubjects = subjectsAsync.value ?? const <StudySubjectItem>[];
    final archivedCount = allSubjects.where((s) => s.isArchived).length;
    final visible = _showArchived
        ? allSubjects
        : allSubjects.where((s) => !s.isArchived).toList(growable: false);

    // Aggregate exact seconds and session count by subjectId (fallback to name).
    final secBySubjectId = <String, int>{};
    final countBySubjectId = <String, int>{};
    for (final s in completed) {
      if (s.subjectId != null) {
        secBySubjectId[s.subjectId!] =
            (secBySubjectId[s.subjectId!] ?? 0) + s.effectiveStudySeconds;
        countBySubjectId[s.subjectId!] =
            (countBySubjectId[s.subjectId!] ?? 0) + 1;
      }
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 520;
        final hPad = isCompact ? LifeOsTokens.spaceMd : LifeOsTokens.spaceLg;
        final crossCount = constraints.maxWidth >= 960
            ? 3
            : (constraints.maxWidth >= 600 ? 2 : 1);

        return ListView(
          padding: EdgeInsetsDirectional.fromSTEB(
            hPad,
            LifeOsTokens.spaceMd,
            hPad,
            LifeOsTokens.spaceXl,
          ),
          children: [
            Wrap(
              spacing: LifeOsTokens.spaceSm,
              runSpacing: LifeOsTokens.spaceSm,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${allSubjects.length - archivedCount} active',
                      style: LifeOsTokens.bodySmall(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (archivedCount > 0) ...[
                      const SizedBox(width: 12),
                      LifeOsFilterChip(
                        label: _showArchived
                            ? 'Showing archived ($archivedCount)'
                            : 'Show archived ($archivedCount)',
                        icon: LifeOsIcons.archive,
                        selected: _showArchived,
                        onSelected: (v) => setState(() => _showArchived = v),
                      ),
                    ],
                  ],
                ),
                PrimaryButton(
                  icon: LifeOsIcons.add,
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => const _SubjectFormDialog(),
                  ),
                  child: const Text('New Subject'),
                ),
              ],
            ),
            const SizedBox(height: LifeOsTokens.spaceMd),

            if (subjectsAsync.isLoading)
              const LoadingSkeleton(height: 120)
            else if (visible.isEmpty)
              ElevatedCard(
                padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceXl),
                child: EmptyState(
                  icon: LifeOsIcons.subject,
                  iconColor: LifeOsTokens.primary,
                  title: _showArchived
                      ? 'No subjects found'
                      : 'Create your first subject',
                  subtitle:
                      'Group sessions by subject with colors, icons, and optional target hours. Archived subjects remain linked to history.',
                  actionLabel: 'New Subject',
                  onAction: () => showDialog<void>(
                    context: context,
                    builder: (_) => const _SubjectFormDialog(),
                  ),
                ),
              )
            else
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: crossCount,
                  mainAxisSpacing: LifeOsTokens.spaceMd,
                  crossAxisSpacing: LifeOsTokens.spaceMd,
                  mainAxisExtent: 162,
                ),
                itemCount: visible.length,
                itemBuilder: (context, index) {
                  final subject = visible[index];
                  final studySec = secBySubjectId[subject.id] ?? 0;
                  final count = countBySubjectId[subject.id] ?? 0;
                  final targetSec = subject.targetHours * 3600;
                  final ratio = targetSec > 0
                      ? (studySec / targetSec).clamp(0.0, 1.0)
                      : 0.0;

                  return ElevatedCard(
                    padding: const EdgeInsetsDirectional.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: subject.color.withValues(alpha: 0.16),
                                borderRadius: LifeOsTokens.borderRadius(
                                  LifeOsTokens.radiusSm,
                                ),
                                border: Border.all(
                                  color: subject.color.withValues(alpha: 0.32),
                                ),
                              ),
                              child: Icon(
                                subject.icon,
                                size: 17,
                                color: subject.color,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    subject.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall
                                        ?.copyWith(
                                          color: subject.isArchived
                                              ? surfaces.textMuted
                                              : null,
                                        ),
                                  ),
                                  Text(
                                    subject.isArchived
                                        ? 'Archived'
                                        : (subject.code ?? 'Subject'),
                                    style: LifeOsTokens.caption(
                                      color: surfaces.textMuted,
                                      size: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            LifeOsIconButton(
                              icon: LifeOsIcons.edit,
                              tooltip: 'Edit subject',
                              size: 28,
                              iconSize: 14,
                              onPressed: () => showDialog<void>(
                                context: context,
                                builder: (_) =>
                                    _SubjectFormDialog(existing: subject),
                              ),
                            ),
                            LifeOsIconButton(
                              icon: subject.isArchived
                                  ? LifeOsIcons.refresh
                                  : LifeOsIcons.archive,
                              tooltip: subject.isArchived
                                  ? 'Restore subject'
                                  : 'Archive subject',
                              size: 28,
                              iconSize: 14,
                              onPressed: () => ref
                                  .read(studyCenterRepositoryProvider)
                                  .setSubjectArchived(
                                    id: subject.id,
                                    archived: !subject.isArchived,
                                    nowUtc: DateTime.now().toUtc(),
                                  ),
                            ),
                          ],
                        ),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              StudyTimerMath.formatCompact(studySec),
                              style: LifeOsTokens.numeric(
                                color: Theme.of(context).colorScheme.onSurface,
                                size: 22,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              '$count ${count == 1 ? 'session' : 'sessions'}',
                              style: LifeOsTokens.caption(
                                color: surfaces.textMuted,
                                size: 11.5,
                              ),
                            ),
                          ],
                        ),
                        if (subject.targetHours > 0)
                          ProgressBar(
                            value: ratio,
                            color: subject.color,
                            height: 3.5,
                            label:
                                'Target ${subject.targetHours.toStringAsFixed(0)}h',
                            showPercentage: true,
                          )
                        else
                          Text(
                            'No hour target set',
                            style: LifeOsTokens.caption(
                              color: surfaces.textMuted,
                              size: 11,
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
          ],
        );
      },
    );
  }
}

class _SubjectFormDialog extends ConsumerStatefulWidget {
  const _SubjectFormDialog({this.existing});

  final StudySubjectItem? existing;

  @override
  ConsumerState<_SubjectFormDialog> createState() => _SubjectFormDialogState();
}

class _SubjectFormDialogState extends ConsumerState<_SubjectFormDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _codeCtrl;
  late final TextEditingController _targetCtrl;
  late String _colorHex;
  late String _iconName;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _codeCtrl = TextEditingController(text: e?.code ?? '');
    _targetCtrl = TextEditingController(
      text: e != null && e.targetHours > 0
          ? e.targetHours.toStringAsFixed(0)
          : '',
    );
    _colorHex = e?.colorHex ?? kStudySubjectPalette.first;
    _iconName = e?.iconName ?? 'bookOpen';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    _targetCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    final surfaces = LifeOsSurfaceColors.of(context);

    return CustomDialog(
      title: isEdit ? 'Edit Subject' : 'New Subject',
      icon: LifeOsIcons.subject,
      maxWidth: 440,
      actions: [
        SecondaryButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        PrimaryButton(
          onPressed: () async {
            final name = _nameCtrl.text.trim();
            if (name.isEmpty) return;
            final target = double.tryParse(_targetCtrl.text.trim()) ?? 0;
            final repo = ref.read(studyCenterRepositoryProvider);
            final now = DateTime.now().toUtc();
            if (isEdit) {
              await repo.updateSubject(
                id: widget.existing!.id,
                name: name,
                code: _codeCtrl.text,
                colorHex: _colorHex,
                iconName: _iconName,
                targetHours: target,
                nowUtc: now,
              );
            } else {
              await repo.createSubject(
                name: name,
                code: _codeCtrl.text,
                colorHex: _colorHex,
                iconName: _iconName,
                targetHours: target,
                nowUtc: now,
              );
            }
            if (context.mounted) Navigator.of(context).pop();
          },
          child: Text(isEdit ? 'Save' : 'Create'),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nameCtrl,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Subject name'),
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _codeCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Code (optional)',
                  ),
                ),
              ),
              const SizedBox(width: LifeOsTokens.spaceMd),
              Expanded(
                child: TextField(
                  controller: _targetCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Target hours',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          Text(
            'COLOR',
            style: LifeOsTokens.sectionOverline(color: surfaces.textMuted),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final hex in kStudySubjectPalette)
                GestureDetector(
                  onTap: () => setState(() => _colorHex = hex),
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: parseHexColor(hex),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: _colorHex == hex
                            ? Colors.white
                            : Colors.transparent,
                        width: 2,
                      ),
                    ),
                    child: _colorHex == hex
                        ? const Icon(
                            LifeOsIcons.check,
                            size: 14,
                            color: Colors.white,
                          )
                        : null,
                  ),
                ),
            ],
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          Text(
            'ICON',
            style: LifeOsTokens.sectionOverline(color: surfaces.textMuted),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final entry in kStudySubjectIcons.entries)
                GestureDetector(
                  onTap: () => setState(() => _iconName = entry.key),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: _iconName == entry.key
                          ? parseHexColor(_colorHex).withValues(alpha: 0.2)
                          : surfaces.canvasBackground,
                      borderRadius: LifeOsTokens.borderRadius(
                        LifeOsTokens.radiusSm,
                      ),
                      border: Border.all(
                        color: _iconName == entry.key
                            ? parseHexColor(_colorHex)
                            : surfaces.subtleBorder,
                      ),
                    ),
                    child: Icon(
                      entry.value,
                      size: 16,
                      color: _iconName == entry.key
                          ? parseHexColor(_colorHex)
                          : surfaces.textMuted,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
