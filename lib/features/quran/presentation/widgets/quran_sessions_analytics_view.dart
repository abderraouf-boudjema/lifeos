import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/services/core_providers.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/lifeos_widgets.dart';
import '../../../ambient_audio/data/ambient_audio_controller.dart';
import '../../../ambient_audio/domain/audio_models.dart';
import '../../data/quran_repository.dart';
import '../../domain/quran_intelligence.dart';
import '../../domain/quran_models.dart';
import '../../domain/quran_reference.dart';
import 'quran_visual_tokens.dart';

/// Unified Quran Sessions view covering all 5 activities:
/// Memorization, Revision, Recitation, Reading, and Listening.
///
/// Reuses the single global [ambientAudioControllerProvider] for Quran audio —
/// never creates a second audio player.
class QuranSessionsView extends ConsumerStatefulWidget {
  const QuranSessionsView({
    super.key,
    required this.mushaf,
    required this.passages,
    required this.sessions,
    required this.onPlaySurahAudio,
  });

  final MadinahMushafReference mushaf;
  final List<QuranProgressItem> passages;
  final List<QuranSessionItem> sessions;
  final void Function(int surahNumber) onPlaySurahAudio;

  @override
  ConsumerState<QuranSessionsView> createState() => _QuranSessionsViewState();
}

class _QuranSessionsViewState extends ConsumerState<QuranSessionsView> {
  QuranSessionType? _typeFilter;
  QuranSessionStatus? _statusFilter;
  Timer? _tickTimer;

  @override
  void initState() {
    super.initState();
    // Refresh live elapsed display only while an active session exists.
    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && widget.sessions.any((s) => s.status == QuranSessionStatus.active)) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _tickTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final activeSessions = widget.sessions
        .where((s) => s.status == QuranSessionStatus.active)
        .toList(growable: false);

    final filtered = widget.sessions.where((s) {
      if (_typeFilter != null && s.sessionType != _typeFilter) return false;
      if (_statusFilter != null && s.status != _statusFilter) return false;
      return true;
    }).toList(growable: false);

