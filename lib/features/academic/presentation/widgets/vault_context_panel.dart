import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/lifeos_widgets.dart';
import '../../../projects/domain/project_item.dart';
import '../../../study_center/domain/study_models.dart';
import '../../domain/academic_note_models.dart';
import '../../domain/zettel_parser.dart';

/// Optional Context Panel showing Outline, Backlinks, Outgoing Links,
/// Related Notes, Unlinked Mentions, Tags, Linked Subject/Projects & Metadata.
///
/// Reused both as a resizable desktop side panel and inside a mobile bottom sheet.
class VaultContextPanel extends StatefulWidget {
  const VaultContextPanel({
    super.key,
    required this.activeNote,
    required this.liveBody,
    required this.allNotes,
    required this.links,
    required this.studySubjects,
    required this.projects,
    required this.onOpenNote,
    required this.onOpenOrCreateWikiLink,
    required this.onConvertUnlinkedMention,
    required this.onTapTag,
    required this.onFocusInStudyCenter,
    this.onClose,
    this.scrollController,
  });

  final AcademicNote activeNote;
  final String liveBody;
  final List<AcademicNote> allNotes;
  final List<AcademicNoteLink> links;
  final List<StudySubjectItem> studySubjects;
  final List<ProjectItem> projects;
  final ValueChanged<String> onOpenNote;
  final ValueChanged<String> onOpenOrCreateWikiLink;
  final void Function(AcademicNote sourceNote, String targetTitle)
      onConvertUnlinkedMention;
  final ValueChanged<String> onTapTag;
  final VoidCallback onFocusInStudyCenter;
  final VoidCallback? onClose;
  final ScrollController? scrollController;

  @override
  State<VaultContextPanel> createState() => _VaultContextPanelState();
}

class _VaultContextPanelState extends State<VaultContextPanel> {
  final Set<String> _collapsed = <String>{'meta'};

