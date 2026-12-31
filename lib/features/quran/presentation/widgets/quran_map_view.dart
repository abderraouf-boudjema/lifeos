import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/lifeos_widgets.dart';
import '../../data/quran_repository.dart';
import '../../domain/quran_intelligence.dart';
import '../../domain/quran_models.dart';
import '../../domain/quran_reference.dart';
import 'quran_memorization_view.dart';
import 'quran_visual_tokens.dart';

/// The four explorable layers of the Madinah Mushaf.
enum QuranMapViewMode { surah, juz, hizb, page }

/// Direct navigation target into the Quran map (used by the Command Center
/// progress visualization and overview cards).
@immutable
class QuranMapTarget {
  const QuranMapTarget(this.mode, this.number);

  final QuranMapViewMode mode;
  final int number;
}

enum _MapStatusFilter { all, notStarted, learning, memorized, reinforce, due }

/// Visual centerpiece of the Quran module: interactive live map covering all
/// **114 Surahs**, **30 Juz**, **60 Hizb**, and **604 Madinah Mushaf pages**.
///
/// Every cell is derived strictly from stored memorization passages projected
/// onto the verified Madinah Mushaf reference — never fabricated values.
class QuranMapView extends ConsumerStatefulWidget {
  const QuranMapView({
    super.key,
    required this.snapshot,
    required this.passages,
    required this.onAddPassage,
    required this.onPlaySurahAudio,
    this.initialTarget,
    this.onTargetConsumed,
  });

  final QuranCoverageSnapshot snapshot;
  final List<QuranProgressItem> passages;
  final void Function(int surahNumber, int ayahFrom, int ayahTo) onAddPassage;
  final void Function(int surahNumber)? onPlaySurahAudio;
  final QuranMapTarget? initialTarget;
  final VoidCallback? onTargetConsumed;

  @override
  ConsumerState<QuranMapView> createState() => _QuranMapViewState();
}

class _QuranMapViewState extends ConsumerState<QuranMapView> {
  QuranMapViewMode _mode = QuranMapViewMode.surah;
  _MapStatusFilter _filter = _MapStatusFilter.all;
  final _searchCtrl = TextEditingController();
  String _query = '';
  double _pageCellSize = 30;
  QuranMapTarget? _handledTarget;

