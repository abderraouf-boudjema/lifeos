import 'dart:math' as math;

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/services/core_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/id_generator.dart';
import '../../../core/widgets/lifeos_widgets.dart';
import '../../academic/data/academic_notes_repository.dart';
import '../../academic/data/academic_repository.dart';
import '../data/learning_engine.dart';
import '../domain/learning_models.dart';

class _StarNode {
  const _StarNode({
    required this.id,
    required this.kind,
    required this.label,
    required this.subtitle,
    required this.brightness,
    required this.color,
    required this.position,
  });

  final String id;
  final String kind; // 'topic', 'note', 'resource'
  final String label;
  final String subtitle;
  final double brightness;
  final Color color;
  final Offset position;
}

class _StarEdge {
  const _StarEdge({
    required this.from,
    required this.to,
    required this.label,
  });

  final Offset from;
  final Offset to;
  final String label;
}

/// Interactive Cosmic Knowledge Constellation.
/// Renders concepts as stars and relationships as edges using CustomPainter
/// inside InteractiveViewer for smooth zoom/pan on modest hardware.
class ConstellationView extends ConsumerStatefulWidget {
  const ConstellationView({super.key});

  @override
  ConsumerState<ConstellationView> createState() => _ConstellationViewState();
}

class _ConstellationViewState extends ConsumerState<ConstellationView> {
  final _searchCtrl = TextEditingController();
  String _kindFilter = 'all';
  _StarNode? _selected;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _addRelation(List<_StarNode> nodes) async {
    if (nodes.length < 2) return;
    _StarNode source = _selected ?? nodes.first;
    _StarNode target = nodes.firstWhere(
      (n) => n.id != source.id,
      orElse: () => nodes.last,
    );
    String relationType = 'related';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Connect Concepts in Constellation'),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: '${source.kind}:${source.id}',
                  decoration: const InputDecoration(labelText: 'From Star'),
                  items: [
                    for (final n in nodes)
                      DropdownMenuItem(
                        value: '${n.kind}:${n.id}',
                        child: Text('[${n.kind}] ${n.label}'),
                      ),
                  ],
                  onChanged: (v) {
                    if (v == null) return;
                    final found = nodes.firstWhere(
                      (n) => '${n.kind}:${n.id}' == v,
                    );
                    setS(() => source = found);
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: relationType,
                  decoration: const InputDecoration(labelText: 'Relation'),
                  items: const [
                    DropdownMenuItem(value: 'related', child: Text('Related')),
                    DropdownMenuItem(
                      value: 'prerequisite',
                      child: Text('Prerequisite'),
                    ),
                    DropdownMenuItem(
                      value: 'supports',
                      child: Text('Supports'),
                    ),
                    DropdownMenuItem(
                      value: 'applied_in',
                      child: Text('Applied In'),
                    ),
                  ],
                  onChanged: (v) => setS(() => relationType = v ?? 'related'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: '${target.kind}:${target.id}',
                  decoration: const InputDecoration(labelText: 'To Star'),
                  items: [
                    for (final n in nodes)
                      DropdownMenuItem(
                        value: '${n.kind}:${n.id}',
                        child: Text('[${n.kind}] ${n.label}'),
                      ),
                  ],
                  onChanged: (v) {
                    if (v == null) return;
                    final found = nodes.firstWhere(
                      (n) => '${n.kind}:${n.id}' == v,
                    );
                    setS(() => target = found);
                  },
                ),
              ],
            ),
          ),
          actions: [
            GhostButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            PrimaryButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Connect'),
            ),
          ],
        ),
      ),
    );

    if (ok == true && source.id != target.id) {
      final db = ref.read(appDatabaseProvider);
      final now = ref.read(clockProvider).nowUtc();
      await db.into(db.knowledgeRelations).insert(
            KnowledgeRelationsCompanion.insert(
              id: const UuidV4Generator().nextId(),
              sourceType: source.kind,
              sourceId: source.id,
              targetType: target.kind,
              targetId: target.id,
              relationType: Value(relationType),
              createdAt: now,
              updatedAt: now,
            ),
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final topics = ref.watch(studyTopicsStreamProvider).value ?? const [];
    final notes = ref.watch(academicNotesStreamProvider).value ?? const [];
    final resources =
        ref.watch(academicResourcesProvider).value ?? const [];
    final relations =
        ref.watch(knowledgeRelationsStreamProvider).value ?? const [];
    final noteLinks =
        ref.watch(academicNoteLinksStreamProvider).value ?? const [];

    final query = _searchCtrl.text.trim().toLowerCase();
    final rawNodes = <_StarNode>[];

    // Deterministic golden-angle cosmic layout.
    var idx = 0;
    Offset nextPos(int i, int total) {
      const cx = 420.0;
      const cy = 260.0;
      final angle = i * 2.3999632; // golden angle
      final radius = 45.0 + math.sqrt(i + 1) * 48.0;
      return Offset(cx + math.cos(angle) * radius, cy + math.sin(angle) * radius * 0.72);
    }

    final totalCount = topics.length + notes.length + resources.length;

    if (_kindFilter == 'all' || _kindFilter == 'topic') {
      for (final t in topics) {
        final state = TopicMasteryState.fromDb(t.masteryState);
        rawNodes.add(
          _StarNode(
            id: t.id,
            kind: 'topic',
            label: t.title,
            subtitle: 'Topic · ${state.label} (${t.exercisesSolved} exercises)',
            brightness: state.visualBrightness,
            color: LifeOsTokens.highlightCyan,
            position: nextPos(idx++, totalCount),
          ),
        );
      }
    }

    if (_kindFilter == 'all' || _kindFilter == 'note') {
      for (final n in notes) {
        rawNodes.add(
          _StarNode(
            id: n.id,
            kind: 'note',
            label: n.title,
            subtitle: 'Note · ${n.noteType.label}',
            brightness: 0.7,
            color: LifeOsTokens.secondary,
            position: nextPos(idx++, totalCount),
          ),
        );
      }
    }

    if (_kindFilter == 'all' || _kindFilter == 'resource') {
      for (final r in resources) {
        rawNodes.add(
          _StarNode(
            id: r.id,
            kind: 'resource',
            label: r.title,
            subtitle: 'Library · ${r.status.name}',
            brightness: r.status.name == 'completed' ? 0.95 : 0.45,
            color: LifeOsTokens.warning,
            position: nextPos(idx++, totalCount),
          ),
        );
      }
    }

    final nodes = rawNodes
        .where(
          (n) =>
              query.isEmpty ||
              n.label.toLowerCase().contains(query) ||
              n.subtitle.toLowerCase().contains(query),
        )
        .toList();
    final nodeByKey = {for (final n in nodes) '${n.kind}:${n.id}': n};
    final noteById = {for (final n in nodes.where((e) => e.kind == 'note')) n.id: n};

    final edges = <_StarEdge>[];
    for (final rel in relations) {
      final a = nodeByKey['${rel.sourceType}:${rel.sourceId}'];
      final b = nodeByKey['${rel.targetType}:${rel.targetId}'];
      if (a != null && b != null) {
        edges.add(_StarEdge(from: a.position, to: b.position, label: rel.relationType));
      }
    }
    for (final link in noteLinks) {
      final a = noteById[link.sourceNoteId];
      final b = noteById[link.targetNoteId];
      if (a != null && b != null) {
        edges.add(_StarEdge(from: a.position, to: b.position, label: 'wikilink'));
      }
    }

    return Padding(
      padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 260,
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    prefixIcon: Icon(LifeOsIcons.search, size: 16),
                    hintText: 'Filter stars in constellation...',
                    isDense: true,
                  ),
                ),
              ),
              for (final k in const ['all', 'topic', 'note', 'resource'])
                ChoiceChip(
                  label: Text(k.toUpperCase()),
                  selected: _kindFilter == k,
                  onSelected: (_) => setState(() => _kindFilter = k),
                ),
              SecondaryButton(
                onPressed: nodes.length >= 2 ? () => _addRelation(nodes) : null,
                icon: LifeOsIcons.link,
                child: const Text('Connect Concepts'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: LifeOsTokens.borderRadius(
                        LifeOsTokens.radiusLg,
                      ),
                      border: Border.all(color: surfaces.subtleBorder),
                      gradient: const RadialGradient(
                        center: Alignment.center,
                        radius: 1.1,
                        colors: [Color(0xFF0E1328), Color(0xFF070912)],
                      ),
                    ),
                    child: nodes.isEmpty
                        ? const EmptyState(
                            icon: LifeOsIcons.star,
                            title: 'Your Constellation awaits',
                            subtitle:
                                'Add Study Topics, Knowledge Notes, or Library Resources to see them as stars.',
                          )
                        : InteractiveViewer(
                            boundaryMargin: const EdgeInsets.all(200),
                            minScale: 0.4,
                            maxScale: 2.5,
                            child: SizedBox(
                              width: 860,
                              height: 540,
                              child: Stack(
                                children: [
                                  Positioned.fill(
                                    child: CustomPaint(
                                      painter: _ConstellationPainter(
                                        nodes: nodes,
                                        edges: edges,
                                        selectedId: _selected?.id,
                                      ),
                                    ),
                                  ),
                                  for (final node in nodes)
                                    Positioned(
                                      left: node.position.dx - 18,
                                      top: node.position.dy - 18,
                                      child: GestureDetector(
                                        onTap: () =>
                                            setState(() => _selected = node),
                                        child: Tooltip(
                                          message:
                                              '${node.label}\n${node.subtitle}',
                                          child: Container(
                                            width: 36,
                                            height: 36,
                                            color: Colors.transparent,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                  ),
                ),
                if (_selected != null) ...[
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 260,
                    child: ElevatedCard(
                      padding: const EdgeInsetsDirectional.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                LifeOsIcons.star,
                                size: 16,
                                color: _selected!.color,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  _selected!.kind.toUpperCase(),
                                  style: LifeOsTokens.sectionOverline(
                                    color: _selected!.color,
                                  ),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(LifeOsIcons.close, size: 16),
                                onPressed: () =>
                                    setState(() => _selected = null),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _selected!.label,
                            style: LifeOsTokens.heading3(
                              color: Theme.of(context).colorScheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _selected!.subtitle,
                            style: LifeOsTokens.bodySmall(
                              color: surfaces.textMuted,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Luminosity: ${(_selected!.brightness * 100).round()}%',
                            style: LifeOsTokens.caption(
                              color: surfaces.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ConstellationPainter extends CustomPainter {
  const _ConstellationPainter({
    required this.nodes,
    required this.edges,
    this.selectedId,
  });

  final List<_StarNode> nodes;
  final List<_StarEdge> edges;
  final String? selectedId;

  @override
  void paint(Canvas canvas, Size size) {
    final edgePaint = Paint()
      ..color = const Color(0x386E72EE)
      ..strokeWidth = 1.2;

    for (final e in edges) {
      canvas.drawLine(e.from, e.to, edgePaint);
    }

    final textPainter = TextPainter(textDirection: TextDirection.ltr);
    for (final n in nodes) {
      final isSel = n.id == selectedId;
      final r = (4.0 + n.brightness * 5.0) + (isSel ? 2.5 : 0);

      final halo = Paint()
        ..color = n.color.withValues(alpha: 0.16 * n.brightness);
      canvas.drawCircle(n.position, r * 2.1, halo);

      final core = Paint()
        ..color = n.color.withValues(alpha: 0.45 + 0.55 * n.brightness);
      canvas.drawCircle(n.position, r, core);

      textPainter.text = TextSpan(
        text: n.label.length > 20 ? '${n.label.substring(0, 19)}…' : n.label,
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.72),
          fontSize: 10.5,
        ),
      );
      textPainter.layout();
      textPainter.paint(
        canvas,
        Offset(n.position.dx - textPainter.width / 2, n.position.dy + r + 4),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ConstellationPainter oldDelegate) =>
      oldDelegate.nodes != nodes ||
      oldDelegate.edges != edges ||
      oldDelegate.selectedId != selectedId;
}
