import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/lifeos_widgets.dart';
import '../../../study_center/data/study_center_providers.dart';
import '../../../study_center/domain/study_models.dart';
import '../../data/academic_notes_repository.dart';
import '../../domain/academic_note_models.dart';
import '../../domain/zettel_parser.dart';

enum _GraphColorMode { noteType, subject }

/// Interactive force-directed Knowledge Graph with search, type/subject filters,
/// orphan toggle, local-graph focus, hover highlighting, mouse-wheel zoom,
/// and responsive layout for larger vaults.
class ZettelGraphView extends ConsumerStatefulWidget {
  const ZettelGraphView({
    super.key,
    required this.onOpenNote,
  });

  final ValueChanged<String> onOpenNote;

  @override
  ConsumerState<ZettelGraphView> createState() => _ZettelGraphViewState();
}

class _ZettelGraphViewState extends ConsumerState<ZettelGraphView> {
  final Map<String, Offset> _positions = <String, Offset>{};
  final _searchCtrl = TextEditingController();

  String _search = '';
  AcademicNoteType? _typeFilter;
  String? _subjectFilter;
  bool _hideOrphans = false;
  bool _localOnly = false;
  bool _showFilters = true;
  _GraphColorMode _colorMode = _GraphColorMode.noteType;

  String? _selectedId;
  String? _hoveredId;
  String? _draggedId;
  Offset _pan = Offset.zero;
  double _zoom = 1.0;
  String _lastSignature = '';
  int _layoutVersion = 0;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _ensureLayout(
    List<AcademicNote> notes,
    List<AcademicNoteLink> links, {
    bool force = false,
  }) {
    final sig = '${notes.map((n) => n.id).join(',')}|${links.length}';
    if (!force && sig == _lastSignature) return;
    _lastSignature = sig;

    if (force) _positions.clear();

    for (int i = 0; i < notes.length; i++) {
      final id = notes[i].id;
      if (!_positions.containsKey(id)) {
        final angle = (2 * math.pi * i) / math.max(1, notes.length);
        final r = notes.length <= 1 ? 0.0 : 120.0 + (i % 4) * 32.0;
        _positions[id] = Offset(math.cos(angle) * r, math.sin(angle) * r);
      }
    }

    // Scale iterations down on large vaults to stay responsive on low-RAM laptops.
    final iterations = notes.length > 100
        ? 25
        : (notes.length > 50 ? 40 : 60);
    final ids = notes.map((n) => n.id).toList(growable: false);
    final validSet = ids.toSet();
    final activeLinks = links
        .where(
          (l) =>
              validSet.contains(l.sourceNoteId) &&
              validSet.contains(l.targetNoteId),
        )
        .toList(growable: false);

    for (int step = 0; step < iterations; step++) {
      final forces = <String, Offset>{for (final id in ids) id: Offset.zero};

      for (int i = 0; i < ids.length; i++) {
        for (int j = i + 1; j < ids.length; j++) {
          final a = ids[i];
          final b = ids[j];
          final d = _positions[b]! - _positions[a]!;
          final dist = math.max(14.0, d.distance);
          final rep = 5600.0 / (dist * dist);
          final dir = d / dist;
          forces[a] = forces[a]! - dir * rep;
          forces[b] = forces[b]! + dir * rep;
        }
      }

      for (final l in activeLinks) {
        final p1 = _positions[l.sourceNoteId]!;
        final p2 = _positions[l.targetNoteId]!;
        final d = p2 - p1;
        final dist = math.max(1.0, d.distance);
        const rest = 100.0;
        final pull = (dist - rest) * 0.06;
        final dir = d / dist;
        forces[l.sourceNoteId] = forces[l.sourceNoteId]! + dir * pull;
        forces[l.targetNoteId] = forces[l.targetNoteId]! - dir * pull;
      }

      for (final id in ids) {
        final p = _positions[id]!;
        forces[id] = forces[id]! - p * 0.015;
        final next = p + forces[id]! * 0.6;
        _positions[id] = Offset(
          next.dx.clamp(-420.0, 420.0),
          next.dy.clamp(-320.0, 320.0),
        );
      }
    }
    _layoutVersion++;
  }