  @override
  void initState() {
    super.initState();
    if (widget.initialTarget != null) {
      _mode = widget.initialTarget!.mode;
      _handledTarget = widget.initialTarget;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openTarget(widget.initialTarget!);
      });
    }
  }

  @override
  void didUpdateWidget(covariant QuranMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final target = widget.initialTarget;
    if (target != null && target != _handledTarget) {
      _handledTarget = target;
      setState(() {
        _mode = target.mode;
        _filter = _MapStatusFilter.all;
        _query = '';
        _searchCtrl.clear();
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openTarget(target);
      });
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openTarget(QuranMapTarget target) {
    final refData = widget.snapshot.reference;
    final index = target.number;
    switch (target.mode) {
      case QuranMapViewMode.surah:
        if (index >= 1 && index <= 114) {
          _openSurahDetail(
            context,
            refData.surahByNumber(index),
            widget.snapshot.surahCoverage[index - 1],
          );
        }
      case QuranMapViewMode.juz:
        if (index >= 1 && index <= 30) {
          _openSpanDetail(
            context,
            title: 'Juz $index',
            spans: refData.spansForJuz(index),
            cov: widget.snapshot.juzCoverage[index - 1],
          );
        }
      case QuranMapViewMode.hizb:
        if (index >= 1 && index <= 60) {
          _openSpanDetail(
            context,
            title: 'Hizb $index',
            spans: refData.spansForHizb(index),
            cov: widget.snapshot.hizbCoverage[index - 1],
          );
        }
      case QuranMapViewMode.page:
        if (index >= 1 && index <= 604) {
          _openSpanDetail(
            context,
            title: 'Page $index',
            spans: refData.spansForPage(index),
            cov: widget.snapshot.pageCoverage[index - 1],
          );
        }
    }
    widget.onTargetConsumed?.call();
  }

  bool _matchesFilter(QuranCoverage cov) {
    return switch (_filter) {
      _MapStatusFilter.all => true,
      _MapStatusFilter.notStarted => cov.startedVerses == 0,
      _MapStatusFilter.learning =>
        cov.learningVerses > 0 || cov.newVerses > 0,
      _MapStatusFilter.memorized =>
        cov.memorizedVerses > 0 && cov.memorizedFraction >= 0.999,
      _MapStatusFilter.reinforce => cov.needsReinforcementVerses > 0,
      _MapStatusFilter.due => cov.dueCount > 0 || cov.overdueCount > 0,
    };
  }

  bool _matchesNumberQuery(int number) {
    final q = _query.trim();
    if (q.isEmpty) return true;
    return number.toString().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final refData = widget.snapshot.reference;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Controls strip: View mode + search + zoom
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            LifeOsTokens.spaceLg,
            LifeOsTokens.spaceMd,
            LifeOsTokens.spaceLg,
            LifeOsTokens.spaceSm,
          ),
          child: Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: surfaces.sidebarBackground,
                  borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusMd),
                  border: Border.all(color: surfaces.subtleBorder),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final m in QuranMapViewMode.values)
                      InkWell(
                        onTap: () => setState(() => _mode = m),
                        borderRadius: BorderRadius.circular(7),
                        child: AnimatedContainer(
                          duration: LifeOsTokens.animFast,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: _mode == m
                                ? QuranVisualTokens.emerald
                                    .withValues(alpha: 0.2)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: Text(
                            switch (m) {
                              QuranMapViewMode.surah => 'Surah (114)',
                              QuranMapViewMode.juz => 'Juz (30)',
                              QuranMapViewMode.hizb => 'Hizb (60)',
                              QuranMapViewMode.page => 'Page (604)',
                            },
                            style: LifeOsTokens.caption(
                              color: _mode == m
                                  ? QuranVisualTokens.emerald
                                  : surfaces.textMuted,
                              size: 11.6,
                              weight: _mode == m
                                  ? LifeOsTokens.weightSemibold
                                  : LifeOsTokens.weightRegular,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Wrap(
                spacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 220,
                    child: SearchField(
                      controller: _searchCtrl,
                      hintText: switch (_mode) {
                        QuranMapViewMode.surah => 'Search Surah or number...',
                        QuranMapViewMode.juz => 'Filter Juz (1–30)...',
                        QuranMapViewMode.hizb => 'Filter Hizb (1–60)...',
                        QuranMapViewMode.page => 'Filter page (1–604)...',
                      },
                      onChanged: (v) => setState(() => _query = v),
                    ),
                  ),
                  if (_mode == QuranMapViewMode.page)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Zoom',
                          style: LifeOsTokens.caption(
                            color: surfaces.textMuted,
                            size: 11,
                          ),
                        ),
                        SizedBox(
                          width: 110,
                          child: Slider(
                            value: _pageCellSize,
                            min: 20,
                            max: 48,
                            activeColor: QuranVisualTokens.emerald,
                            onChanged: (v) =>
                                setState(() => _pageCellSize = v),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ],
          ),
        ),

        // Filter chips + compact legend
        Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: LifeOsTokens.spaceLg,
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final f in _MapStatusFilter.values) ...[
                  LifeOsFilterChip(
                    label: switch (f) {
                      _MapStatusFilter.all => 'All',
                      _MapStatusFilter.notStarted => 'Not started',
                      _MapStatusFilter.learning => 'Learning',
                      _MapStatusFilter.memorized => 'Memorized',
                      _MapStatusFilter.reinforce => 'Reinforce',
                      _MapStatusFilter.due => 'Due / Overdue',
                    },
                    selected: _filter == f,
                    onSelected: (_) => setState(() => _filter = f),
                  ),
                  const SizedBox(width: 6),
                ],
                const SizedBox(width: 14),
                const _LegendDot(QuranVisualTokens.emerald, 'Memorized'),
                const SizedBox(width: 10),
                const _LegendDot(QuranVisualTokens.turquoise, 'Learning'),
                const SizedBox(width: 10),
                const _LegendDot(QuranVisualTokens.reinforcement, 'Reinforce'),
                const SizedBox(width: 10),
                const _LegendDot(QuranVisualTokens.overdue, 'Overdue'),
                const SizedBox(width: 10),
                const _LegendDot(LifeOsTokens.textMuted, 'Not started'),
              ],
            ),
          ),
        ),
        const SizedBox(height: LifeOsTokens.spaceSm),

        // Active Map Surface with subtle geometric identity
        Expanded(
          child: QuranGeometryBackdrop(
            cellSize: 92,
            opacity: 0.035,
            child: AnimatedSwitcher(
              duration: LifeOsTokens.animNormal,
              switchInCurve: LifeOsTokens.curveStandard,
              switchOutCurve: LifeOsTokens.curveStandard,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.985, end: 1.0).animate(
                    animation,
                  ),
                  child: child,
                ),
              ),
              child: switch (_mode) {
                QuranMapViewMode.surah => _buildSurahGrid(refData, surfaces),
                QuranMapViewMode.juz => _buildJuzGrid(refData, surfaces),
                QuranMapViewMode.hizb => _buildHizbGrid(refData, surfaces),
                QuranMapViewMode.page => _buildPageGrid(refData, surfaces),
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSurahGrid(
    MadinahMushafReference refData,
    LifeOsSurfaceColors surfaces,
  ) {
    final q = _query.trim().toLowerCase();
    final items = refData.surahs.where((s) {
      final cov = widget.snapshot.surahCoverage[s.number - 1];
      if (!_matchesFilter(cov)) return false;
      if (q.isEmpty) return true;
      return s.number.toString() == q ||
          s.transliteration.toLowerCase().contains(q) ||
          s.englishName.toLowerCase().contains(q) ||
          s.arabicName.contains(q);
    }).toList(growable: false);

    if (items.isEmpty) {
      return const Center(
        child: EmptyState(
          icon: LifeOsIcons.quran,
          title: 'No matching Surahs',
          subtitle: 'Clear the search or status filter to see all 114 Surahs.',
        ),
      );
    }

    return LayoutBuilder(
      key: const ValueKey('map-surah'),
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 560;
        return GridView.builder(
          padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
          gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: compact ? 168 : 240,
            mainAxisExtent: compact ? 106 : 112,
            crossAxisSpacing: compact ? 8 : 10,
            mainAxisSpacing: compact ? 8 : 10,
          ),
          itemCount: items.length,
          itemBuilder: (context, idx) {
            final s = items[idx];
            final cov = widget.snapshot.surahCoverage[s.number - 1];
            final accent = QuranVisualTokens.coverageColor(cov, surfaces);
            final hasAny = cov.startedVerses > 0;
            final pct = (cov.memorizedFraction * 100).round();
            final status = quranCoverageStatusLabel(cov);

            return Tooltip(
              message:
                  '${s.number}. ${s.transliteration} (${s.arabicName})\n'
                  '${cov.memorizedVerses}/${s.verseCount} verses memorized · $status\n'
                  'Pages ${s.startPage}–${s.endPage} · ${cov.revisionBadge.label}',
              child: InkWell(
                onTap: () => _openSurahDetail(context, s, cov),
                borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusMd),
                child: Container(
                  padding: EdgeInsets.all(compact ? 10 : 12),
                  decoration: BoxDecoration(
                    color: hasAny
                        ? accent.withValues(alpha: 0.08)
                        : surfaces.cardBackground,
                    borderRadius:
                        LifeOsTokens.borderRadius(LifeOsTokens.radiusMd),
                    border: Border.all(
                      color: hasAny
                          ? accent.withValues(alpha: 0.35)
                          : surfaces.subtleBorder,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 24,
                            height: 24,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: hasAny
                                  ? accent.withValues(alpha: 0.2)
                                  : surfaces.cardElevated,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '${s.number}',
                              style: LifeOsTokens.caption(
                                color: hasAny ? accent : surfaces.textMuted,
                                size: 10.5,
                                weight: LifeOsTokens.weightSemibold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              s.transliteration,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: LifeOsTokens.label(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurface,
                                size: compact ? 11.5 : 12.2,
                                weight: LifeOsTokens.weightSemibold,
                              ),
                            ),
                          ),
                          Directionality(
                            textDirection: TextDirection.rtl,
                            child: Text(
                              s.arabicName,
                              style: QuranVisualTokens.arabic(
                                size: compact ? 14 : 16,
                                color: hasAny
                                    ? accent
                                    : Theme.of(context)
                                        .colorScheme
                                        .onSurface,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${s.englishName} · ${s.verseCount} v · p.${s.startPage}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: LifeOsTokens.caption(
                          color: surfaces.textMuted,
                          size: 10.4,
                        ),
                      ),
                      const Spacer(),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: cov.startedFraction,
                          minHeight: 4,
                          backgroundColor: surfaces.cardElevated,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            hasAny ? accent : surfaces.subtleBorder,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Text(
                            hasAny ? '$pct% mem · $status' : status,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: LifeOsTokens.caption(
                              color: hasAny ? accent : surfaces.textMuted,
                              size: 9.8,
                            ),
                          ),
                          const Spacer(),
                          if (cov.revisionBadge != RevisionState.notScheduled)
                            Text(
                              cov.revisionBadge.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: LifeOsTokens.caption(
                                color: cov.revisionBadge.color,
                                size: 9.6,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildJuzGrid(
    MadinahMushafReference refData,
    LifeOsSurfaceColors surfaces,
  ) {
    final indices = [
      for (int j = 1; j <= 30; j++)
        if (_matchesNumberQuery(j) &&
            _matchesFilter(widget.snapshot.juzCoverage[j - 1]))
          j,
    ];
    if (indices.isEmpty) {
      return const Center(
        child: EmptyState(
          icon: LifeOsIcons.grid,
          title: 'No matching Juz',
          subtitle: 'Clear the search or status filter.',
        ),
      );
    }
    return LayoutBuilder(
      key: const ValueKey('map-juz'),
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 560;
        return GridView.builder(
          padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
          gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: compact ? 155 : 215,
            mainAxisExtent: compact ? 104 : 112,
            crossAxisSpacing: compact ? 8 : 10,
            mainAxisSpacing: compact ? 8 : 10,
          ),
          itemCount: indices.length,
          itemBuilder: (context, i) {
            final j = indices[i];
            final cov = widget.snapshot.juzCoverage[j - 1];
            final spans = refData.spansForJuz(j);
            final accent = QuranVisualTokens.coverageColor(cov, surfaces);
            final hasAny = cov.startedVerses > 0;
            final pct = (cov.memorizedFraction * 100).round();

            return Tooltip(
              message:
                  'Juz $j · ${cov.memorizedVerses}/${cov.totalVerses} memorized\n'
                  '${refData.describeSpans(spans)}\n'
                  '${quranCoverageStatusLabel(cov)} · ${cov.revisionBadge.label}',
              child: InkWell(
                onTap: () => _openSpanDetail(
                  context,
                  title: 'Juz $j',
                  spans: spans,
                  cov: cov,
                ),
                borderRadius:
                    LifeOsTokens.borderRadius(LifeOsTokens.radiusMd),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: hasAny
                        ? accent.withValues(alpha: 0.08)
                        : surfaces.cardBackground,
                    borderRadius:
                        LifeOsTokens.borderRadius(LifeOsTokens.radiusMd),
                    border: Border.all(
                      color: hasAny
                          ? accent.withValues(alpha: 0.38)
                          : surfaces.subtleBorder,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Juz $j',
                            style: LifeOsTokens.heading3(
                              color: hasAny
                                  ? accent
                                  : Theme.of(context)
                                      .colorScheme
                                      .onSurface,
                              size: 14,
                              weight: LifeOsTokens.weightSemibold,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '$pct%',
                            style: LifeOsTokens.numeric(
                              color: hasAny ? accent : surfaces.textMuted,
                              size: 14,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        refData.describeSpans(spans),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: LifeOsTokens.caption(
                          color: surfaces.textMuted,
                          size: 10.2,
                        ),
                      ),
                      const Spacer(),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: cov.memorizedFraction,
                          minHeight: 5,
                          backgroundColor: surfaces.cardElevated,
                          valueColor: AlwaysStoppedAnimation<Color>(accent),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildHizbGrid(
    MadinahMushafReference refData,
    LifeOsSurfaceColors surfaces,
  ) {
    final indices = [
      for (int h = 1; h <= 60; h++)
        if (_matchesNumberQuery(h) &&
            _matchesFilter(widget.snapshot.hizbCoverage[h - 1]))
          h,
    ];
    if (indices.isEmpty) {
      return const Center(
        child: EmptyState(
          icon: LifeOsIcons.grid,
          title: 'No matching Hizb',
          subtitle: 'Clear the search or status filter.',
        ),
      );
    }
    return LayoutBuilder(
      key: const ValueKey('map-hizb'),
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 560;
        return GridView.builder(
          padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
          gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: compact ? 132 : 170,
            mainAxisExtent: compact ? 84 : 88,
            crossAxisSpacing: compact ? 6 : 8,
            mainAxisSpacing: compact ? 6 : 8,
          ),
          itemCount: indices.length,
          itemBuilder: (context, i) {
            final h = indices[i];
            final juz = ((h - 1) ~/ 2) + 1;
            final cov = widget.snapshot.hizbCoverage[h - 1];
            final spans = refData.spansForHizb(h);
            final accent = QuranVisualTokens.coverageColor(cov, surfaces);
            final hasAny = cov.startedVerses > 0;
            final pct = (cov.memorizedFraction * 100).round();

            return Tooltip(
              message:
                  'Hizb $h (Juz $juz) · ${cov.memorizedVerses}/${cov.totalVerses} memorized\n'
                  '${refData.describeSpans(spans)}\n'
                  '${quranCoverageStatusLabel(cov)} · ${cov.revisionBadge.label}',
              child: InkWell(
                onTap: () => _openSpanDetail(
                  context,
                  title: 'Hizb $h',
                  spans: spans,
                  cov: cov,
                ),
                borderRadius:
                    LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: hasAny
                        ? accent.withValues(alpha: 0.1)
                        : surfaces.cardBackground,
                    borderRadius:
                        LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
                    border: Border.all(
                      color: hasAny
                          ? accent.withValues(alpha: 0.35)
                          : surfaces.subtleBorder,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'H$h',
                            style: LifeOsTokens.label(
                              color: hasAny
                                  ? accent
                                  : Theme.of(context)
                                      .colorScheme
                                      .onSurface,
                              size: 12.5,
                              weight: LifeOsTokens.weightSemibold,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            'J$juz',
                            style: LifeOsTokens.caption(
                              color: surfaces.textMuted,
                              size: 9.8,
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      Text(
                        hasAny
                            ? '$pct% (${cov.memorizedVerses}/${cov.totalVerses})'
                            : '0%',
                        style: LifeOsTokens.caption(
                          color: hasAny ? accent : surfaces.textMuted,
                          size: 10,
                        ),
                      ),
                      const SizedBox(height: 3),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                          value: cov.memorizedFraction,
                          minHeight: 3.5,
                          backgroundColor: surfaces.cardElevated,
                          valueColor: AlwaysStoppedAnimation<Color>(accent),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildPageGrid(
    MadinahMushafReference refData,
    LifeOsSurfaceColors surfaces,
  ) {
    final pages = [
      for (int p = 1; p <= 604; p++)
        if (_matchesNumberQuery(p) &&
            _matchesFilter(widget.snapshot.pageCoverage[p - 1]))
          p,
    ];

    if (pages.isEmpty) {
      return const Center(
        child: EmptyState(
          icon: LifeOsIcons.grid,
          title: 'No matching pages',
          subtitle: 'Clear the search or status filter to see all 604 pages.',
        ),
      );
    }

    return SingleChildScrollView(
      key: const ValueKey('map-page'),
      padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
      child: Wrap(
        spacing: 4,
        runSpacing: 4,
        children: [
          for (final p in pages)
            Builder(
              builder: (context) {
                final cov = widget.snapshot.pageCoverage[p - 1];
                final spans = refData.spansForPage(p);
                final first = spans.first;
                final juz = refData.juzOf(first.surahNumber, first.ayahFrom);
                final hizb = refData.hizbOf(first.surahNumber, first.ayahFrom);
                final hasAny = cov.startedVerses > 0;
                final accent = QuranVisualTokens.coverageColor(cov, surfaces);
                final bg = hasAny
                    ? accent.withValues(
                        alpha: 0.22 + cov.startedFraction * 0.58,
                      )
                    : surfaces.cardBackground;
                return Tooltip(
                  message:
                      'Page $p · Juz $juz · Hizb $hizb\n'
                      '${refData.describeSpans(spans)}\n'
                      '${cov.memorizedVerses}/${cov.totalVerses} memorized'
                      ' · ${cov.revisionBadge.label}',
                  child: InkWell(
                    onTap: () => _openSpanDetail(
                      context,
                      title: 'Page $p',
                      spans: spans,
                      cov: cov,
                    ),
                    borderRadius: BorderRadius.circular(5),
                    child: Container(
                      width: _pageCellSize,
                      height: _pageCellSize,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: bg,
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(
                          color: hasAny
                              ? accent.withValues(alpha: 0.65)
                              : surfaces.subtleBorder,
                          width: hasAny ? 1.0 : 0.6,
                        ),
                      ),
                      child: Text(
                        '$p',
                        style: TextStyle(
                          fontSize: (_pageCellSize * 0.30).clamp(7.5, 11.5),
                          fontWeight:
                              hasAny ? FontWeight.w600 : FontWeight.w400,
                          color: hasAny ? Colors.white : surfaces.textMuted,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  void _openSurahDetail(
    BuildContext context,
    SurahMeta surah,
    QuranCoverage cov,
  ) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final refData = widget.snapshot.reference;
    final surahPassages = widget.passages
        .where((p) => p.surahNumber == surah.number)
        .toList(growable: false)
      ..sort((a, b) => a.ayahFrom.compareTo(b.ayahFrom));
    final accent = QuranVisualTokens.coverageColor(cov, surfaces);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: surfaces.cardBackground,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.74,
        maxChildSize: 0.93,
        minChildSize: 0.4,
        builder: (_, scrollCtrl) => ListView(
          controller: scrollCtrl,
          padding: const EdgeInsets.all(20),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${surah.number}. ${surah.transliteration} — ${surah.englishName}',
                        style: Theme.of(ctx).textTheme.titleLarge,
                      ),
                      Text(
                        '${surah.verseCount} verses · ${surah.revelationPlace} · '
                        'Pages ${surah.startPage}–${surah.endPage}',
                        style: LifeOsTokens.caption(color: surfaces.textMuted),
                      ),
                    ],
                  ),
                ),
                Directionality(
                  textDirection: TextDirection.rtl,
                  child: Text(
                    surah.arabicName,
                    style: QuranVisualTokens.arabic(
                      size: 26,
                      color: accent,
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                QuranStatePill(
                  label: quranCoverageStatusLabel(cov),
                  color: accent,
                ),
                if (cov.revisionBadge != RevisionState.notScheduled)
                  QuranStatePill(
                    label: cov.revisionBadge.label,
                    color: cov.revisionBadge.color,
                  ),
                Text(
                  '${cov.memorizedVerses}/${surah.verseCount} memorized'
                  '${cov.revisedVerses > 0 ? ' · ${cov.revisedVerses} revised' : ''}',
                  style: LifeOsTokens.caption(color: surfaces.textMuted),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                PrimaryButton(
                  height: 36,
                  color: QuranVisualTokens.emerald,
                  foregroundColor: LifeOsTokens.bgPrimary,
                  icon: LifeOsIcons.add,
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    widget.onAddPassage(surah.number, 1, surah.verseCount);
                  },
                  child: const Text('Add passage'),
                ),
                if (widget.onPlaySurahAudio != null)
                  SecondaryButton(
                    height: 36,
                    icon: LifeOsIcons.play,
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      widget.onPlaySurahAudio!(surah.number);
                    },
                    child: const Text('Play audio'),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              'VERSE MAP (${cov.memorizedVerses}/${surah.verseCount} memorized)',
              style: LifeOsTokens.sectionOverline(color: surfaces.textMuted),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                for (int a = 1; a <= surah.verseCount; a++)
                  Builder(
                    builder: (_) {
                      final st = widget.snapshot.stateOfVerse(surah.number, a);
                      final page = refData.pageOf(surah.number, a);
                      final color = st?.color ?? surfaces.cardElevated;
                      final revised =
                          widget.snapshot.isVerseRevised(surah.number, a);
                      return Tooltip(
                        message:
                            '${surah.transliteration} $a · p.$page · Juz ${refData.juzOf(surah.number, a)}'
                            ' · ${st?.label ?? 'Not started'}${revised ? ' · Revised' : ''}',
                        child: InkWell(
                          onTap: () {
                            Navigator.of(ctx).pop();
                            widget.onAddPassage(surah.number, a, a);
                          },
                          borderRadius: BorderRadius.circular(5),
                          child: Container(
                            width: 28,
                            height: 26,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: st != null
                                  ? color.withValues(alpha: 0.28)
                                  : surfaces.cardElevated,
                              borderRadius: BorderRadius.circular(5),
                              border: Border.all(
                                color: st != null
                                    ? color.withValues(alpha: 0.7)
                                    : surfaces.subtleBorder,
                              ),
                            ),
                            child: Text(
                              '$a',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: st != null
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                                color:
                                    st != null ? color : surfaces.textMuted,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
            if (surahPassages.isNotEmpty) ...[
              const SizedBox(height: 18),
              Text(
                'SAVED PASSAGES (${surahPassages.length})',
                style: LifeOsTokens.sectionOverline(color: surfaces.textMuted),
              ),
              const SizedBox(height: 8),
              for (final p in surahPassages)
                _buildPassageRow(
                  ctx,
                  p,
                  refData,
                  surfaces,
                  showSurahName: false,
                ),
            ],
          ],
        ),
      ),
    );
  }

  void _openSpanDetail(
    BuildContext context, {
    required String title,
    required List<VerseSpan> spans,
    required QuranCoverage cov,
  }) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final refData = widget.snapshot.reference;
    final first = spans.first;
    final last = spans.last;
    final juzSpan =
        'Juz ${refData.juzOf(first.surahNumber, first.ayahFrom)}'
        '${refData.juzOf(last.surahNumber, last.ayahTo) != refData.juzOf(first.surahNumber, first.ayahFrom)
            ? '–${refData.juzOf(last.surahNumber, last.ayahTo)}'
            : ''}';
    final hizbSpan =
        'Hizb ${refData.hizbOf(first.surahNumber, first.ayahFrom)}'
        '${refData.hizbOf(last.surahNumber, last.ayahTo) != refData.hizbOf(first.surahNumber, first.ayahFrom)
            ? '–${refData.hizbOf(last.surahNumber, last.ayahTo)}'
            : ''}';
    final pageSpan =
        'Page ${refData.pageOf(first.surahNumber, first.ayahFrom)}'
        '${refData.pageOf(last.surahNumber, last.ayahTo) != refData.pageOf(first.surahNumber, first.ayahFrom)
            ? '–${refData.pageOf(last.surahNumber, last.ayahTo)}'
            : ''}';
    final accent = QuranVisualTokens.coverageColor(cov, surfaces);
    final relatedPassages = widget.passages.where((p) {
      return spans.any(
        (sp) =>
            p.surahNumber == sp.surahNumber &&
            p.ayahFrom <= sp.ayahTo &&
            p.ayahTo >= sp.ayahFrom,
      );
    }).toList(growable: false)
      ..sort((a, b) {
        final s = a.surahNumber.compareTo(b.surahNumber);
        return s != 0 ? s : a.ayahFrom.compareTo(b.ayahFrom);
      });

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: surfaces.cardBackground,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.68,
        maxChildSize: 0.92,
        minChildSize: 0.4,
        builder: (_, scrollCtrl) => ListView(
          controller: scrollCtrl,
          padding: const EdgeInsets.all(20),
          children: [
            Text(title, style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              '$juzSpan · $hizbSpan · $pageSpan',
              style: LifeOsTokens.caption(
                color: QuranVisualTokens.turquoise,
                size: 11.6,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              refData.describeSpans(spans),
              style: LifeOsTokens.bodySmall(
                color: Theme.of(ctx).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                QuranStatePill(
                  label: quranCoverageStatusLabel(cov),
                  color: accent,
                ),
                QuranStatePill(
                  label: cov.revisionBadge.label,
                  color: cov.revisionBadge.color,
                  compact: true,
                ),
              ],
            ),
            const SizedBox(height: 12),
            ProgressBar(
              value: cov.memorizedFraction,
              color: accent,
              height: 6,
              label:
                  '${cov.memorizedVerses} of ${cov.totalVerses} verses memorized',
              showPercentage: true,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              children: [
                Text(
                  '${cov.learningVerses + cov.newVerses} learning',
                  style: LifeOsTokens.caption(
                    color: QuranVisualTokens.turquoise,
                    size: 11,
                  ),
                ),
                Text(
                  '${cov.needsReinforcementVerses} reinforce',
                  style: LifeOsTokens.caption(
                    color: QuranVisualTokens.reinforcement,
                    size: 11,
                  ),
                ),
                Text(
                  '${cov.revisedVerses} revised',
                  style: LifeOsTokens.caption(
                    color: QuranVisualTokens.emerald,
                    size: 11,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            PrimaryButton(
              height: 36,
              color: QuranVisualTokens.emerald,
              foregroundColor: LifeOsTokens.bgPrimary,
              icon: LifeOsIcons.add,
              onPressed: () {
                Navigator.of(ctx).pop();
                widget.onAddPassage(
                  first.surahNumber,
                  first.ayahFrom,
                  first.ayahTo,
                );
              },
              child: const Text('Add passage for this unit'),
            ),
            const SizedBox(height: 18),
            Text(
              'SURAHS & VERSE RANGES',
              style: LifeOsTokens.sectionOverline(color: surfaces.textMuted),
            ),
            const SizedBox(height: 8),
            for (final sp in spans)
              Builder(
                builder: (_) {
                  final s = refData.surahByNumber(sp.surahNumber);
                  return ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      '${s.number}. ${s.transliteration} (${sp.ayahFrom}–${sp.ayahTo})',
                    ),
                    subtitle: Text(
                      '${sp.verseCount} verses · p.${refData.pageOf(sp.surahNumber, sp.ayahFrom)}',
                      style: LifeOsTokens.caption(color: surfaces.textMuted),
                    ),
                    trailing: GhostButton(
                      color: QuranVisualTokens.emerald,
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        widget.onAddPassage(
                          sp.surahNumber,
                          sp.ayahFrom,
                          sp.ayahTo,
                        );
                      },
                      child: const Text('Add'),
                    ),
                  );
                },
              ),
            if (relatedPassages.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                'MEMORIZATION RECORDS (${relatedPassages.length})',
                style: LifeOsTokens.sectionOverline(color: surfaces.textMuted),
              ),
              const SizedBox(height: 8),
              for (final p in relatedPassages)
                _buildPassageRow(ctx, p, refData, surfaces),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPassageRow(
    BuildContext ctx,
    QuranProgressItem passage,
    MadinahMushafReference refData,
    LifeOsSurfaceColors surfaces, {
    bool showSurahName = true,
  }) {
    final meta = refData.surahByNumber(passage.surahNumber);
    final revState = passage.revisionStateAt(DateTime.now());
    final loc = refData.locateRange(
      passage.surahNumber,
      passage.ayahFrom,
      passage.ayahTo,
    );
    final prefs =
        ref.read(quranPreferencesProvider).value ?? const QuranPreferencesData();

    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(
          color: passage.masteryLevel.color,
          shape: BoxShape.circle,
        ),
      ),
      title: Text(
        '${showSurahName ? '${meta.transliteration} ' : ''}Verses ${passage.ayahFrom}–${passage.ayahTo}',
      ),
      subtitle: Text(
        '${passage.masteryLevel.label} · ${loc.pageLabel} · ${revState.label}',
        style: LifeOsTokens.caption(color: surfaces.textMuted, size: 10.6),
      ),
      trailing: Wrap(
        spacing: 4,
        children: [
          GhostButton(
            color: QuranVisualTokens.emerald,
            onPressed: () async {
              Navigator.of(ctx).pop();
              await showRecordRevisionDialog(
                context,
                passage: passage,
                prefs: prefs,
              );
            },
            child: const Text('Revise', style: TextStyle(fontSize: 11)),
          ),
          GhostButton(
            color: surfaces.textMuted,
            onPressed: () async {
              Navigator.of(ctx).pop();
              await showAddOrEditPassageDialog(
                context,
                mushaf: refData,
                existingPassages: widget.passages,
                editing: passage,
              );
            },
            child: const Text('Edit', style: TextStyle(fontSize: 11)),
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot(this.color, this.label);

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: LifeOsTokens.caption(
            color: LifeOsSurfaceColors.of(context).textMuted,
            size: 10.4,
          ),
        ),
      ],
    );
  }
}