    return ListView(
      padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
      children: [
        // Active live session banner(s) — timestamp-based so restarts never lose time.
        for (final active in activeSessions) ...[
          _ActiveSessionBanner(
            session: active,
            mushaf: widget.mushaf,
            onFinish: (status) => _finishSessionDialog(context, active, status),
          ),
          const SizedBox(height: LifeOsTokens.spaceSm),
        ],

        // Quick-start & manual log actions
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Text(
              'UNIFIED QURAN SESSIONS',
              style: LifeOsTokens.sectionOverline(color: surfaces.textMuted),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                SecondaryButton(
                  height: 34,
                  icon: LifeOsIcons.play,
                  onPressed: () => _startLiveSessionDialog(context),
                  child: const Text('Start live session'),
                ),
                PrimaryButton(
                  height: 34,
                  color: LifeOsTokens.accentQuran,
                  foregroundColor: LifeOsTokens.bgPrimary,
                  icon: LifeOsIcons.add,
                  onPressed: () => showLogQuranSessionDialog(
                    context,
                    mushaf: widget.mushaf,
                    passages: widget.passages,
                  ),
                  child: const Text('Log session'),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: LifeOsTokens.spaceMd),

        // Global Audio integration card (single shared engine)
        _QuranAudioIntegrationCard(
          mushaf: widget.mushaf,
          onLogListening: (surahNumber, minutes) =>
              _showLogListeningDialog(context, surahNumber, minutes),
        ),
        const SizedBox(height: LifeOsTokens.spaceLg),

        // Filters
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              LifeOsFilterChip(
                label: 'All (${widget.sessions.length})',
                selected: _typeFilter == null && _statusFilter == null,
                onSelected: (_) => setState(() {
                  _typeFilter = null;
                  _statusFilter = null;
                }),
              ),
              const SizedBox(width: 6),
              for (final t in QuranSessionType.values) ...[
                LifeOsFilterChip(
                  label: t.label,
                  selected: _typeFilter == t,
                  onSelected: (_) => setState(
                    () => _typeFilter = _typeFilter == t ? null : t,
                  ),
                ),
                const SizedBox(width: 6),
              ],
              const SizedBox(width: 8),
              LifeOsFilterChip(
                label: 'Interrupted',
                selected: _statusFilter == QuranSessionStatus.interrupted,
                onSelected: (_) => setState(
                  () => _statusFilter =
                      _statusFilter == QuranSessionStatus.interrupted
                          ? null
                          : QuranSessionStatus.interrupted,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: LifeOsTokens.spaceMd),

        if (filtered.isEmpty)
          const ElevatedCard(
            padding: EdgeInsets.all(LifeOsTokens.spaceXl),
            child: EmptyState(
              icon: LifeOsIcons.history,
              iconColor: LifeOsTokens.accentQuran,
              title: 'No sessions recorded yet',
              subtitle:
                  'Track memorization, revision, recitation, reading, and listening sessions here.',
            ),
          )
        else
          for (int i = 0; i < filtered.length; i++) ...[
            if (i > 0) const SizedBox(height: LifeOsTokens.spaceSm),
            _SessionHistoryRow(
              session: filtered[i],
              mushaf: widget.mushaf,
              linkedPassage: filtered[i].passageId == null
                  ? null
                  : widget.passages
                      .where((p) => p.id == filtered[i].passageId)
                      .firstOrNull,
            ),
          ],
      ],
    );
  }

  Future<void> _startLiveSessionDialog(BuildContext context) async {
    var type = QuranSessionType.memorization;
    int? surahNumber = widget.passages.isNotEmpty
        ? widget.passages.first.surahNumber
        : 1;
    final notesCtrl = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => CustomDialog(
          title: 'Start live Quran session',
          subtitle: 'Elapsed time is saved via start timestamp even if closed.',
          icon: LifeOsIcons.play,
          maxWidth: 420,
          actions: [
            SecondaryButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            PrimaryButton(
              color: LifeOsTokens.accentQuran,
              foregroundColor: LifeOsTokens.bgPrimary,
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Start'),
            ),
          ],
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<QuranSessionType>(
                initialValue: type,
                decoration: const InputDecoration(labelText: 'Activity'),
                items: [
                  for (final t in QuranSessionType.values)
                    DropdownMenuItem(value: t, child: Text(t.label)),
                ],
                onChanged: (v) {
                  if (v != null) setD(() => type = v);
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int?>(
                initialValue: surahNumber,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Surah (optional)'),
                items: [
                  const DropdownMenuItem<int?>(
                    value: null,
                    child: Text('General / unspecified'),
                  ),
                  for (final s in widget.mushaf.surahs)
                    DropdownMenuItem<int?>(
                      value: s.number,
                      child: Text(
                        '${s.number}. ${s.transliteration} — ${s.arabicName}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (v) => setD(() => surahNumber = v),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: notesCtrl,
                decoration: const InputDecoration(labelText: 'Focus note'),
              ),
            ],
          ),
        ),
      ),
    );

    if (confirmed == true) {
      final now = ref.read(clockProvider).nowUtc();
      await ref.read(quranRepositoryProvider).logSession(
            id: ref.read(idGeneratorProvider).nextId(),
            sessionType: type,
            surahNumber: surahNumber,
            startedAt: now,
            endedAt: null,
            durationSeconds: 0,
            status: QuranSessionStatus.active,
            notes: notesCtrl.text,
            now: now,
          );
    }
    notesCtrl.dispose();
  }

  Future<void> _finishSessionDialog(
    BuildContext context,
    QuranSessionItem active,
    QuranSessionStatus targetStatus,
  ) async {
    final now = ref.read(clockProvider).nowUtc();
    final elapsedSec = now.difference(active.startedAt).inSeconds.clamp(1, 86400);
    RevisionOutcome? outcome;
    final mistakesCtrl = TextEditingController(text: '0');
    final diffCtrl = TextEditingController(text: active.difficultRange ?? '');
    final notesCtrl = TextEditingController(text: active.notes);

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => CustomDialog(
          title: targetStatus == QuranSessionStatus.completed
              ? 'Complete session'
              : 'Save interrupted session',
          subtitle:
              '${active.sessionType.label} · ${_formatSeconds(elapsedSec)}',
          icon: LifeOsIcons.check,
          maxWidth: 420,
          actions: [
            SecondaryButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            PrimaryButton(
              color: targetStatus == QuranSessionStatus.completed
                  ? LifeOsTokens.accentQuran
                  : LifeOsTokens.warning,
              foregroundColor: LifeOsTokens.bgPrimary,
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(
                targetStatus == QuranSessionStatus.completed
                    ? 'Finish'
                    : 'Save & pause',
              ),
            ),
          ],
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (active.sessionType == QuranSessionType.revision ||
                  active.sessionType == QuranSessionType.memorization) ...[
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final o in RevisionOutcome.values)
                      ChoiceChip(
                        label: Text(o.label),
                        selected: outcome == o,
                        selectedColor: o.color.withValues(alpha: 0.25),
                        onSelected: (_) =>
                            setD(() => outcome = outcome == o ? null : o),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: mistakesCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Mistakes'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: diffCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Difficult verses (optional)',
                  ),
                ),
                const SizedBox(height: 10),
              ],
              TextField(
                controller: notesCtrl,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Notes'),
              ),
            ],
          ),
        ),
      ),
    );

    if (ok == true) {
      await ref.read(quranRepositoryProvider).finishActiveSession(
            id: active.id,
            endedAt: now,
            durationSeconds: elapsedSec,
            outcome: outcome,
            mistakesCount: int.tryParse(mistakesCtrl.text.trim()) ?? 0,
            difficultRange: diffCtrl.text,
            notes: notesCtrl.text,
            status: targetStatus,
            now: now,
          );
    }
    mistakesCtrl.dispose();
    diffCtrl.dispose();
    notesCtrl.dispose();
  }

  Future<void> _showLogListeningDialog(
    BuildContext context,
    int? surahNumber,
    int minutes,
  ) async {
    QuranProgressItem? linked;
    if (surahNumber != null) {
      final matches = widget.passages
          .where((p) => p.surahNumber == surahNumber)
          .toList(growable: false)
        ..sort((a, b) => a.ayahFrom.compareTo(b.ayahFrom));
      linked = matches.firstOrNull;
    }
    final notesCtrl = TextEditingController(
      text: 'Logged from global Quran audio player',
    );

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => CustomDialog(
          title: 'Log listening session',
          subtitle: surahNumber != null
              ? '${widget.mushaf.surahByNumber(surahNumber).transliteration} · $minutes min'
              : '$minutes min of Quran recitation',
          icon: LifeOsIcons.quran,
          maxWidth: 440,
          actions: [
            SecondaryButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            PrimaryButton(
              color: LifeOsTokens.accentQuran,
              foregroundColor: LifeOsTokens.bgPrimary,
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Save'),
            ),
          ],
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<QuranProgressItem?>(
                initialValue: linked,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Link to memorization passage (optional)',
                ),
                items: [
                  const DropdownMenuItem<QuranProgressItem?>(
                    value: null,
                    child: Text('No linked passage'),
                  ),
                  for (final p in widget.passages)
                    DropdownMenuItem<QuranProgressItem?>(
                      value: p,
                      child: Text(
                        '${p.surahName} ${p.ayahFrom}–${p.ayahTo} (${p.masteryLevel.label})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (v) => setD(() => linked = v),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: notesCtrl,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Notes'),
              ),
            ],
          ),
        ),
      ),
    );

    if (ok == true) {
      final now = ref.read(clockProvider).nowUtc();
      final durSec = (minutes * 60).clamp(60, 14400);
      await ref.read(quranRepositoryProvider).logSession(
            id: ref.read(idGeneratorProvider).nextId(),
            sessionType: QuranSessionType.listening,
            passageId: linked?.id,
            surahNumber: linked?.surahNumber ?? surahNumber,
            ayahFrom: linked?.ayahFrom,
            ayahTo: linked?.ayahTo,
            startedAt: now.subtract(Duration(seconds: durSec)),
            endedAt: now,
            durationSeconds: durSec,
            notes: notesCtrl.text,
            now: now,
          );
    }
    notesCtrl.dispose();
  }
}