  Offset _toScreen(Offset world, Size size) =>
      Offset(size.width / 2, size.height / 2) + _pan + world * _zoom;

  Offset _toWorld(Offset screen, Size size) =>
      (screen - Offset(size.width / 2, size.height / 2) - _pan) / _zoom;

  String? _hitTest(Offset localPos, Size size, List<AcademicNote> notes) {
    for (final n in notes.reversed) {
      final pos = _positions[n.id];
      if (pos == null) continue;
      if ((_toScreen(pos, size) - localPos).distance <= 22.0) {
        return n.id;
      }
    }
    return null;
  }

  Color _nodeColor(
    AcademicNote note,
    Map<String, StudySubjectItem> subjectById,
  ) {
    if (_colorMode == _GraphColorMode.subject &&
        note.subjectId != null &&
        subjectById.containsKey(note.subjectId!)) {
      return parseHexColor(subjectById[note.subjectId!]!.colorHex);
    }
    return note.noteType.color;
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final allNotes = ref.watch(academicNotesStreamProvider).value ?? const [];
    final allLinks =
        ref.watch(academicNoteLinksStreamProvider).value ?? const [];
    final studySubjects =
        ref.watch(studySubjectsStreamProvider).value ?? const [];
    final subjectById = {for (final s in studySubjects) s.id: s};

    if (allNotes.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(LifeOsTokens.spaceXl),
          child: EmptyState(
            icon: LifeOsIcons.version,
            iconColor: LifeOsTokens.highlightCyan,
            title: 'Your Knowledge Graph is empty',
            subtitle:
                'Create notes in the Vault and connect them with [[wikilinks]] to visualize your idea network.',
          ),
        ),
      );
    }

    // Compute degrees across the full vault first.
    final fullDegrees = <String, int>{};
    final inDegrees = <String, int>{};
    final outDegrees = <String, int>{};
    for (final l in allLinks) {
      fullDegrees[l.sourceNoteId] = (fullDegrees[l.sourceNoteId] ?? 0) + 1;
      fullDegrees[l.targetNoteId] = (fullDegrees[l.targetNoteId] ?? 0) + 1;
      outDegrees[l.sourceNoteId] = (outDegrees[l.sourceNoteId] ?? 0) + 1;
      inDegrees[l.targetNoteId] = (inDegrees[l.targetNoteId] ?? 0) + 1;
    }

    // Filter visible notes cleanly.
    final q = _search.trim().toLowerCase();
    final localSet = <String>{};
    if (_localOnly && _selectedId != null) {
      localSet.add(_selectedId!);
      for (final l in allLinks) {
        if (l.sourceNoteId == _selectedId) localSet.add(l.targetNoteId);
        if (l.targetNoteId == _selectedId) localSet.add(l.sourceNoteId);
      }
    }

    final visibleNotes = allNotes.where((n) {
      if (_localOnly && _selectedId != null && !localSet.contains(n.id)) {
        return false;
      }
      if (_typeFilter != null && n.noteType != _typeFilter) return false;
      if (_subjectFilter != null && n.subjectId != _subjectFilter) return false;
      if (_hideOrphans && (fullDegrees[n.id] ?? 0) == 0) return false;
      if (q.isNotEmpty) {
        final hay = '${n.title} ${n.tags.join(' ')}'.toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList(growable: false);

    final visibleIds = visibleNotes.map((n) => n.id).toSet();
    final visibleLinks = allLinks
        .where(
          (l) =>
              visibleIds.contains(l.sourceNoteId) &&
              visibleIds.contains(l.targetNoteId),
        )
        .toList(growable: false);

    _ensureLayout(visibleNotes, visibleLinks);

    final selectedNote = _selectedId != null
        ? allNotes.where((n) => n.id == _selectedId).firstOrNull
        : null;
    final focusId = _hoveredId ?? _selectedId;
    final colors = {
      for (final n in visibleNotes) n.id: _nodeColor(n, subjectById),
    };

    return LayoutBuilder(
      builder: (context, outer) {
        final isCompact = outer.maxWidth < 720;
        return Container(
          color: LifeOsTokens.bgPrimary,
          child: Stack(
            children: [
              // Interactive Canvas
              Positioned.fill(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final size = Size(
                      constraints.maxWidth,
                      constraints.maxHeight,
                    );
                    return Listener(
                      onPointerSignal: (event) {
                        if (event is PointerScrollEvent) {
                          final factor = event.scrollDelta.dy > 0 ? 0.9 : 1.1;
                          setState(() {
                            _zoom = (_zoom * factor).clamp(0.35, 2.5);
                          });
                        }
                      },
                      child: MouseRegion(
                        onHover: isCompact
                            ? null
                            : (e) {
                                final hit = _hitTest(
                                  e.localPosition,
                                  size,
                                  visibleNotes,
                                );
                                if (hit != _hoveredId) {
                                  setState(() => _hoveredId = hit);
                                }
                              },
                        onExit: (_) {
                          if (_hoveredId != null) {
                            setState(() => _hoveredId = null);
                          }
                        },
                        child: GestureDetector(
                          onPanStart: (d) {
                            final hit = _hitTest(
                              d.localPosition,
                              size,
                              visibleNotes,
                            );
                            setState(() => _draggedId = hit);
                          },
                          onPanUpdate: (d) {
                            setState(() {
                              if (_draggedId != null) {
                                _positions[_draggedId!] =
                                    _toWorld(d.localPosition, size);
                                _layoutVersion++;
                              } else {
                                _pan += d.delta;
                              }
                            });
                          },
                          onPanEnd: (_) => setState(() => _draggedId = null),
                          onTapUp: (d) {
                            final hit = _hitTest(
                              d.localPosition,
                              size,
                              visibleNotes,
                            );
                            setState(() {
                              _selectedId = hit;
                              if (hit == null) _localOnly = false;
                            });
                          },
                          child: CustomPaint(
                            painter: _GraphPainter(
                              notes: visibleNotes,
                              links: visibleLinks,
                              positions: _positions,
                              degrees: fullDegrees,
                              colors: colors,
                              focusId: focusId,
                              selectedId: _selectedId,
                              pan: _pan,
                              zoom: _zoom,
                              layoutVersion: _layoutVersion,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),

              // Top-left collapsible Filter & Search Bar
              Positioned(
                top: 12,
                left: 12,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _FloatingPill(
                          child: InkWell(
                            onTap: () =>
                                setState(() => _showFilters = !_showFilters),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  LifeOsIcons.filter,
                                  size: 13,
                                  color: LifeOsTokens.highlightCyan,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '${visibleNotes.length} notes · ${visibleLinks.length} links',
                                  style: LifeOsTokens.caption(
                                    color:
                                        Theme.of(context).colorScheme.onSurface,
                                    size: 11,
                                    weight: LifeOsTokens.weightMedium,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Icon(
                                  _showFilters
                                      ? LifeOsIcons.chevronUp
                                      : LifeOsIcons.chevronDown,
                                  size: 12,
                                  color: surfaces.textMuted,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (_showFilters) ...[
                      const SizedBox(height: 8),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: isCompact ? outer.maxWidth - 24 : 260,
                        ),
                        child: _FloatingPill(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SearchField(
                                controller: _searchCtrl,
                                hintText: 'Filter notes or #tags...',
                                onChanged: (v) => setState(() => _search = v),
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 5,
                                runSpacing: 5,
                                children: [
                                  LifeOsFilterChip(
                                    label: 'All',
                                    selected: _typeFilter == null,
                                    onSelected: (_) =>
                                        setState(() => _typeFilter = null),
                                  ),
                                  for (final t in AcademicNoteType.values)
                                    LifeOsFilterChip(
                                      label: t.label,
                                      selected: _typeFilter == t,
                                      onSelected: (_) => setState(
                                        () => _typeFilter =
                                            _typeFilter == t ? null : t,
                                      ),
                                    ),
                                ],
                              ),
                              if (studySubjects.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                DropdownButtonHideUnderline(
                                  child: DropdownButton<String?>(
                                    value: _subjectFilter,
                                    isExpanded: true,
                                    isDense: true,
                                    hint: Text(
                                      'All subjects',
                                      style: LifeOsTokens.caption(
                                        color: surfaces.textMuted,
                                        size: 11.2,
                                      ),
                                    ),
                                    style: LifeOsTokens.caption(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurface,
                                      size: 11.2,
                                    ),
                                    items: [
                                      const DropdownMenuItem<String?>(
                                        value: null,
                                        child: Text('All subjects'),
                                      ),
                                      for (final s in studySubjects)
                                        DropdownMenuItem<String?>(
                                          value: s.id,
                                          child: Text(s.name),
                                        ),
                                    ],
                                    onChanged: (v) =>
                                        setState(() => _subjectFilter = v),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Text(
                                    'Color by',
                                    style: LifeOsTokens.caption(
                                      color: surfaces.textMuted,
                                      size: 10.8,
                                    ),
                                  ),
                                  const Spacer(),
                                  for (final mode in _GraphColorMode.values)
                                    Padding(
                                      padding: const EdgeInsets.only(left: 4),
                                      child: InkWell(
                                        onTap: () =>
                                            setState(() => _colorMode = mode),
                                        borderRadius: BorderRadius.circular(4),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: _colorMode == mode
                                                ? LifeOsTokens.primary
                                                    .withValues(alpha: 0.22)
                                                : Colors.transparent,
                                            borderRadius:
                                                BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            mode == _GraphColorMode.noteType
                                                ? 'Type'
                                                : 'Subject',
                                            style: LifeOsTokens.caption(
                                              color: _colorMode == mode
                                                  ? LifeOsTokens.highlightCyan
                                                  : surfaces.textMuted,
                                              size: 10.5,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              _GraphToggle(
                                label: 'Hide orphans',
                                value: _hideOrphans,
                                onChanged: (v) =>
                                    setState(() => _hideOrphans = v),
                              ),
                              if (_selectedId != null)
                                _GraphToggle(
                                  label: 'Local graph only',
                                  value: _localOnly,
                                  onChanged: (v) =>
                                      setState(() => _localOnly = v),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              // Top-right Zoom & Layout Controls
              Positioned(
                top: 12,
                right: 12,
                child: _FloatingPill(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      LifeOsIconButton(
                        icon: LifeOsIcons.chevronLeft,
                        tooltip: 'Zoom out',
                        size: 26,
                        iconSize: 13,
                        onPressed: () => setState(
                          () => _zoom = (_zoom - 0.15).clamp(0.35, 2.5),
                        ),
                      ),
                      Text(
                        '${(_zoom * 100).round()}%',
                        style: LifeOsTokens.caption(
                          color: surfaces.textMuted,
                          size: 10.5,
                        ),
                      ),
                      LifeOsIconButton(
                        icon: LifeOsIcons.chevronRight,
                        tooltip: 'Zoom in',
                        size: 26,
                        iconSize: 13,
                        onPressed: () => setState(
                          () => _zoom = (_zoom + 0.15).clamp(0.35, 2.5),
                        ),
                      ),
                      LifeOsIconButton(
                        icon: LifeOsIcons.refresh,
                        tooltip: 'Re-center & reset layout',
                        size: 26,
                        iconSize: 13,
                        onPressed: () => setState(() {
                          _pan = Offset.zero;
                          _zoom = 1.0;
                          _ensureLayout(visibleNotes, visibleLinks, force: true);
                        }),
                      ),
                    ],
                  ),
                ),
              ),

              // Selected Note Floating Card
              if (selectedNote != null)
                Positioned(
                  bottom: 14,
                  left: 14,
                  right: 14,
                  child: Align(
                    alignment: Alignment.bottomLeft,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: _FloatingPill(
                        padding: const EdgeInsets.all(14),
                        borderColor: _nodeColor(selectedNote, subjectById)
                            .withValues(alpha: 0.45),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color:
                                        _nodeColor(selectedNote, subjectById),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 9),
                                Expanded(
                                  child: Text(
                                    selectedNote.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style:
                                        Theme.of(context).textTheme.titleSmall,
                                  ),
                                ),
                                LifeOsIconButton(
                                  icon: LifeOsIcons.close,
                                  tooltip: 'Clear selection',
                                  size: 24,
                                  iconSize: 12,
                                  color: surfaces.textMuted,
                                  onPressed: () => setState(() {
                                    _selectedId = null;
                                    _localOnly = false;
                                  }),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${selectedNote.noteType.label}'
                              '${selectedNote.subjectId != null && subjectById.containsKey(selectedNote.subjectId!) ? ' · ${subjectById[selectedNote.subjectId!]!.name}' : ''}'
                              ' · ${inDegrees[selectedNote.id] ?? 0} in / ${outDegrees[selectedNote.id] ?? 0} out',
                              style: LifeOsTokens.caption(
                                color: surfaces.textMuted,
                                size: 10.8,
                              ),
                            ),
                            if (selectedNote.content.trim().isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                ZettelParser.extractSnippet(
                                  selectedNote.content,
                                  '',
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: LifeOsTokens.caption(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                  size: 11.2,
                                ),
                              ),
                            ],
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                if (selectedNote.tags.isNotEmpty)
                                  Expanded(
                                    child: Text(
                                      selectedNote.tags
                                          .take(3)
                                          .map((t) => '#$t')
                                          .join(' '),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: LifeOsTokens.caption(
                                        color: LifeOsTokens.secondary,
                                        size: 10.6,
                                      ),
                                    ),
                                  )
                                else
                                  const Spacer(),
                                SecondaryButton(
                                  height: 30,
                                  onPressed: () => setState(
                                    () => _localOnly = !_localOnly,
                                  ),
                                  child: Text(
                                    _localOnly ? 'Full graph' : 'Local',
                                    style: const TextStyle(fontSize: 11.5),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                PrimaryButton(
                                  height: 30,
                                  color: _nodeColor(selectedNote, subjectById),
                                  foregroundColor: LifeOsTokens.bgPrimary,
                                  onPressed: () =>
                                      widget.onOpenNote(selectedNote.id),
                                  child: const Text(
                                    'Open note',
                                    style: TextStyle(fontSize: 11.5),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _FloatingPill extends StatelessWidget {
  const _FloatingPill({
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    this.borderColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: LifeOsTokens.surface.withValues(alpha: 0.90),
        borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusMd),
        border: Border.all(color: borderColor ?? surfaces.subtleBorder),
        boxShadow: LifeOsTokens.shadowSm,
      ),
      child: child,
    );
  }
}

class _GraphToggle extends StatelessWidget {
  const _GraphToggle({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(4),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            Icon(
              value ? LifeOsIcons.completed : LifeOsIcons.circle,
              size: 13,
              color: value
                  ? LifeOsTokens.highlightCyan
                  : LifeOsSurfaceColors.of(context).textMuted,
            ),
            const SizedBox(width: 7),
            Text(
              label,
              style: LifeOsTokens.caption(
                color: value
                    ? Theme.of(context).colorScheme.onSurface
                    : Theme.of(context).colorScheme.onSurfaceVariant,
                size: 11.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GraphPainter extends CustomPainter {
  const _GraphPainter({
    required this.notes,
    required this.links,
    required this.positions,
    required this.degrees,
    required this.colors,
    required this.focusId,
    required this.selectedId,
    required this.pan,
    required this.zoom,
    required this.layoutVersion,
  });

  final List<AcademicNote> notes;
  final List<AcademicNoteLink> links;
  final Map<String, Offset> positions;
  final Map<String, int> degrees;
  final Map<String, Color> colors;
  final String? focusId;
  final String? selectedId;
  final Offset pan;
  final double zoom;
  final int layoutVersion;

  Offset _toScreen(Offset world, Size size) =>
      Offset(size.width / 2, size.height / 2) + pan + world * zoom;

  @override
  void paint(Canvas canvas, Size size) {
    final connected = <String>{};
    if (focusId != null) {
      connected.add(focusId!);
      for (final l in links) {
        if (l.sourceNoteId == focusId) connected.add(l.targetNoteId);
        if (l.targetNoteId == focusId) connected.add(l.sourceNoteId);
      }
    }

    // Subtle radial ambient glow
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          radius: 0.72,
          colors: [
            LifeOsTokens.primary.withValues(alpha: 0.055),
            Colors.transparent,
          ],
        ).createShader(Offset.zero & size),
    );

    // Draw edges
    for (final l in links) {
      final p1 = positions[l.sourceNoteId];
      final p2 = positions[l.targetNoteId];
      if (p1 == null || p2 == null) continue;
      final highlighted = focusId != null &&
          (l.sourceNoteId == focusId || l.targetNoteId == focusId);
      canvas.drawLine(
        _toScreen(p1, size),
        _toScreen(p2, size),
        Paint()
          ..color = highlighted
              ? LifeOsTokens.highlightCyan.withValues(alpha: 0.78)
              : Colors.white.withValues(alpha: focusId != null ? 0.05 : 0.14)
          ..strokeWidth = highlighted ? 1.8 : 0.9,
      );
    }

    // Draw nodes & smart labels
    final showAllLabels = zoom >= 0.62 || notes.length <= 24;
    for (final n in notes) {
      final world = positions[n.id];
      if (world == null) continue;
      final s = _toScreen(world, size);
      final deg = degrees[n.id] ?? 0;
      final r = (6.0 + math.min(10.0, deg * 1.8)) * zoom.clamp(0.7, 1.25);
      final dimmed = focusId != null && !connected.contains(n.id);
      final isFocus = n.id == focusId || n.id == selectedId;
      final color = colors[n.id] ?? n.noteType.color;

      if (isFocus) {
        canvas.drawCircle(
          s,
          r + 7,
          Paint()..color = color.withValues(alpha: 0.22),
        );
      }

      canvas.drawCircle(
        s,
        r,
        Paint()..color = color.withValues(alpha: dimmed ? 0.18 : 0.92),
      );
      canvas.drawCircle(
        s,
        r,
        Paint()
          ..color = Colors.white.withValues(alpha: dimmed ? 0.06 : 0.28)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.9,
      );

      if (showAllLabels || isFocus || deg >= 3) {
        final label =
            n.title.length > 24 ? '${n.title.substring(0, 24)}…' : n.title;
        final tp = TextPainter(
          text: TextSpan(
            text: label,
            style: TextStyle(
              color: Colors.white.withValues(
                alpha: dimmed ? 0.20 : (isFocus ? 0.96 : 0.78),
              ),
              fontSize: isFocus ? 11.4 : 10.6,
              fontWeight: isFocus ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(s.dx - tp.width / 2, s.dy + r + 5));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _GraphPainter old) {
    return old.layoutVersion != layoutVersion ||
        old.notes.length != notes.length ||
        old.links.length != links.length ||
        old.focusId != focusId ||
        old.selectedId != selectedId ||
        old.pan != pan ||
        old.zoom != zoom ||
        old.colors != colors;
  }
}
