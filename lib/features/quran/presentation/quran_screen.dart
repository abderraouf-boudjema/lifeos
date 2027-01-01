import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../../core/services/core_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_key.dart';
import '../../../core/widgets/lifeos_widgets.dart';
import '../../ambient_audio/data/ambient_audio_controller.dart';
import '../../ambient_audio/domain/audio_models.dart';
import '../data/quran_repository.dart';
import '../domain/quran_intelligence.dart';
import '../domain/quran_models.dart';
import 'widgets/quran_map_view.dart';
import 'widgets/quran_memorization_view.dart';
import 'widgets/quran_radio_view.dart';
import 'widgets/quran_sessions_analytics_view.dart';
import 'widgets/quran_visual_tokens.dart';

/// **LifeOS — Quran Intelligence & Dynamic Memorization System**
///
/// Five-tab Command Center backed strictly by real Drift records and verified
/// Madinah Mushaf (Hafs 'an 'Asim) structural metadata.
class QuranScreen extends ConsumerStatefulWidget {
  const QuranScreen({super.key});

  @override
  ConsumerState<QuranScreen> createState() => _QuranScreenState();
}

class _QuranScreenState extends ConsumerState<QuranScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  QuranMapTarget? _mapTarget;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 6, vsync: this);
  }

  void _openMapTarget(QuranMapTarget target) {
    setState(() => _mapTarget = target);
    _tabController.animateTo(1);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _playSurahAudio(int surahNumber) {
    final catalog = ref.read(audioCatalogProvider);
    final quranTracks = catalog
        .where((t) => t.category == AudioCategory.quran)
        .toList(growable: false);
    final match = quranTracks
        .where((t) => t.surahNumber == surahNumber)
        .firstOrNull;
    if (match == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Surah #$surahNumber audio is not in the local library yet.',
          ),
        ),
      );
      return;
    }
    ref
        .read(ambientAudioControllerProvider.notifier)
        .playTrack(match, queue: quranTracks);
  }

  @override
  Widget build(BuildContext context) {
    final mushafAsync = ref.watch(quranReferenceProvider);
    final passages = ref.watch(quranProgressProvider).value ?? const [];
    final sessions = ref.watch(quranSessionsProvider).value ?? const [];
    final revHistory =
        ref.watch(quranRevisionHistoryProvider).value ?? const [];
    final prefs =
        ref.watch(quranPreferencesProvider).value ?? const QuranPreferencesData();
    final snapshot = ref.watch(quranCoverageSnapshotProvider);

    return Align(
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
                LifeOsTokens.spaceSm,
              ),
              child: _CommandCenterHeader(
                snapshot: snapshot,
                passages: passages,
                onAddPassage: () {
                  final mushaf = mushafAsync.value;
                  if (mushaf == null) return;
                  showAddOrEditPassageDialog(
                    context,
                    mushaf: mushaf,
                    existingPassages: passages,
                  );
                },
                onLogSession: () {
                  final mushaf = mushafAsync.value;
                  if (mushaf == null) return;
                  showLogQuranSessionDialog(
                    context,
                    mushaf: mushaf,
                    passages: passages,
                  );
                },
                onExploreMap: () => _tabController.animateTo(1),
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: LifeOsTokens.spaceLg,
              ),
              child: TabBar(
                controller: _tabController,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                tabs: const [
                  Tab(text: 'Overview'),
                  Tab(text: 'Map'),
                  Tab(text: 'Memorization'),
                  Tab(text: 'Sessions'),
                  Tab(text: 'Analytics'),
                  Tab(text: 'Quran Radio'),
                ],
              ),
            ),
            Expanded(
              child: mushafAsync.when(
                loading: () => const Padding(
                  padding: EdgeInsets.all(LifeOsTokens.spaceLg),
                  child: LoadingSkeleton(height: 180),
                ),
                error: (e, _) => Center(
                  child: Text('Unable to load Madinah Mushaf metadata: $e'),
                ),
                data: (mushaf) {
                  final snap = snapshot ??
                      QuranCoverageSnapshot.build(
                        reference: mushaf,
                        passages: passages,
                        nowLocal: DateTime.now(),
                      );
                  return TabBarView(
                    controller: _tabController,
                    children: [
                      _OverviewTab(
                        snapshot: snap,
                        passages: passages,
                        sessions: sessions,
                        prefs: prefs,
                        onOpenMap: () => _tabController.animateTo(1),
                        onOpenMapTarget: _openMapTarget,
                        onOpenMemorization: () => _tabController.animateTo(2),
                        onOpenSessions: () => _tabController.animateTo(3),
                      ),
                      QuranMapView(
                        snapshot: snap,
                        passages: passages,
                        onAddPassage: (surah, from, to) =>
                            showAddOrEditPassageDialog(
                          context,
                          mushaf: mushaf,
                          existingPassages: passages,
                          initialSurah: surah,
                          initialFrom: from,
                          initialTo: to,
                        ),
                        onPlaySurahAudio: _playSurahAudio,
                        initialTarget: _mapTarget,
                        onTargetConsumed: () =>
                            setState(() => _mapTarget = null),
                      ),
                      QuranMemorizationView(
                        mushaf: mushaf,
                        passages: passages,
                        revisionHistory: revHistory,
                        prefs: prefs,
                      ),
                      QuranSessionsView(
                        mushaf: mushaf,
                        passages: passages,
                        sessions: sessions,
                        onPlaySurahAudio: _playSurahAudio,
                      ),
                      QuranAnalyticsView(
                        snapshot: snap,
                        sessions: sessions,
                        revisionHistory: revHistory,
                      ),
                      const QuranRadioView(),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CommandCenterHeader extends StatelessWidget {
  const _CommandCenterHeader({
    required this.snapshot,
    required this.passages,
    required this.onAddPassage,
    required this.onLogSession,
    required this.onExploreMap,
  });

  final QuranCoverageSnapshot? snapshot;
  final List<QuranProgressItem> passages;
  final VoidCallback onAddPassage;
  final VoidCallback onLogSession;
  final VoidCallback onExploreMap;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final tot = snapshot?.totalCoverage;
    final pct = tot == null ? 0.0 : tot.memorizedFraction;
    final memVerses = tot?.memorizedVerses ?? 0;
    final nowLocal = DateTime.now();
    final nextDue = _nextRevisionPassage(passages);
    final focus = passages
        .where(
          (p) =>
              p.masteryLevel == MasteryLevel.learning ||
              p.masteryLevel == MasteryLevel.newPassage ||
              p.masteryLevel == MasteryLevel.needsReinforcement,
        )
        .toList(growable: false)
      ..sort((a, b) {
        final c = a.surahNumber.compareTo(b.surahNumber);
        return c != 0 ? c : a.ayahFrom.compareTo(b.ayahFrom);
      });
    final currentFocus = focus.firstOrNull;
    final dueState = nextDue?.revisionStateAt(nowLocal);
    final arabicFocus = currentFocus != null && snapshot != null
        ? snapshot!.reference.surahByNumber(currentFocus.surahNumber).arabicName
        : null;

    return QuranGeometryBackdrop(
      cellSize: 64,
      opacity: 0.045,
      borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusLg),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              QuranVisualTokens.emerald.withValues(alpha: 0.16),
              QuranVisualTokens.turquoise.withValues(alpha: 0.06),
              surfaces.cardBackground,
            ],
          ),
          borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusLg),
          border: Border.all(
            color: QuranVisualTokens.emerald.withValues(alpha: 0.28),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 18,
              runSpacing: 14,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 58,
                      height: 58,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          CircularProgressIndicator(
                            value: pct.clamp(0.0, 1.0),
                            strokeWidth: 5,
                            backgroundColor: surfaces.cardElevated,
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              QuranVisualTokens.emerald,
                            ),
                          ),
                          Text(
                            '${(pct * 100).round()}%',
                            style: LifeOsTokens.numeric(
                              color: QuranVisualTokens.emerald,
                              size: 13.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'MADINAH MUSHAF · HAFS \'AN \'ASIM',
                            style: LifeOsTokens.sectionOverline(
                              color: QuranVisualTokens.emerald,
                              size: 10.2,
                            ),
                          ),
                          Text(
                            'Quran',
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          Text(
                            '$memVerses / 6,236 verses memorized · '
                            '${snapshot?.pagesWithMemorized ?? 0}/604 pages · '
                            '${snapshot?.juzWithMemorized ?? 0}/30 Juz',
                            style: LifeOsTokens.caption(
                              color: surfaces.textMuted,
                              size: 11.6,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    SecondaryButton(
                      height: 34,
                      icon: LifeOsIcons.compass,
                      onPressed: onExploreMap,
                      child: const Text('Explore map'),
                    ),
                    SecondaryButton(
                      height: 34,
                      icon: LifeOsIcons.history,
                      onPressed: onLogSession,
                      child: const Text('Log session'),
                    ),
                    PrimaryButton(
                      height: 34,
                      color: QuranVisualTokens.emerald,
                      foregroundColor: LifeOsTokens.bgPrimary,
                      icon: LifeOsIcons.add,
                      onPressed: onAddPassage,
                      child: const Text('Add passage'),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                _HeaderInfoTile(
                  label: 'CURRENT FOCUS',
                  value: currentFocus == null
                      ? 'No active passage'
                      : '${currentFocus.surahName} ${currentFocus.ayahFrom}–${currentFocus.ayahTo} · ${currentFocus.masteryLevel.label}',
                  accent: currentFocus == null
                      ? surfaces.textMuted
                      : currentFocus.masteryLevel.color,
                  arabic: arabicFocus,
                ),
                _HeaderInfoTile(
                  label: 'NEXT REVISION',
                  value: nextDue == null
                      ? 'No revisions scheduled'
                      : '${nextDue.surahName} ${nextDue.ayahFrom}–${nextDue.ayahTo} · '
                          '${dueState?.label ?? ''} · '
                          '${DateFormat('MMM d').format(nextDue.nextRevisionAt!.toLocal())}',
                  accent: dueState?.color ?? surfaces.textMuted,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  QuranProgressItem? _nextRevisionPassage(List<QuranProgressItem> items) {
    final scheduled = items.where((p) => p.nextRevisionAt != null).toList();
    if (scheduled.isEmpty) return null;
    scheduled.sort((a, b) => a.nextRevisionAt!.compareTo(b.nextRevisionAt!));
    return scheduled.first;
  }
}

class _HeaderInfoTile extends StatelessWidget {
  const _HeaderInfoTile({
    required this.label,
    required this.value,
    required this.accent,
    this.arabic,
  });

  final String label;
  final String value;
  final Color accent;
  final String? arabic;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    return Container(
      constraints: const BoxConstraints(minWidth: 220, maxWidth: 420),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: surfaces.cardBackground.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: accent.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: LifeOsTokens.sectionOverline(
                    color: surfaces.textMuted,
                    size: 9.2,
                  ),
                ),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: LifeOsTokens.caption(
                    color: accent,
                    size: 11.4,
                    weight: LifeOsTokens.weightMedium,
                  ),
                ),
              ],
            ),
          ),
          if (arabic != null) ...[
            const SizedBox(width: 8),
            Directionality(
              textDirection: TextDirection.rtl,
              child: Text(
                arabic!,
                style: QuranVisualTokens.arabic(size: 16, color: accent),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _OverviewTab extends ConsumerWidget {
  const _OverviewTab({
    required this.snapshot,
    required this.passages,
    required this.sessions,
    required this.prefs,
    required this.onOpenMap,
    required this.onOpenMapTarget,
    required this.onOpenMemorization,
    required this.onOpenSessions,
  });

  final QuranCoverageSnapshot snapshot;
  final List<QuranProgressItem> passages;
  final List<QuranSessionItem> sessions;
  final QuranPreferencesData prefs;
  final VoidCallback onOpenMap;
  final void Function(QuranMapTarget target) onOpenMapTarget;
  final VoidCallback onOpenMemorization;
  final VoidCallback onOpenSessions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final tot = snapshot.totalCoverage;
    final readingLogs = ref.watch(quranReadingLogsProvider).value ?? const [];
    final targets = ref.watch(quranTargetsProvider).value ?? const [];

    final attentionPassages = <QuranProgressItem>[
      ...snapshot.passagesNeedingReinforcement,
      ...snapshot.overduePassages,
      ...snapshot.duePassages,
    ];
    final activeFocus = passages
        .where(
          (p) =>
              p.masteryLevel == MasteryLevel.learning ||
              p.masteryLevel == MasteryLevel.newPassage,
        )
        .take(4)
        .toList(growable: false);
    final recentSessions = sessions.take(5).toList(growable: false);
    final df = DateFormat('MMM d · HH:mm');

    return ListView(
      padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
      children: [
        // A. Memorization Overview stats
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _OverviewMetric(
              title: 'Memorized verses',
              value: '${tot.memorizedVerses}',
              subtitle: 'of 6,236 total',
              accent: LifeOsTokens.accentQuran,
            ),
            _OverviewMetric(
              title: 'Page coverage',
              value: '${snapshot.pagesWithMemorized}',
              subtitle: 'of 604 pages',
              accent: LifeOsTokens.highlightCyan,
            ),
            _OverviewMetric(
              title: 'Juz coverage',
              value: '${snapshot.juzWithMemorized}',
              subtitle: 'of 30 Juz',
              accent: LifeOsTokens.secondary,
            ),
            _OverviewMetric(
              title: 'Surahs recorded',
              value: '${snapshot.surahsWithRecords}',
              subtitle: 'of 114 Surahs',
              accent: LifeOsTokens.success,
            ),
            _OverviewMetric(
              title: 'Reinforcement',
              value: '${snapshot.passagesNeedingReinforcement.length}',
              subtitle: 'passages flagged',
              accent: LifeOsTokens.warning,
            ),
          ],
        ),
        const SizedBox(height: LifeOsTokens.spaceLg),

        // Interactive Juz + 604-page progress visualization (jumps directly to Map)
        ElevatedCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'LIVE MUSHAF COVERAGE · JUZ & PAGES',
                    style: LifeOsTokens.sectionOverline(
                      color: surfaces.textMuted,
                    ),
                  ),
                  const Spacer(),
                  GhostButton(
                    color: QuranVisualTokens.emerald,
                    onPressed: onOpenMap,
                    child: const Text('Open full map'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 5,
                runSpacing: 5,
                children: [
                  for (int j = 1; j <= 30; j++)
                    Builder(
                      builder: (_) {
                        final cov = snapshot.juzCoverage[j - 1];
                        final hasAny = cov.startedVerses > 0;
                        final color = QuranVisualTokens.coverageColor(
                          cov,
                          surfaces,
                        );
                        return Tooltip(
                          message:
                              'Juz $j · ${cov.memorizedVerses}/${cov.totalVerses} memorized\n'
                              '${quranCoverageStatusLabel(cov)} · ${cov.revisionBadge.label}\n'
                              'Tap to open in Map',
                          child: InkWell(
                            onTap: () => onOpenMapTarget(
                              QuranMapTarget(QuranMapViewMode.juz, j),
                            ),
                            borderRadius: BorderRadius.circular(6),
                            child: Container(
                              width: 34,
                              height: 30,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: hasAny
                                    ? color.withValues(
                                        alpha: 0.18 +
                                            cov.startedFraction * 0.62,
                                      )
                                    : surfaces.cardElevated,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: hasAny
                                      ? color.withValues(alpha: 0.55)
                                      : surfaces.subtleBorder,
                                ),
                              ),
                              child: Text(
                                '$j',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: hasAny
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                  color: hasAny
                                      ? Colors.white
                                      : surfaces.textMuted,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                '604 MADINAH MUSHAF PAGES · ${snapshot.pagesWithMemorized} WITH MEMORIZED VERSES',
                style: LifeOsTokens.caption(
                  color: surfaces.textMuted,
                  size: 10.4,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 3,
                runSpacing: 3,
                children: [
                  for (int p = 1; p <= 604; p++)
                    Builder(
                      builder: (_) {
                        final cov = snapshot.pageCoverage[p - 1];
                        final hasAny = cov.startedVerses > 0;
                        final color = QuranVisualTokens.coverageColor(
                          cov,
                          surfaces,
                        );
                        return Tooltip(
                          message:
                              'Page $p · ${cov.memorizedVerses}/${cov.totalVerses} memorized\n'
                              '${quranCoverageStatusLabel(cov)} · ${cov.revisionBadge.label}',
                          child: InkWell(
                            onTap: () => onOpenMapTarget(
                              QuranMapTarget(QuranMapViewMode.page, p),
                            ),
                            borderRadius: BorderRadius.circular(3),
                            child: Container(
                              width: 14,
                              height: 14,
                              decoration: BoxDecoration(
                                color: hasAny
                                    ? color.withValues(
                                        alpha:
                                            0.35 + cov.startedFraction * 0.6,
                                      )
                                    : surfaces.cardElevated,
                                borderRadius: BorderRadius.circular(3),
                                border: Border.all(
                                  color: hasAny
                                      ? color.withValues(alpha: 0.6)
                                      : surfaces.subtleBorder.withValues(
                                          alpha: 0.5,
                                        ),
                                  width: 0.6,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: LifeOsTokens.spaceMd),

        // B. Revisions due & active memorization focus
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 780;
            final dueCard = ElevatedCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'REVISIONS DUE (${attentionPassages.length})',
                        style: LifeOsTokens.sectionOverline(
                          color: surfaces.textMuted,
                        ),
                      ),
                      const Spacer(),
                      GhostButton(
                        color: LifeOsTokens.accentQuran,
                        onPressed: onOpenMemorization,
                        child: const Text('All passages'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (attentionPassages.isEmpty)
                    Text(
                      'No revisions due right now.',
                      style: LifeOsTokens.caption(color: surfaces.textMuted),
                    )
                  else
                    for (final p in attentionPassages.take(5))
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: p.revisionStateAt(DateTime.now()).color,
                            shape: BoxShape.circle,
                          ),
                        ),
                        title: Text(
                          '${p.surahName} ${p.ayahFrom}–${p.ayahTo}',
                        ),
                        subtitle: Text(
                          p.revisionStateAt(DateTime.now()).label,
                          style: LifeOsTokens.caption(
                            color: p.revisionStateAt(DateTime.now()).color,
                            size: 11,
                          ),
                        ),
                        trailing: SecondaryButton(
                          height: 28,
                          onPressed: () => showRecordRevisionDialog(
                            context,
                            passage: p,
                            prefs: prefs,
                          ),
                          child: const Text(
                            'Revise',
                            style: TextStyle(fontSize: 11),
                          ),
                        ),
                      ),
                ],
              ),
            );

            final focusCard = ElevatedCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'CURRENT FOCUS',
                    style: LifeOsTokens.sectionOverline(
                      color: surfaces.textMuted,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (activeFocus.isEmpty)
                    Text(
                      'No passages currently in learning state.',
                      style: LifeOsTokens.caption(color: surfaces.textMuted),
                    )
                  else
                    for (final p in activeFocus)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '${p.surahName} ${p.ayahFrom}–${p.ayahTo}',
                        ),
                        subtitle: Text(
                          '${p.verseCount} verses · ${snapshot.reference.locateRange(p.surahNumber, p.ayahFrom, p.ayahTo).pageLabel}',
                          style: LifeOsTokens.caption(
                            color: surfaces.textMuted,
                            size: 11,
                          ),
                        ),
                        trailing: Text(
                          p.masteryLevel.label,
                          style: LifeOsTokens.caption(
                            color: p.masteryLevel.color,
                            size: 11,
                          ),
                        ),
                      ),
                ],
              ),
            );

            if (isWide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: dueCard),
                  const SizedBox(width: 12),
                  Expanded(child: focusCard),
                ],
              );
            }
            return Column(
              children: [
                dueCard,
                const SizedBox(height: 12),
                focusCard,
              ],
            );
          },
        ),
        const SizedBox(height: LifeOsTokens.spaceMd),

        // C. Recent Activity timeline
        ElevatedCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'RECENT ACTIVITY',
                    style: LifeOsTokens.sectionOverline(
                      color: surfaces.textMuted,
                    ),
                  ),
                  const Spacer(),
                  GhostButton(
                    color: LifeOsTokens.accentQuran,
                    onPressed: onOpenSessions,
                    child: const Text('All sessions'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (recentSessions.isEmpty)
                Text(
                  'No sessions recorded yet. Start memorizing, revising, reciting, reading, or listening whenever you are ready.',
                  style: LifeOsTokens.caption(color: surfaces.textMuted),
                )
              else
                for (final s in recentSessions)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: s.sessionType.color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    title: Text(
                      '${s.sessionType.label}'
                      '${s.surahNumber != null ? ' · ${snapshot.reference.surahByNumber(s.surahNumber!).transliteration}' : ''}',
                    ),
                    subtitle: Text(
                      '${df.format(s.startedAt.toLocal())} · ${(s.durationSeconds / 60).round()} min',
                      style: LifeOsTokens.caption(
                        color: surfaces.textMuted,
                        size: 11,
                      ),
                    ),
                    trailing: s.outcome != null
                        ? Text(
                            s.outcome!.label,
                            style: LifeOsTokens.caption(
                              color: s.outcome!.color,
                              size: 11,
                            ),
                          )
                        : null,
                  ),
            ],
          ),
        ),
        const SizedBox(height: LifeOsTokens.spaceMd),

        // Legacy reading logs & optional personal targets preserved
        ElevatedCard(
          padding: const EdgeInsets.all(16),
          child: Wrap(
            spacing: 12,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'READING LOG & OPTIONAL GOALS',
                    style: LifeOsTokens.sectionOverline(
                      color: surfaces.textMuted,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${readingLogs.length} reading logs · ${targets.length} personal notes/targets saved',
                    style: LifeOsTokens.caption(color: surfaces.textMuted),
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                children: [
                  SecondaryButton(
                    height: 32,
                    icon: LifeOsIcons.add,
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (_) => const _LogReadingDialog(),
                    ),
                    child: const Text('Log reading'),
                  ),
                  SecondaryButton(
                    height: 32,
                    icon: LifeOsIcons.goals,
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (_) => const _AddTargetDialog(),
                    ),
                    child: const Text('Add goal'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _OverviewMetric extends StatelessWidget {
  const _OverviewMetric({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.accent,
  });

  final String title;
  final String value;
  final String subtitle;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    return SizedBox(
      width: 196,
      child: ElevatedCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: LifeOsTokens.caption(color: surfaces.textMuted, size: 11),
            ),
            const SizedBox(height: 5),
            Text(
              value,
              style: LifeOsTokens.numeric(color: accent, size: 22),
            ),
            Text(
              subtitle,
              style: LifeOsTokens.caption(color: surfaces.textMuted, size: 10.5),
            ),
          ],
        ),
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
  final _startCtrl = TextEditingController();
  final _endCtrl = TextEditingController();
  final _pagesCtrl = TextEditingController(text: '2');

  @override
  void dispose() {
    _startCtrl.dispose();
    _endCtrl.dispose();
    _pagesCtrl.dispose();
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
            if (_startCtrl.text.trim().isEmpty ||
                _endCtrl.text.trim().isEmpty) {
              return;
            }
            final now = ref.read(clockProvider).nowUtc();
            await ref.read(quranRepositoryProvider).logReading(
                  id: ref.read(idGeneratorProvider).nextId(),
                  logDate: formatDateKey(now.toLocal()),
                  startReference: _startCtrl.text,
                  endReference: _endCtrl.text,
                  pagesRead: double.tryParse(_pagesCtrl.text.trim()) ?? 0,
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
            controller: _startCtrl,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'From',
              hintText: 'e.g. Page 1',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _endCtrl,
            decoration: const InputDecoration(
              labelText: 'To',
              hintText: 'e.g. Page 4',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _pagesCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Pages read'),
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
  final _descCtrl = TextEditingController();
  final _amountCtrl = TextEditingController(text: '2');
  String _type = 'revision';
  String _unit = 'pages';

  @override
  void dispose() {
    _descCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomDialog(
      title: 'Add optional personal goal',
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
            if (_descCtrl.text.trim().isEmpty) return;
            await ref.read(quranRepositoryProvider).addTarget(
                  id: ref.read(idGeneratorProvider).nextId(),
                  targetType: _type,
                  description: _descCtrl.text,
                  dailyAmount: int.tryParse(_amountCtrl.text.trim()) ?? 1,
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
            controller: _descCtrl,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Description'),
          ),
          const SizedBox(height: 10),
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
            onChanged: (v) {
              if (v != null) setState(() => _type = v);
            },
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _amountCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Amount'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _unit,
                  decoration: const InputDecoration(labelText: 'Unit'),
                  items: const [
                    DropdownMenuItem(value: 'pages', child: Text('Pages')),
                    DropdownMenuItem(value: 'ayahs', child: Text('Ayahs')),
                    DropdownMenuItem(value: 'minutes', child: Text('Minutes')),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _unit = v);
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