class _ActiveSessionBanner extends StatelessWidget {
  const _ActiveSessionBanner({
    required this.session,
    required this.mushaf,
    required this.onFinish,
  });

  final QuranSessionItem session;
  final MadinahMushafReference mushaf;
  final void Function(QuranSessionStatus status) onFinish;

  @override
  Widget build(BuildContext context) {
    final elapsed =
        DateTime.now().toUtc().difference(session.startedAt).inSeconds.clamp(0, 86400);
    final surahLabel = session.surahNumber != null
        ? mushaf.surahByNumber(session.surahNumber!).transliteration
        : 'General';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: LifeOsTokens.accentQuran.withValues(alpha: 0.12),
        borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusMd),
        border: Border.all(
          color: LifeOsTokens.accentQuran.withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: const BoxDecoration(
              color: LifeOsTokens.accentQuran,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Active ${session.sessionType.label} · $surahLabel',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                Text(
                  'Elapsed ${_formatSeconds(elapsed)} (persisted via timestamp)',
                  style: LifeOsTokens.caption(
                    color: LifeOsTokens.accentQuran,
                    size: 11,
                  ),
                ),
              ],
            ),
          ),
          SecondaryButton(
            height: 30,
            onPressed: () => onFinish(QuranSessionStatus.interrupted),
            child: const Text('Interrupt', style: TextStyle(fontSize: 11.5)),
          ),
          const SizedBox(width: 6),
          PrimaryButton(
            height: 30,
            color: LifeOsTokens.accentQuran,
            foregroundColor: LifeOsTokens.bgPrimary,
            onPressed: () => onFinish(QuranSessionStatus.completed),
            child: const Text('Finish', style: TextStyle(fontSize: 11.5)),
          ),
        ],
      ),
    );
  }
}