  void _toggle(String key) {
    setState(() {
      if (!_collapsed.remove(key)) _collapsed.add(key);
    });
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final note = widget.activeNote;
    final headings = ZettelParser.extractHeadings(widget.liveBody);
    final outgoingMatches = ZettelParser.extractWikiLinks(widget.liveBody);

    final backlinkIds = widget.links
        .where((l) => l.targetNoteId == note.id)
        .map((l) => l.sourceNoteId)
        .toSet();
    final backlinks = widget.allNotes
        .where((n) => backlinkIds.contains(n.id))
        .toList(growable: false);

    final unlinkedMentions = widget.allNotes
        .where(
          (n) =>
              n.id != note.id &&
              !backlinkIds.contains(n.id) &&
              note.title.trim().length >= 3 &&
              n.content.toLowerCase().contains(note.title.trim().toLowerCase()),
        )
        .toList(growable: false);

    final relatedNotes = ZettelParser.computeRelatedNotes(
      target: note,
      allNotes: widget.allNotes,
      links: widget.links,
      limit: 5,
    );

    final resolvedKeys = <String>{
      for (final n in widget.allNotes) ...[
        n.title.toLowerCase(),
        if (n.zettelId != null) n.zettelId!.toLowerCase(),
      ],
    };

    final subject = note.subjectId != null
        ? widget.studySubjects
            .where((s) => s.id == note.subjectId)
            .firstOrNull
        : null;

    // Match projects strictly from real data (linked goal or matching name/tag).
    final matchedProjects = widget.projects.where((p) {
      if (subject?.goalId != null && p.goalId == subject!.goalId) return true;
      final pName = p.name.toLowerCase();
      if (subject != null && pName.contains(subject.name.toLowerCase())) {
        return true;
      }
      return note.tags.any((t) => t.length >= 3 && pName.contains(t));
    }).take(4).toList(growable: false);

    final wordCount = ZettelParser.countWords(widget.liveBody);
    final readingMins = ZettelParser.estimateReadingMinutes(widget.liveBody);
    final dateFmt = DateFormat('MMM d, y · HH:mm');

    return Container(
      color: surfaces.sidebarBackground.withValues(alpha: 0.42),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 8, 8),
            child: Row(
              children: [
                Text(
                  'CONTEXT',
                  style: LifeOsTokens.sectionOverline(
                    color: surfaces.textMuted,
                    size: 10.5,
                  ),
                ),
                const Spacer(),
                if (widget.onClose != null)
                  LifeOsIconButton(
                    icon: LifeOsIcons.close,
                    tooltip: 'Close context panel',
                    size: 26,
                    iconSize: 13.5,
                    color: surfaces.textMuted,
                    onPressed: widget.onClose,
                  ),
              ],
            ),
          ),
          Divider(height: 1, color: surfaces.subtleBorder),
          Expanded(
            child: ListView(
              controller: widget.scrollController,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              children: [
                // 1. Outline
                _SectionHeader(
                  title: 'Outline',
                  count: headings.length,
                  accent: LifeOsTokens.highlightCyan,
                  collapsed: _collapsed.contains('outline'),
                  onToggle: () => _toggle('outline'),
                ),
                if (!_collapsed.contains('outline')) ...[
                  if (headings.isEmpty)
                    const _MutedLine('Add # headings to build an outline.')
                  else
                    for (final h in headings)
                      Padding(
                        padding: EdgeInsetsDirectional.fromSTEB(
                          (h.level - 1) * 10.0,
                          2.5,
                          0,
                          2.5,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'H${h.level}',
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 9.5,
                                color: surfaces.textMuted,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                h.text,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: LifeOsTokens.caption(
                                  color: h.level <= 2
                                      ? Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant
                                      : surfaces.textMuted,
                                  size: 11.4,
                                  weight: h.level == 1
                                      ? LifeOsTokens.weightMedium
                                      : LifeOsTokens.weightRegular,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  const SizedBox(height: 14),
                ],

                // 2. Backlinks
                _SectionHeader(
                  title: 'Backlinks',
                  count: backlinks.length,
                  accent: LifeOsTokens.highlightCyan,
                  collapsed: _collapsed.contains('backlinks'),
                  onToggle: () => _toggle('backlinks'),
                ),
                if (!_collapsed.contains('backlinks')) ...[
                  if (backlinks.isEmpty)
                    const _MutedLine('No notes link here yet.')
                  else
                    for (final b in backlinks)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 7),
                        child: InkWell(
                          onTap: () => widget.onOpenNote(b.id),
                          borderRadius:
                              LifeOsTokens.borderRadius(LifeOsTokens.radiusXs),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 5,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 5.5,
                                      height: 5.5,
                                      decoration: BoxDecoration(
                                        color: b.noteType.color,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        b.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: LifeOsTokens.caption(
                                          color: LifeOsTokens.highlightCyan,
                                          size: 11.6,
                                          weight: LifeOsTokens.weightMedium,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2.5),
                                Text(
                                  ZettelParser.extractSnippet(
                                    b.content,
                                    note.title,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: LifeOsTokens.caption(
                                    color: surfaces.textMuted,
                                    size: 10.6,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  const SizedBox(height: 14),
                ],

                // 3. Related Notes
                _SectionHeader(
                  title: 'Related Notes',
                  count: relatedNotes.length,
                  accent: LifeOsTokens.secondary,
                  collapsed: _collapsed.contains('related'),
                  onToggle: () => _toggle('related'),
                ),
                if (!_collapsed.contains('related')) ...[
                  if (relatedNotes.isEmpty)
                    const _MutedLine('Share tags or subjects to discover links.')
                  else
                    for (final r in relatedNotes)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 5),
                        child: InkWell(
                          onTap: () => widget.onOpenNote(r.note.id),
                          borderRadius:
                              LifeOsTokens.borderRadius(LifeOsTokens.radiusXs),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 4,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  r.note.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: LifeOsTokens.caption(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                    size: 11.5,
                                    weight: LifeOsTokens.weightMedium,
                                  ),
                                ),
                                Text(
                                  r.reasons.join(' · '),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: LifeOsTokens.caption(
                                    color: surfaces.textMuted,
                                    size: 10.2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  const SizedBox(height: 14),
                ],

                // 4. Outgoing Links
                _SectionHeader(
                  title: 'Outgoing',
                  count: outgoingMatches.length,
                  accent: LifeOsTokens.secondary,
                  collapsed: _collapsed.contains('outgoing'),
                  onToggle: () => _toggle('outgoing'),
                ),
                if (!_collapsed.contains('outgoing')) ...[
                  if (outgoingMatches.isEmpty)
                    const _MutedLine('Type [[ to link concepts.')
                  else
                    for (final m in outgoingMatches)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: InkWell(
                          onTap: () => widget.onOpenOrCreateWikiLink(m.target),
                          child: Row(
                            children: [
                              Icon(
                                resolvedKeys.contains(m.target.toLowerCase())
                                    ? LifeOsIcons.link
                                    : LifeOsIcons.add,
                                size: 11.5,
                                color: resolvedKeys
                                        .contains(m.target.toLowerCase())
                                    ? LifeOsTokens.highlightCyan
                                    : LifeOsTokens.secondary,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  m.display,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: LifeOsTokens.caption(
                                    color: resolvedKeys
                                            .contains(m.target.toLowerCase())
                                        ? Theme.of(context)
                                            .colorScheme
                                            .onSurfaceVariant
                                        : LifeOsTokens.secondary,
                                    size: 11.3,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  const SizedBox(height: 14),
                ],

                // 5. Unlinked Mentions
                if (unlinkedMentions.isNotEmpty) ...[
                  _SectionHeader(
                    title: 'Unlinked Mentions',
                    count: unlinkedMentions.length,
                    accent: LifeOsTokens.warning,
                    collapsed: _collapsed.contains('unlinked'),
                    onToggle: () => _toggle('unlinked'),
                  ),
                  if (!_collapsed.contains('unlinked')) ...[
                    for (final u in unlinkedMentions)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 5),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                u.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: LifeOsTokens.caption(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                  size: 11.3,
                                ),
                              ),
                            ),
                            GhostButton(
                              color: LifeOsTokens.warning,
                              onPressed: () =>
                                  widget.onConvertUnlinkedMention(u, note.title),
                              child: const Text('Link'),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 14),
                  ],
                ],

                // 6. Tags
                if (note.tags.isNotEmpty) ...[
                  _SectionHeader(
                    title: 'Tags',
                    count: note.tags.length,
                    accent: LifeOsTokens.secondary,
                    collapsed: _collapsed.contains('tags'),
                    onToggle: () => _toggle('tags'),
                  ),
                  if (!_collapsed.contains('tags')) ...[
                    Wrap(
                      spacing: 5,
                      runSpacing: 5,
                      children: [
                        for (final t in note.tags)
                          InkWell(
                            onTap: () => widget.onTapTag(t),
                            borderRadius: BorderRadius.circular(4),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2.5,
                              ),
                              decoration: BoxDecoration(
                                color: LifeOsTokens.secondary
                                    .withValues(alpha: 0.13),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                '#$t',
                                style: LifeOsTokens.caption(
                                  color: LifeOsTokens.secondary,
                                  size: 10.6,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                  ],
                ],

                // 7. Linked Subject & Projects
                _SectionHeader(
                  title: 'Subject & Projects',
                  accent: LifeOsTokens.highlightCyan,
                  collapsed: _collapsed.contains('links'),
                  onToggle: () => _toggle('links'),
                ),
                if (!_collapsed.contains('links')) ...[
                  if (subject != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: InkWell(
                        onTap: widget.onFocusInStudyCenter,
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: parseHexColor(subject.colorHex)
                                .withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                resolveSubjectIcon(subject.iconName),
                                size: 13,
                                color: parseHexColor(subject.colorHex),
                              ),
                              const SizedBox(width: 7),
                              Expanded(
                                child: Text(
                                  subject.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: LifeOsTokens.caption(
                                    color:
                                        Theme.of(context).colorScheme.onSurface,
                                    size: 11.4,
                                    weight: LifeOsTokens.weightMedium,
                                  ),
                                ),
                              ),
                              Icon(
                                LifeOsIcons.externalLink,
                                size: 11,
                                color: surfaces.textMuted,
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  else
                    const _MutedLine('Unassigned — select a subject above.'),
                  for (final p in matchedProjects)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(
                        children: [
                          Icon(
                            LifeOsIcons.projects,
                            size: 12,
                            color: surfaces.textMuted,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              p.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: LifeOsTokens.caption(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                                size: 11.2,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 14),
                ],

                // 8. Metadata
                _SectionHeader(
                  title: 'Metadata',
                  accent: surfaces.textMuted,
                  collapsed: _collapsed.contains('meta'),
                  onToggle: () => _toggle('meta'),
                ),
                if (!_collapsed.contains('meta')) ...[
                  _MetaRow('Type', note.noteType.label),
                  if (note.zettelId != null && note.zettelId!.isNotEmpty)
                    _MetaRow('Zettel ID', note.zettelId!, mono: true),
                  if (note.sourceRef != null && note.sourceRef!.isNotEmpty)
                    _MetaRow('Source', note.sourceRef!),
                  _MetaRow('Words', '$wordCount (~${readingMins}m read)'),
                  _MetaRow('Characters', '${widget.liveBody.length}'),
                  _MetaRow('Created', dateFmt.format(note.createdAt.toLocal())),
                  _MetaRow('Modified', dateFmt.format(note.updatedAt.toLocal())),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.accent,
    required this.collapsed,
    required this.onToggle,
    this.count,
  });

  final String title;
  final Color accent;
  final bool collapsed;
  final VoidCallback onToggle;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    return InkWell(
      onTap: onToggle,
      borderRadius: BorderRadius.circular(4),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Icon(
              collapsed ? LifeOsIcons.chevronRight : LifeOsIcons.chevronDown,
              size: 11.5,
              color: surfaces.textMuted,
            ),
            const SizedBox(width: 4),
            Text(
              title.toUpperCase(),
              style: LifeOsTokens.sectionOverline(
                color: accent,
                size: 9.8,
              ),
            ),
            if (count != null) ...[
              const SizedBox(width: 5),
              Text(
                '($count)',
                style: LifeOsTokens.caption(
                  color: surfaces.textMuted,
                  size: 9.8,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MutedLine extends StatelessWidget {
  const _MutedLine(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Text(
        text,
        style: LifeOsTokens.caption(
          color: LifeOsSurfaceColors.of(context).textMuted,
          size: 11,
        ),
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow(this.label, this.value, {this.mono = false});

  final String label;
  final String value;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 72,
            child: Text(
              label,
              style: LifeOsTokens.caption(
                color: surfaces.textMuted,
                size: 10.6,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: mono
                  ? TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 10.5,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    )
                  : LifeOsTokens.caption(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      size: 10.8,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
