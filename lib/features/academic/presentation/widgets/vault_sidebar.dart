import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/lifeos_widgets.dart';
import '../../../study_center/domain/study_models.dart';
import '../../domain/academic_note_models.dart';
import '../../domain/study_note_templates.dart';

/// Active navigation section inside the Obsidian-inspired Knowledge Workspace.
enum VaultNavSection {
  all('All Notes', LifeOsIcons.fileText),
  recent('Recent', LifeOsIcons.history),
  favorites('Favorites', LifeOsIcons.star),
  folders('Folders', LifeOsIcons.folder),
  tags('Tags', LifeOsIcons.tag),
  subjects('Subjects', LifeOsIcons.subject),
  templates('Templates', LifeOsIcons.layers),
  trash('Trash', LifeOsIcons.delete);

  const VaultNavSection(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// Calm, collapsible navigation sidebar for the Knowledge Workspace.
///
/// Adapts smoothly between a desktop vertical rail and a focused mobile browser.
class VaultSidebar extends StatefulWidget {
  const VaultSidebar({
    super.key,
    required this.section,
    required this.onSectionChanged,
    required this.allNotes,
    required this.trashedNotes,
    required this.studySubjects,
    required this.linkCounts,
    required this.activeNoteId,
    required this.searchQuery,
    required this.onSearchChanged,
    required this.searchController,
    required this.typeFilter,
    required this.onTypeFilterChanged,
    required this.tagFilter,
    required this.onTagFilterChanged,
    required this.subjectFilter,
    required this.onSubjectFilterChanged,
    required this.onOpenNote,
    required this.onCreateNote,
    required this.onCreateFromTemplate,
    required this.onOpenDailyNote,
    required this.onOpenQuickSwitcher,
    required this.onOpenGraphView,
    required this.onRestoreNote,
    required this.onPermanentlyDeleteNote,
    this.onCollapseSidebar,
    this.isMobile = false,
  });

  final VaultNavSection section;
  final ValueChanged<VaultNavSection> onSectionChanged;
  final List<AcademicNote> allNotes;
  final List<AcademicNote> trashedNotes;
  final List<StudySubjectItem> studySubjects;
  final Map<String, int> linkCounts;
  final String? activeNoteId;
  final String searchQuery;
  final ValueChanged<String> onSearchChanged;
  final TextEditingController searchController;
  final AcademicNoteType? typeFilter;
  final ValueChanged<AcademicNoteType?> onTypeFilterChanged;
  final String? tagFilter;
  final ValueChanged<String?> onTagFilterChanged;
  final String? subjectFilter;
  final ValueChanged<String?> onSubjectFilterChanged;
  final ValueChanged<String> onOpenNote;
  final void Function(AcademicNoteType type, {String? subjectId}) onCreateNote;
  final ValueChanged<StudyNoteTemplate> onCreateFromTemplate;
  final VoidCallback onOpenDailyNote;
  final VoidCallback onOpenQuickSwitcher;
  final VoidCallback onOpenGraphView;
  final ValueChanged<AcademicNote> onRestoreNote;
  final ValueChanged<AcademicNote> onPermanentlyDeleteNote;
  final VoidCallback? onCollapseSidebar;
  final bool isMobile;

  @override
  State<VaultSidebar> createState() => _VaultSidebarState();
}

class _VaultSidebarState extends State<VaultSidebar> {
  final Set<String> _collapsedFolders = <String>{};

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final subjectById = {for (final s in widget.studySubjects) s.id: s};
    final favoriteCount = widget.allNotes.where((n) => n.isPinned).length;

    // Count tags accurately across all non-deleted notes.
    final tagCounts = <String, int>{};
    for (final n in widget.allNotes) {
      for (final t in n.tags) {
        tagCounts[t] = (tagCounts[t] ?? 0) + 1;
      }
    }
    final sortedTags = tagCounts.keys.toList()
      ..sort((a, b) {
        final byCount = tagCounts[b]!.compareTo(tagCounts[a]!);
        return byCount != 0 ? byCount : a.compareTo(b);
      });

    // Count notes per subject.
    final subjectCounts = <String, int>{};
    for (final n in widget.allNotes) {
      if (n.subjectId != null && subjectById.containsKey(n.subjectId!)) {
        subjectCounts[n.subjectId!] = (subjectCounts[n.subjectId!] ?? 0) + 1;
      }
    }

    // Filtered note list for active search / type / tag / subject filters.
    final q = widget.searchQuery.trim().toLowerCase();
    final filtered = widget.allNotes.where((n) {
      if (widget.typeFilter != null && n.noteType != widget.typeFilter) {
        return false;
      }
      if (widget.tagFilter != null && !n.tags.contains(widget.tagFilter)) {
        return false;
      }
      if (widget.subjectFilter != null && n.subjectId != widget.subjectFilter) {
        return false;
      }
      if (q.isNotEmpty) {
        final hay =
            '${n.title} ${n.content} ${n.zettelId ?? ''} ${n.tags.join(' ')}'
                .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList(growable: false);

    return Container(
      color: surfaces.sidebarBackground.withValues(alpha: 0.55),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Search + New Note action header
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 10, 8),
            child: Row(
              children: [
                Expanded(
                  child: SearchField(
                    controller: widget.searchController,
                    hintText: 'Search notes...',
                    onChanged: widget.onSearchChanged,
                  ),
                ),
                const SizedBox(width: 6),
                _NewNoteButton(
                  onCreateNote: (t) => widget.onCreateNote(
                    t,
                    subjectId: widget.subjectFilter,
                  ),
                ),
                if (widget.onCollapseSidebar != null) ...[
                  const SizedBox(width: 2),
                  LifeOsIconButton(
                    icon: LifeOsIcons.panelClose,
                    tooltip: 'Collapse sidebar (Ctrl+B)',
                    size: 30,
                    iconSize: 15,
                    color: surfaces.textMuted,
                    onPressed: widget.onCollapseSidebar,
                  ),
                ],
              ],
            ),
          ),

          // Navigation pills (mobile) or vertical workspace menu (desktop)
          if (widget.isMobile)
            _buildMobileSectionBar(surfaces, favoriteCount)
          else
            _buildDesktopNavMenu(
              surfaces,
              favoriteCount: favoriteCount,
              tagCount: sortedTags.length,
              subjectCount: widget.studySubjects.length,
            ),

          Divider(height: 1, color: surfaces.subtleBorder),

          // Active filter banner when filtering by tag / subject / type
          if (widget.tagFilter != null ||
              widget.subjectFilter != null ||
              widget.typeFilter != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: LifeOsTokens.primary.withValues(alpha: 0.08),
                border: Border(
                  bottom: BorderSide(color: surfaces.subtleBorder),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 5,
                      runSpacing: 4,
                      children: [
                        if (widget.typeFilter != null)
                          _ActiveFilterTag(
                            label: widget.typeFilter!.label,
                            color: widget.typeFilter!.color,
                            onClear: () => widget.onTypeFilterChanged(null),
                          ),
                        if (widget.tagFilter != null)
                          _ActiveFilterTag(
                            label: '#${widget.tagFilter}',
                            color: LifeOsTokens.secondary,
                            onClear: () => widget.onTagFilterChanged(null),
                          ),
                        if (widget.subjectFilter != null)
                          _ActiveFilterTag(
                            label:
                                subjectById[widget.subjectFilter]?.name ??
                                    'Subject',
                            color: parseHexColor(
                              subjectById[widget.subjectFilter]?.colorHex ??
                                  '#4CC2E0',
                            ),
                            onClear: () => widget.onSubjectFilterChanged(null),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

          // Main scrollable list content for the active section
          Expanded(
            child: switch (widget.section) {
              VaultNavSection.templates => _buildTemplatesList(surfaces),
              VaultNavSection.trash => _buildTrashList(surfaces),
              VaultNavSection.tags =>
                _buildTagsBrowser(surfaces, sortedTags, tagCounts),
              VaultNavSection.subjects =>
                _buildSubjectsBrowser(surfaces, subjectCounts),
              VaultNavSection.favorites => _buildFlatList(
                  surfaces,
                  filtered.where((n) => n.isPinned).toList(growable: false),
                  subjectById,
                  emptyTitle: 'No favorites yet',
                  emptySubtitle: 'Star a note to keep it pinned here.',
                ),
              VaultNavSection.recent => _buildRecentList(
                  surfaces,
                  filtered,
                  subjectById,
                ),
              VaultNavSection.all => _buildFlatList(
                  surfaces,
                  filtered,
                  subjectById,
                  showTypeFilter: true,
                  emptyTitle: 'No notes found',
                  emptySubtitle: 'Create a note or adjust your filters.',
                ),
              VaultNavSection.folders => _buildFoldersTree(
                  surfaces,
                  filtered,
                  subjectById,
                ),
            },
          ),

          // Footer shortcut bar
          Divider(height: 1, color: surfaces.subtleBorder),
          InkWell(
            onTap: widget.onOpenQuickSwitcher,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  Icon(
                    LifeOsIcons.command,
                    size: 12.5,
                    color: surfaces.textMuted,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      'Quick switcher',
                      style: LifeOsTokens.caption(
                        color: surfaces.textMuted,
                        size: 11.2,
                      ),
                    ),
                  ),
                  if (!widget.isMobile)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: surfaces.cardBackground,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: surfaces.subtleBorder),
                      ),
                      child: Text(
                        'Ctrl+O',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 9.5,
                          color: surfaces.textMuted,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileSectionBar(
    LifeOsSurfaceColors surfaces,
    int favoriteCount,
  ) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Row(
        children: [
          for (final sec in VaultNavSection.values)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ChoiceChip(
                avatar: Icon(
                  sec.icon,
                  size: 13,
                  color: widget.section == sec
                      ? LifeOsTokens.highlightCyan
                      : surfaces.textMuted,
                ),
                label: Text(
                  switch (sec) {
                    VaultNavSection.all => 'All (${widget.allNotes.length})',
                    VaultNavSection.favorites => 'Fav ($favoriteCount)',
                    VaultNavSection.trash =>
                      'Trash (${widget.trashedNotes.length})',
                    _ => sec.label,
                  },
                  style: const TextStyle(fontSize: 11.5),
                ),
                selected: widget.section == sec,
                onSelected: (_) => widget.onSectionChanged(sec),
                visualDensity: VisualDensity.compact,
                showCheckmark: false,
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: ActionChip(
              avatar: const Icon(
                LifeOsIcons.version,
                size: 13,
                color: LifeOsTokens.secondary,
              ),
              label: const Text('Graph', style: TextStyle(fontSize: 11.5)),
              onPressed: widget.onOpenGraphView,
              visualDensity: VisualDensity.compact,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopNavMenu(
    LifeOsSurfaceColors surfaces, {
    required int favoriteCount,
    required int tagCount,
    required int subjectCount,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
      child: Column(
        children: [
          _NavRow(
            icon: LifeOsIcons.fileText,
            label: 'All Notes',
            count: widget.allNotes.length,
            selected: widget.section == VaultNavSection.all,
            onTap: () => widget.onSectionChanged(VaultNavSection.all),
          ),
          _NavRow(
            icon: LifeOsIcons.history,
            label: 'Recent Notes',
            selected: widget.section == VaultNavSection.recent,
            onTap: () => widget.onSectionChanged(VaultNavSection.recent),
          ),
          _NavRow(
            icon: LifeOsIcons.star,
            label: 'Favorites',
            count: favoriteCount > 0 ? favoriteCount : null,
            iconColor: favoriteCount > 0 ? LifeOsTokens.warning : null,
            selected: widget.section == VaultNavSection.favorites,
            onTap: () => widget.onSectionChanged(VaultNavSection.favorites),
          ),
          _NavRow(
            icon: LifeOsIcons.folder,
            label: 'Folders',
            selected: widget.section == VaultNavSection.folders,
            onTap: () => widget.onSectionChanged(VaultNavSection.folders),
          ),
          _NavRow(
            icon: LifeOsIcons.tag,
            label: 'Tags',
            count: tagCount > 0 ? tagCount : null,
            selected: widget.section == VaultNavSection.tags,
            onTap: () => widget.onSectionChanged(VaultNavSection.tags),
          ),
          _NavRow(
            icon: LifeOsIcons.subject,
            label: 'Subjects',
            count: subjectCount > 0 ? subjectCount : null,
            selected: widget.section == VaultNavSection.subjects,
            onTap: () => widget.onSectionChanged(VaultNavSection.subjects),
          ),
          _NavRow(
            icon: LifeOsIcons.version,
            label: 'Graph View',
            iconColor: LifeOsTokens.highlightCyan,
            selected: false,
            onTap: widget.onOpenGraphView,
          ),
          _NavRow(
            icon: LifeOsIcons.layers,
            label: 'Templates',
            selected: widget.section == VaultNavSection.templates,
            onTap: () => widget.onSectionChanged(VaultNavSection.templates),
          ),
          _NavRow(
            icon: LifeOsIcons.calendarSingle,
            label: 'Daily Note',
            iconColor: LifeOsTokens.secondary,
            selected: false,
            onTap: widget.onOpenDailyNote,
          ),
          _NavRow(
            icon: LifeOsIcons.delete,
            label: 'Trash',
            count: widget.trashedNotes.isNotEmpty
                ? widget.trashedNotes.length
                : null,
            selected: widget.section == VaultNavSection.trash,
            onTap: () => widget.onSectionChanged(VaultNavSection.trash),
          ),
        ],
      ),
    );
  }

  Widget _buildTypeFilterStrip() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
      child: Row(
        children: [
          LifeOsFilterChip(
            label: 'All',
            selected: widget.typeFilter == null,
            onSelected: (_) => widget.onTypeFilterChanged(null),
          ),
          const SizedBox(width: 4),
          for (final t in AcademicNoteType.values) ...[
            LifeOsFilterChip(
              label: t.label,
              selected: widget.typeFilter == t,
              onSelected: (_) => widget.onTypeFilterChanged(
                widget.typeFilter == t ? null : t,
              ),
            ),
            const SizedBox(width: 4),
          ],
        ],
      ),
    );
  }

  Widget _buildFlatList(
    LifeOsSurfaceColors surfaces,
    List<AcademicNote> notes,
    Map<String, StudySubjectItem> subjectById, {
    bool showTypeFilter = false,
    required String emptyTitle,
    required String emptySubtitle,
  }) {
    return Column(
      children: [
        if (showTypeFilter) _buildTypeFilterStrip(),
        Expanded(
          child: notes.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: EmptyState(
                      icon: LifeOsIcons.fileText,
                      title: emptyTitle,
                      subtitle: emptySubtitle,
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  itemCount: notes.length,
                  itemBuilder: (context, idx) {
                    final note = notes[idx];
                    final subject = note.subjectId != null
                        ? subjectById[note.subjectId!]
                        : null;
                    return _NoteListTile(
                      note: note,
                      subjectName: subject?.name,
                      selected: note.id == widget.activeNoteId,
                      linksCount: widget.linkCounts[note.id] ?? 0,
                      onTap: () => widget.onOpenNote(note.id),
                      dense: !widget.isMobile,
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildRecentList(
    LifeOsSurfaceColors surfaces,
    List<AcademicNote> filtered,
    Map<String, StudySubjectItem> subjectById,
  ) {
    final sorted = List<AcademicNote>.from(filtered)
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return _buildFlatList(
      surfaces,
      sorted,
      subjectById,
      emptyTitle: 'No recent notes',
      emptySubtitle: 'Recently edited notes appear here.',
    );
  }

  Widget _buildFoldersTree(
    LifeOsSurfaceColors surfaces,
    List<AcademicNote> filtered,
    Map<String, StudySubjectItem> subjectById,
  ) {
    final pinned = filtered.where((n) => n.isPinned).toList(growable: false);
    final byFolder = <String, List<AcademicNote>>{};
    final folderSubjectId = <String, String?>{};

    for (final n in filtered) {
      if (n.isPinned) continue;
      final hasSubject =
          n.subjectId != null && subjectById.containsKey(n.subjectId!);
      final folderKey =
          hasSubject ? subjectById[n.subjectId!]!.name : 'Inbox / General';
      folderSubjectId[folderKey] = hasSubject ? n.subjectId : null;
      byFolder.putIfAbsent(folderKey, () => <AcademicNote>[]).add(n);
    }

    final folderNames = byFolder.keys.toList()..sort();

    if (filtered.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: EmptyState(
            icon: LifeOsIcons.folder,
            title: 'No folders yet',
            subtitle: 'Notes organize automatically by Study Center subject.',
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 6),
      children: [
        if (pinned.isNotEmpty) ...[
          _FolderHeader(
            label: 'Favorites',
            count: pinned.length,
            collapsed: _collapsedFolders.contains('__fav'),
            icon: LifeOsIcons.star,
            color: LifeOsTokens.warning,
            onToggle: () => setState(() {
              if (!_collapsedFolders.remove('__fav')) {
                _collapsedFolders.add('__fav');
              }
            }),
          ),
          if (!_collapsedFolders.contains('__fav'))
            for (final n in pinned)
              _NoteListTile(
                note: n,
                selected: n.id == widget.activeNoteId,
                linksCount: widget.linkCounts[n.id] ?? 0,
                indented: true,
                onTap: () => widget.onOpenNote(n.id),
                dense: !widget.isMobile,
              ),
        ],
        for (final folder in folderNames) ...[
          Builder(
            builder: (context) {
              final sid = folderSubjectId[folder];
              final subject = sid != null ? subjectById[sid] : null;
              final dotColor = subject != null
                  ? parseHexColor(subject.colorHex)
                  : surfaces.textMuted;
              return _FolderHeader(
                label: folder,
                count: byFolder[folder]!.length,
                collapsed: _collapsedFolders.contains(folder),
                icon: LifeOsIcons.folder,
                color: dotColor,
                onAdd: () => widget.onCreateNote(
                  AcademicNoteType.permanent,
                  subjectId: sid,
                ),
                onToggle: () => setState(() {
                  if (!_collapsedFolders.remove(folder)) {
                    _collapsedFolders.add(folder);
                  }
                }),
              );
            },
          ),
          if (!_collapsedFolders.contains(folder))
            for (final n in byFolder[folder]!)
              _NoteListTile(
                note: n,
                selected: n.id == widget.activeNoteId,
                linksCount: widget.linkCounts[n.id] ?? 0,
                indented: true,
                onTap: () => widget.onOpenNote(n.id),
                dense: !widget.isMobile,
              ),
        ],
      ],
    );
  }

  Widget _buildTagsBrowser(
    LifeOsSurfaceColors surfaces,
    List<String> sortedTags,
    Map<String, int> tagCounts,
  ) {
    if (sortedTags.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: EmptyState(
            icon: LifeOsIcons.tag,
            title: 'No tags yet',
            subtitle: 'Add #tags inside any note to organize concepts.',
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
      itemCount: sortedTags.length,
      itemBuilder: (context, idx) {
        final tag = sortedTags[idx];
        final selected = widget.tagFilter == tag;
        return InkWell(
          onTap: () {
            widget.onTagFilterChanged(selected ? null : tag);
            widget.onSectionChanged(VaultNavSection.all);
          },
          borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusXs),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: selected
                  ? LifeOsTokens.secondary.withValues(alpha: 0.16)
                  : Colors.transparent,
              borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusXs),
            ),
            child: Row(
              children: [
                Text(
                  '#',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12,
                    color: selected
                        ? LifeOsTokens.secondary
                        : surfaces.textMuted,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    tag,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: LifeOsTokens.bodySmall(
                      color: selected
                          ? Theme.of(context).colorScheme.onSurface
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                      size: 12.2,
                    ),
                  ),
                ),
                Text(
                  '${tagCounts[tag]}',
                  style: LifeOsTokens.caption(
                    color: surfaces.textMuted,
                    size: 10.5,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSubjectsBrowser(
    LifeOsSurfaceColors surfaces,
    Map<String, int> subjectCounts,
  ) {
    if (widget.studySubjects.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: EmptyState(
            icon: LifeOsIcons.subject,
            title: 'No subjects yet',
            subtitle: 'Add Study Center subjects to group notes by course.',
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
      itemCount: widget.studySubjects.length,
      itemBuilder: (context, idx) {
        final s = widget.studySubjects[idx];
        final color = parseHexColor(s.colorHex);
        final count = subjectCounts[s.id] ?? 0;
        final selected = widget.subjectFilter == s.id;
        return InkWell(
          onTap: () {
            widget.onSubjectFilterChanged(selected ? null : s.id);
            widget.onSectionChanged(VaultNavSection.all);
          },
          borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusXs),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: selected
                  ? color.withValues(alpha: 0.14)
                  : Colors.transparent,
              borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusXs),
            ),
            child: Row(
              children: [
                Icon(resolveSubjectIcon(s.iconName), size: 14, color: color),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    s.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: LifeOsTokens.bodySmall(
                      color: selected
                          ? Theme.of(context).colorScheme.onSurface
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                      size: 12.2,
                    ),
                  ),
                ),
                Text(
                  '$count',
                  style: LifeOsTokens.caption(
                    color: surfaces.textMuted,
                    size: 10.5,
                  ),
                ),
                const SizedBox(width: 4),
                InkWell(
                  onTap: () => widget.onCreateNote(
                    AcademicNoteType.literature,
                    subjectId: s.id,
                  ),
                  borderRadius: BorderRadius.circular(4),
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: Icon(
                      LifeOsIcons.add,
                      size: 13,
                      color: surfaces.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildTemplatesList(LifeOsSurfaceColors surfaces) {
    return ListView.builder(
      padding: const EdgeInsets.all(10),
      itemCount: kStudyNoteTemplates.length,
      itemBuilder: (context, idx) {
        final tpl = kStudyNoteTemplates[idx];
        return Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: InkWell(
            onTap: () => widget.onCreateFromTemplate(tpl),
            borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              decoration: BoxDecoration(
                color: surfaces.cardBackground.withValues(alpha: 0.45),
                borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
                border: Border.all(color: surfaces.subtleBorder),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(tpl.icon, size: 15, color: tpl.accentColor),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tpl.name,
                          style: LifeOsTokens.label(
                            color: Theme.of(context).colorScheme.onSurface,
                            size: 12,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          tpl.description,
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
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTrashList(LifeOsSurfaceColors surfaces) {
    if (widget.trashedNotes.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: EmptyState(
            icon: LifeOsIcons.delete,
            title: 'Trash is empty',
            subtitle: 'Deleted notes can be restored from here.',
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(10),
      itemCount: widget.trashedNotes.length,
      itemBuilder: (context, idx) {
        final note = widget.trashedNotes[idx];
        final deletedStr = note.deletedAt != null
            ? DateFormat('MMM d, HH:mm').format(note.deletedAt!.toLocal())
            : '';
        return Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: surfaces.cardBackground.withValues(alpha: 0.45),
            borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
            border: Border.all(color: surfaces.subtleBorder),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      note.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: LifeOsTokens.label(
                        color: Theme.of(context).colorScheme.onSurface,
                        size: 12,
                      ),
                    ),
                    if (deletedStr.isNotEmpty)
                      Text(
                        'Deleted $deletedStr',
                        style: LifeOsTokens.caption(
                          color: surfaces.textMuted,
                          size: 10.2,
                        ),
                      ),
                  ],
                ),
              ),
              LifeOsIconButton(
                icon: LifeOsIcons.refresh,
                tooltip: 'Restore note',
                size: 26,
                iconSize: 13,
                color: LifeOsTokens.success,
                onPressed: () => widget.onRestoreNote(note),
              ),
              LifeOsIconButton(
                icon: LifeOsIcons.delete,
                tooltip: 'Delete permanently',
                size: 26,
                iconSize: 13,
                color: LifeOsTokens.error,
                onPressed: () => widget.onPermanentlyDeleteNote(note),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _NewNoteButton extends StatelessWidget {
  const _NewNoteButton({required this.onCreateNote});

  final ValueChanged<AcademicNoteType> onCreateNote;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<AcademicNoteType>(
      tooltip: 'New note',
      onSelected: onCreateNote,
      itemBuilder: (_) => [
        for (final t in AcademicNoteType.values)
          PopupMenuItem(
            value: t,
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: t.color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 9),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${t.label} Note'),
                    Text(
                      t.description,
                      style: const TextStyle(fontSize: 10.5),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: LifeOsTokens.primary,
          borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
        ),
        child: const Icon(
          LifeOsIcons.add,
          size: 15,
          color: Colors.white,
        ),
      ),
    );
  }
}

class _NavRow extends StatelessWidget {
  const _NavRow({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.count,
    this.iconColor,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int? count;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 1),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6.5),
        decoration: BoxDecoration(
          color: selected
              ? LifeOsTokens.primary.withValues(alpha: 0.14)
              : Colors.transparent,
          borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 14,
              color: iconColor ??
                  (selected
                      ? LifeOsTokens.highlightCyan
                      : surfaces.textMuted),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: LifeOsTokens.bodySmall(
                  color: selected
                      ? Theme.of(context).colorScheme.onSurface
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                  size: 12.2,
                  weight: selected
                      ? LifeOsTokens.weightMedium
                      : LifeOsTokens.weightRegular,
                ),
              ),
            ),
            if (count != null)
              Text(
                '$count',
                style: LifeOsTokens.caption(
                  color: surfaces.textMuted,
                  size: 10.5,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ActiveFilterTag extends StatelessWidget {
  const _ActiveFilterTag({
    required this.label,
    required this.color,
    required this.onClear,
  });

  final String label;
  final Color color;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusXs),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: LifeOsTokens.caption(color: color, size: 10.5),
          ),
          const SizedBox(width: 4),
          InkWell(
            onTap: onClear,
            child: Icon(LifeOsIcons.close, size: 10, color: color),
          ),
        ],
      ),
    );
  }
}

class _FolderHeader extends StatelessWidget {
  const _FolderHeader({
    required this.label,
    required this.count,
    required this.collapsed,
    required this.icon,
    required this.color,
    required this.onToggle,
    this.onAdd,
  });

  final String label;
  final int count;
  final bool collapsed;
  final IconData icon;
  final Color color;
  final VoidCallback onToggle;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    return InkWell(
      onTap: onToggle,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5.5),
        child: Row(
          children: [
            Icon(
              collapsed ? LifeOsIcons.chevronRight : LifeOsIcons.chevronDown,
              size: 12,
              color: surfaces.textMuted,
            ),
            const SizedBox(width: 4),
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: LifeOsTokens.label(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  size: 11.4,
                  weight: LifeOsTokens.weightMedium,
                ),
              ),
            ),
            Text(
              '$count',
              style: LifeOsTokens.caption(color: surfaces.textMuted, size: 10),
            ),
            if (onAdd != null) ...[
              const SizedBox(width: 4),
              InkWell(
                onTap: onAdd,
                borderRadius: BorderRadius.circular(4),
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: Icon(
                    LifeOsIcons.add,
                    size: 12,
                    color: surfaces.textMuted,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _NoteListTile extends StatelessWidget {
  const _NoteListTile({
    required this.note,
    required this.selected,
    required this.linksCount,
    required this.onTap,
    this.subjectName,
    this.indented = false,
    this.dense = true,
  });

  final AcademicNote note;
  final bool selected;
  final int linksCount;
  final VoidCallback onTap;
  final String? subjectName;
  final bool indented;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    return InkWell(
      onTap: onTap,
      child: Container(
        margin: EdgeInsetsDirectional.fromSTEB(indented ? 22 : 8, 1, 8, 1),
        padding: EdgeInsets.symmetric(
          horizontal: 10,
          vertical: dense ? 6.5 : 10,
        ),
        decoration: BoxDecoration(
          color: selected
              ? LifeOsTokens.primary.withValues(alpha: 0.14)
              : Colors.transparent,
          borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusXs),
          border: selected
              ? Border(
                  left: BorderSide(
                    color: note.noteType.color,
                    width: 2,
                  ),
                )
              : null,
        ),
        child: Row(
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: note.noteType.color,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    note.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: LifeOsTokens.bodySmall(
                      color: selected
                          ? Theme.of(context).colorScheme.onSurface
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                      size: dense ? 12.1 : 13.5,
                      weight: selected
                          ? LifeOsTokens.weightMedium
                          : LifeOsTokens.weightRegular,
                    ),
                  ),
                  if (!dense && (subjectName != null || note.tags.isNotEmpty))
                    Text(
                      [
                        ?subjectName,
                        if (note.tags.isNotEmpty)
                          note.tags.take(2).map((t) => '#$t').join(' '),
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: LifeOsTokens.caption(
                        color: surfaces.textMuted,
                        size: 11,
                      ),
                    ),
                ],
              ),
            ),
            if (note.isPinned && !indented)
              const Padding(
                padding: EdgeInsets.only(right: 5),
                child: Icon(
                  LifeOsIcons.star,
                  size: 11,
                  color: LifeOsTokens.warning,
                ),
              ),
            if (linksCount > 0)
              Text(
                '$linksCount',
                style: LifeOsTokens.caption(
                  color: surfaces.textMuted,
                  size: 10,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