class _QuranAudioIntegrationCard extends ConsumerWidget {
  const _QuranAudioIntegrationCard({
    required this.mushaf,
    required this.onLogListening,
  });

  final MadinahMushafReference mushaf;
  final Future<void> Function(int? surahNumber, int minutes) onLogListening;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final playerState = ref.watch(ambientAudioControllerProvider);
    final catalog = ref.watch(audioCatalogProvider);
    final quranTracks = catalog
        .where((t) => t.category == AudioCategory.quran)
        .toList(growable: false);
    final controller = ref.read(ambientAudioControllerProvider.notifier);

    final isQuranPlaying =
        playerState.isPlaying && playerState.currentTrack?.category == AudioCategory.quran;

    return ElevatedCard(
      padding: const EdgeInsets.all(14),
      borderColor: isQuranPlaying
          ? LifeOsTokens.accentQuran.withValues(alpha: 0.45)
          : surfaces.subtleBorder,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                LifeOsIcons.quran,
                size: 16,
                color: LifeOsTokens.accentQuran,
              ),
              const SizedBox(width: 8),
              Text(
                'RECITATIONS · SHARED LIFEOS AUDIO ENGINE',
                style: LifeOsTokens.sectionOverline(
                  color: LifeOsTokens.accentQuran,
                  size: 10.5,
                ),
              ),
              const Spacer(),
              if (playerState.currentTrack?.category == AudioCategory.quran)
                GhostButton(
                  color: LifeOsTokens.accentQuran,
                  onPressed: () {
                    final min = (playerState.position.inMinutes).clamp(1, 180);
                    onLogListening(playerState.currentTrack?.surahNumber, min);
                  },
                  child: const Text('Log listening'),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (quranTracks.isEmpty)
            Text(
              'No Quran recordings registered in the audio catalog.',
              style: LifeOsTokens.caption(color: surfaces.textMuted),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final track in quranTracks)
                  Builder(
                    builder: (_) {
                      final isCurrent = playerState.currentTrack?.id == track.id;
                      final playingThis = isCurrent && playerState.isPlaying;
                      return InkWell(
                        onTap: () {
                          if (isCurrent) {
                            controller.togglePlayPause();
                          } else {
                            controller.playTrack(track, queue: quranTracks);
                          }
                        },
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: isCurrent
                                ? LifeOsTokens.accentQuran.withValues(alpha: 0.16)
                                : surfaces.cardElevated,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isCurrent
                                  ? LifeOsTokens.accentQuran.withValues(alpha: 0.5)
                                  : surfaces.subtleBorder,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                playingThis
                                    ? LifeOsIcons.pause
                                    : LifeOsIcons.play,
                                size: 15,
                                color: track.hasPlayableSource
                                    ? LifeOsTokens.accentQuran
                                    : surfaces.textMuted,
                              ),
                              const SizedBox(width: 8),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    track.title,
                                    style: LifeOsTokens.label(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurface,
                                      size: 12,
                                      weight: LifeOsTokens.weightSemibold,
                                    ),
                                  ),
                                  Text(
                                    '${track.artistOrReciter} · ${track.availability.label}',
                                    style: LifeOsTokens.caption(
                                      color: surfaces.textMuted,
                                      size: 10.2,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _SessionHistoryRow extends StatelessWidget {
  const _SessionHistoryRow({
    required this.session,
    required this.mushaf,
    this.linkedPassage,
  });

  final QuranSessionItem session;
  final MadinahMushafReference mushaf;
  final QuranProgressItem? linkedPassage;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final df = DateFormat('MMM d, y · HH:mm');
    final surahText = session.surahNumber != null
        ? (() {
            final s = mushaf.surahByNumber(session.surahNumber!);
            final range = session.ayahFrom != null && session.ayahTo != null
                ? ' ${session.ayahFrom}–${session.ayahTo}'
                : '';
            return '${s.transliteration}$range';
          })()
        : 'General';

    return ElevatedCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: session.sessionType.color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${session.sessionType.label} · $surahText',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                Text(
                  '${df.format(session.startedAt.toLocal())}'
                  ' · ${_formatSeconds(session.durationSeconds)}'
                  '${session.mistakesCount > 0 ? ' · ${session.mistakesCount} mistakes' : ''}'
                  '${session.status == QuranSessionStatus.interrupted ? ' · Interrupted' : ''}'
                  '${session.difficultRange != null && session.difficultRange!.isNotEmpty ? ' · Difficult: ${session.difficultRange}' : ''}'
                  '${linkedPassage != null ? ' · Linked: ${linkedPassage!.surahName} ${linkedPassage!.ayahFrom}–${linkedPassage!.ayahTo}' : ''}'
                  '${session.notes.isNotEmpty ? ' — ${session.notes}' : ''}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: LifeOsTokens.caption(
                    color: surfaces.textMuted,
                    size: 11,
                  ),
                ),
              ],
            ),
          ),
          if (session.outcome != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: session.outcome!.color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(5),
              ),
              child: Text(
                session.outcome!.label,
                style: LifeOsTokens.caption(
                  color: session.outcome!.color,
                  size: 10.2,
                  weight: LifeOsTokens.weightMedium,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Modal to log any completed Quran session (Memorization, Revision, Recitation,
/// Reading, or Listening).
Future<void> showLogQuranSessionDialog(
  BuildContext context, {
  required MadinahMushafReference mushaf,
  required List<QuranProgressItem> passages,
  QuranSessionType initialType = QuranSessionType.memorization,
  int? initialSurah,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _LogSessionDialog(
      mushaf: mushaf,
      passages: passages,
      initialType: initialType,
      initialSurah: initialSurah,
    ),
  );
}

class _LogSessionDialog extends ConsumerStatefulWidget {
  const _LogSessionDialog({
    required this.mushaf,
    required this.passages,
    required this.initialType,
    this.initialSurah,
  });

  final MadinahMushafReference mushaf;
  final List<QuranProgressItem> passages;
  final QuranSessionType initialType;
  final int? initialSurah;

  @override
  ConsumerState<_LogSessionDialog> createState() => _LogSessionDialogState();
}

class _LogSessionDialogState extends ConsumerState<_LogSessionDialog> {
  late QuranSessionType _type = widget.initialType;
  late int? _surahNumber = widget.initialSurah ??
      (widget.passages.isNotEmpty ? widget.passages.first.surahNumber : 1);
  final _fromCtrl = TextEditingController();
  final _toCtrl = TextEditingController();
  final _minCtrl = TextEditingController(text: '20');
  final _mistakesCtrl = TextEditingController(text: '0');
  final _diffCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  RevisionOutcome? _outcome;
  QuranProgressItem? _linkedPassage;

  @override
  void initState() {
    super.initState();
    _linkedPassage = widget.passages
        .where((p) => p.surahNumber == _surahNumber)
        .firstOrNull;
  }

  @override
  void dispose() {
    _fromCtrl.dispose();
    _toCtrl.dispose();
    _minCtrl.dispose();
    _mistakesCtrl.dispose();
    _diffCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomDialog(
      title: 'Log Quran session',
      icon: LifeOsIcons.history,
      maxWidth: 450,
      actions: [
        SecondaryButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        PrimaryButton(
          color: LifeOsTokens.accentQuran,
          foregroundColor: LifeOsTokens.bgPrimary,
          onPressed: () async {
            final now = ref.read(clockProvider).nowUtc();
            final minutes = (int.tryParse(_minCtrl.text.trim()) ?? 15).clamp(1, 360);
            final durSec = minutes * 60;
            final from = int.tryParse(_fromCtrl.text.trim());
            final to = int.tryParse(_toCtrl.text.trim());
            await ref.read(quranRepositoryProvider).logSession(
                  id: ref.read(idGeneratorProvider).nextId(),
                  sessionType: _type,
                  passageId: _linkedPassage?.id,
                  surahNumber: _surahNumber,
                  ayahFrom: from,
                  ayahTo: to,
                  startedAt: now.subtract(Duration(seconds: durSec)),
                  endedAt: now,
                  durationSeconds: durSec,
                  outcome: _outcome,
                  mistakesCount: int.tryParse(_mistakesCtrl.text.trim()) ?? 0,
                  difficultRange: _diffCtrl.text,
                  notes: _notesCtrl.text,
                  now: now,
                );
            if (context.mounted) Navigator.of(context).pop();
          },
          child: const Text('Save session'),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<QuranSessionType>(
            initialValue: _type,
            decoration: const InputDecoration(labelText: 'Activity type'),
            items: [
              for (final t in QuranSessionType.values)
                DropdownMenuItem(value: t, child: Text(t.label)),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _type = v);
            },
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<int?>(
            initialValue: _surahNumber,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Surah (optional)'),
            items: [
              const DropdownMenuItem<int?>(
                value: null,
                child: Text('General / unspecified'),
              ),
              for (final s in widget.mushaf.surahs)
                DropdownMenuItem<int?>(
                  value: s.number,
                  child: Text(
                    '${s.number}. ${s.transliteration} — ${s.arabicName}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (v) => setState(() {
              _surahNumber = v;
              _linkedPassage = widget.passages
                  .where((p) => p.surahNumber == v)
                  .firstOrNull;
            }),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<QuranProgressItem?>(
            initialValue: _linkedPassage,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Linked passage (optional)',
            ),
            items: [
              const DropdownMenuItem<QuranProgressItem?>(
                value: null,
                child: Text('No linked passage'),
              ),
              for (final p in widget.passages)
                DropdownMenuItem<QuranProgressItem?>(
                  value: p,
                  child: Text(
                    '${p.surahName} ${p.ayahFrom}–${p.ayahTo} (${p.masteryLevel.label})',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (v) => setState(() => _linkedPassage = v),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _fromCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Start verse'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _toCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'End verse'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _minCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Minutes'),
                ),
              ),
            ],
          ),
          if (_type == QuranSessionType.revision ||
              _type == QuranSessionType.memorization) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final o in RevisionOutcome.values)
                  ChoiceChip(
                    label: Text(o.label),
                    selected: _outcome == o,
                    selectedColor: o.color.withValues(alpha: 0.25),
                    onSelected: (_) =>
                        setState(() => _outcome = _outcome == o ? null : o),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _mistakesCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Mistakes'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _diffCtrl,
              decoration: const InputDecoration(
                labelText: 'Difficult verses (optional)',
              ),
            ),
          ],
          const SizedBox(height: 10),
          TextField(
            controller: _notesCtrl,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Notes (optional)'),
          ),
        ],
      ),
    );
  }
}

/// Real-data Quran analytics workspace — no streak pressure, no gamification,
/// no framing empty days as failures.
class QuranAnalyticsView extends StatefulWidget {
  const QuranAnalyticsView({
    super.key,
    required this.snapshot,
    required this.sessions,
    required this.revisionHistory,
  });

  final QuranCoverageSnapshot snapshot;
  final List<QuranSessionItem> sessions;
  final List<QuranRevisionHistoryItem> revisionHistory;

  @override
  State<QuranAnalyticsView> createState() => _QuranAnalyticsViewState();
}

class _QuranAnalyticsViewState extends State<QuranAnalyticsView> {
  int? _rangeDays = 30; // null = All

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final cutoff = _rangeDays == null
        ? null
        : DateTime.now().toUtc().subtract(Duration(days: _rangeDays!));

    final filteredSessions = cutoff == null
        ? widget.sessions
        : widget.sessions
            .where((s) => s.startedAt.isAfter(cutoff))
            .toList(growable: false);
    final filteredRevs = cutoff == null
        ? widget.revisionHistory
        : widget.revisionHistory
            .where((r) => r.reviewedAt.isAfter(cutoff))
            .toList(growable: false);

    // Activity seconds by session type
    final secByType = {
      for (final t in QuranSessionType.values) t: 0,
    };
    for (final s in filteredSessions) {
      secByType[s.sessionType] =
          (secByType[s.sessionType] ?? 0) + s.durationSeconds;
    }
    final totalSec = secByType.values.fold<int>(0, (a, b) => a + b);

    // Revision outcomes breakdown
    final outcomeCounts = {
      for (final o in RevisionOutcome.values) o: 0,
    };
    for (final r in filteredRevs) {
      outcomeCounts[r.outcome] = (outcomeCounts[r.outcome] ?? 0) + 1;
    }
    final totalRevs = filteredRevs.length;

    // Active Surahs sorted by memorized coverage descending
    final activeSurahs = [
      for (final s in widget.snapshot.reference.surahs)
        if (widget.snapshot.surahCoverage[s.number - 1].startedVerses > 0)
          (s, widget.snapshot.surahCoverage[s.number - 1]),
    ]..sort((a, b) => b.$2.memorizedFraction.compareTo(a.$2.memorizedFraction));

    final tot = widget.snapshot.totalCoverage;
    final activeHizbs = [
      for (int h = 1; h <= widget.snapshot.hizbCoverage.length; h++)
        if (widget.snapshot.hizbCoverage[h - 1].startedVerses > 0)
          (h, widget.snapshot.hizbCoverage[h - 1]),
    ]..sort((a, b) => b.$2.memorizedFraction.compareTo(a.$2.memorizedFraction));
    final hizbWithMemorized = widget.snapshot.hizbCoverage
        .where((c) => c.memorizedVerses > 0)
        .length;

    // Revision frequency by local day (real revision history only).
    final freqWindow = _rangeDays ?? 30;
    final todayLocal = DateTime.now();
    final dayStart = DateTime(
      todayLocal.year,
      todayLocal.month,
      todayLocal.day,
    ).subtract(Duration(days: freqWindow - 1));
    final freqByDay = <String, int>{};
    for (final r in filteredRevs) {
      final local = r.reviewedAt.toLocal();
      final localDay = DateTime(local.year, local.month, local.day);
      if (localDay.isBefore(dayStart)) continue;
      final key = DateFormat('MMM d').format(localDay);
      freqByDay[key] = (freqByDay[key] ?? 0) + 1;
    }
    final freqEntries = freqByDay.entries.toList()
      ..sort((a, b) {
        final da = DateFormat('MMM d').parse(a.key);
        final db = DateFormat('MMM d').parse(b.key);
        return da.compareTo(db);
      });
    final maxFreq = freqEntries.fold<int>(
      0,
      (prev, e) => e.value > prev ? e.value : prev,
    );
    final avgInterval = totalRevs == 0
        ? 0.0
        : filteredRevs.fold<int>(
                  0,
                  (sum, r) => sum + r.newIntervalDays,
                ) /
            totalRevs;
    final difficultNotes = filteredRevs
        .where((r) => r.difficultRange != null && r.difficultRange!.isNotEmpty)
        .length;

    return ListView(
      padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
      children: [
        // Time-range selector
        Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'TIME RANGE',
              style: LifeOsTokens.sectionOverline(color: surfaces.textMuted),
            ),
            const SizedBox(width: 6),
            for (final (label, days) in const [
              ('7d', 7),
              ('30d', 30),
              ('90d', 90),
              ('All time', null),
            ])
              LifeOsFilterChip(
                label: label,
                selected: _rangeDays == days,
                onSelected: (_) => setState(() => _rangeDays = days),
              ),
          ],
        ),
        const SizedBox(height: LifeOsTokens.spaceMd),

        // Key coverage stats (all-time factual progress)
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _AnalyticsStatCard(
              label: 'Memorized verses',
              value: '${tot.memorizedVerses} / 6,236',
              accent: LifeOsTokens.accentQuran,
            ),
            _AnalyticsStatCard(
              label: 'Pages touched',
              value: '${widget.snapshot.pagesWithMemorized} / 604',
              accent: LifeOsTokens.highlightCyan,
            ),
            _AnalyticsStatCard(
              label: 'Juz touched',
              value: '${widget.snapshot.juzWithMemorized} / 30',
              accent: LifeOsTokens.secondary,
            ),
            _AnalyticsStatCard(
              label: 'Hizb touched',
              value: '$hizbWithMemorized / 60',
              accent: QuranVisualTokens.turquoise,
            ),
            _AnalyticsStatCard(
              label: 'Needs reinforcement',
              value: '${widget.snapshot.passagesNeedingReinforcement.length}',
              accent: LifeOsTokens.warning,
            ),
            _AnalyticsStatCard(
              label: 'Time logged',
              value: _formatMinutesCompact(totalSec),
              accent: LifeOsTokens.success,
            ),
          ],
        ),
        const SizedBox(height: LifeOsTokens.spaceLg),

        // Time breakdown by activity
        ElevatedCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'TIME BY ACTIVITY',
                style: LifeOsTokens.sectionOverline(color: surfaces.textMuted),
              ),
              const SizedBox(height: 12),
              if (totalSec == 0)
                Text(
                  'No session durations recorded in this period.',
                  style: LifeOsTokens.caption(color: surfaces.textMuted),
                )
              else
                for (final t in QuranSessionType.values) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: ProgressBar(
                      value: totalSec > 0 ? (secByType[t] ?? 0) / totalSec : 0,
                      color: t.color,
                      height: 6,
                      label:
                          '${t.label} · ${_formatMinutesCompact(secByType[t] ?? 0)}',
                      showPercentage: true,
                    ),
                  ),
                ],
            ],
          ),
        ),
        const SizedBox(height: LifeOsTokens.spaceMd),

        // Revision outcomes
        ElevatedCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'REVISION OUTCOMES ($totalRevs)',
                style: LifeOsTokens.sectionOverline(color: surfaces.textMuted),
              ),
              const SizedBox(height: 12),
              if (totalRevs == 0)
                Text(
                  'No adaptive revisions recorded in this period.',
                  style: LifeOsTokens.caption(color: surfaces.textMuted),
                )
              else
                for (final o in RevisionOutcome.values)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: ProgressBar(
                      value: (outcomeCounts[o] ?? 0) / totalRevs,
                      color: o.color,
                      height: 6,
                      label: '${o.label} · ${outcomeCounts[o] ?? 0}',
                      showPercentage: true,
                    ),
                  ),
            ],
          ),
        ),
        const SizedBox(height: LifeOsTokens.spaceMd),

        // Active Surah coverage
        ElevatedCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'SURAH COVERAGE (${activeSurahs.length} active)',
                style: LifeOsTokens.sectionOverline(color: surfaces.textMuted),
              ),
              const SizedBox(height: 12),
              if (activeSurahs.isEmpty)
                Text(
                  'Add a memorization passage to see Surah coverage here.',
                  style: LifeOsTokens.caption(color: surfaces.textMuted),
                )
              else
                for (final (s, cov) in activeSurahs)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: ProgressBar(
                      value: cov.memorizedFraction,
                      color: cov.needsReinforcementVerses > 0
                          ? LifeOsTokens.warning
                          : QuranVisualTokens.emerald,
                      height: 6,
                      label:
                          '${s.number}. ${s.transliteration} (${cov.memorizedVerses}/${s.verseCount})',
                      showPercentage: true,
                    ),
                  ),
            ],
          ),
        ),
        const SizedBox(height: LifeOsTokens.spaceMd),

        // Hizb & Page coverage (Madinah Mushaf structural units)
        ElevatedCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'HIZB & PAGE COVERAGE · '
                '$hizbWithMemorized/60 HIZB · '
                '${widget.snapshot.pagesWithMemorized}/604 PAGES',
                style: LifeOsTokens.sectionOverline(color: surfaces.textMuted),
              ),
              const SizedBox(height: 12),
              if (activeHizbs.isEmpty)
                Text(
                  'No Hizb has memorized verses yet.',
                  style: LifeOsTokens.caption(color: surfaces.textMuted),
                )
              else
                for (final (h, cov) in activeHizbs.take(12))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: ProgressBar(
                      value: cov.memorizedFraction,
                      color: QuranVisualTokens.coverageColor(cov, surfaces),
                      height: 5,
                      label:
                          'Hizb $h (Juz ${((h - 1) ~/ 2) + 1}) · '
                          '${cov.memorizedVerses}/${cov.totalVerses} verses',
                      showPercentage: true,
                    ),
                  ),
            ],
          ),
        ),
        const SizedBox(height: LifeOsTokens.spaceMd),

        // Revision frequency & interval history
        ElevatedCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'REVISION FREQUENCY (LAST $freqWindow DAYS)',
                style: LifeOsTokens.sectionOverline(color: surfaces.textMuted),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 14,
                runSpacing: 6,
                children: [
                  Text(
                    'Avg interval: ${avgInterval.toStringAsFixed(1)} days',
                    style: LifeOsTokens.caption(
                      color: QuranVisualTokens.turquoise,
                      size: 11.2,
                    ),
                  ),
                  Text(
                    '$difficultNotes revisions flagged difficult verses',
                    style: LifeOsTokens.caption(
                      color: LifeOsTokens.warning,
                      size: 11.2,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (freqEntries.isEmpty)
                Text(
                  'No revisions recorded in this window.',
                  style: LifeOsTokens.caption(color: surfaces.textMuted),
                )
              else
                for (final e in freqEntries)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: ProgressBar(
                      value: maxFreq > 0 ? e.value / maxFreq : 0,
                      color: QuranVisualTokens.emerald,
                      height: 5,
                      label:
                          '${e.key} · ${e.value} ${e.value == 1 ? 'revision' : 'revisions'}',
                    ),
                  ),
              if (filteredRevs.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  'RECENT REVISION HISTORY',
                  style: LifeOsTokens.sectionOverline(
                    color: surfaces.textMuted,
                    size: 9.8,
                  ),
                ),
                const SizedBox(height: 6),
                for (final r in filteredRevs.take(6)) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: r.outcome.color,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${DateFormat('MMM d, HH:mm').format(r.reviewedAt.toLocal())} · '
                            '${r.outcome.label} · '
                            '${r.previousIntervalDays}d → ${r.newIntervalDays}d'
                            '${r.difficultRange != null && r.difficultRange!.isNotEmpty ? ' · ${r.difficultRange}' : ''}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: LifeOsTokens.caption(
                              color: surfaces.textMuted,
                              size: 10.8,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _AnalyticsStatCard extends StatelessWidget {
  const _AnalyticsStatCard({
    required this.label,
    required this.value,
    required this.accent,
  });

  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    return SizedBox(
      width: 190,
      child: ElevatedCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: LifeOsTokens.caption(color: surfaces.textMuted, size: 11),
            ),
            const SizedBox(height: 6),
            Text(
              value,
              style: LifeOsTokens.numeric(color: accent, size: 19),
            ),
          ],
        ),
      ),
    );
  }
}

String _formatSeconds(int sec) {
  final h = sec ~/ 3600;
  final m = (sec % 3600) ~/ 60;
  final s = sec % 60;
  if (h > 0) return '${h}h ${m}m';
  if (m > 0) return '${m}m ${s.toString().padLeft(2, '0')}s';
  return '${s}s';
}

String _formatMinutesCompact(int sec) {
  if (sec <= 0) return '0 min';
  final totalMin = (sec / 60).round();
  if (totalMin < 60) return '$totalMin min';
  final h = totalMin ~/ 60;
  final m = totalMin % 60;
  return m == 0 ? '${h}h' : '${h}h ${m}m';
}
