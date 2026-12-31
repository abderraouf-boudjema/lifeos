import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/routing/app_route.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/lifeos_widgets.dart';
import '../../../projects/data/projects_repository.dart';
import '../../../projects/domain/project_item.dart';
import '../../../study_center/data/study_center_providers.dart';
import '../../../study_center/domain/study_models.dart';
import '../../data/academic_notes_repository.dart';
import '../../domain/academic_note_models.dart';
import '../../domain/live_markdown_parser.dart';
import '../../domain/study_note_templates.dart';
import '../../domain/zettel_parser.dart';
import 'live_block_editor.dart';
import 'live_preview_controller.dart';
import 'vault_context_panel.dart';
import 'vault_sidebar.dart';
import 'zettel_markdown_preview.dart';

enum _EditorPaneMode { live, source, read }

/// Distraction-free, Obsidian-inspired Academic Knowledge Workspace.
///
/// Three balanced areas:
/// 1. Collapsible Navigation Sidebar (`All`, `Recent`, `Favorites`, `Folders`,
///    `Tags`, `Subjects`, `Graph View`, `Templates`, `Trash`)
/// 2. Single-Surface Main Editor (**Live Preview** default with inline Markdown
///    rendering & cursor-aware syntax reveal, **Source**, and **Read** modes)
/// 3. Optional resizable Context Panel (outline, backlinks, related notes,
///    outgoing links, unlinked mentions, tags, subject/projects, metadata)
class ZettelVaultView extends ConsumerStatefulWidget {
  const ZettelVaultView({
    super.key,
    this.selectedNoteId,
    required this.onSelectNote,
    this.onOpenGraphView,
  });

  final String? selectedNoteId;
  final ValueChanged<String?> onSelectNote;
  final VoidCallback? onOpenGraphView;

  @override
  ConsumerState<ZettelVaultView> createState() => _ZettelVaultViewState();
}

class _ZettelVaultViewState extends ConsumerState<ZettelVaultView> {
  final _liveEditorKey = GlobalKey<LiveBlockEditorState>();
  final _searchCtrl = TextEditingController();
  final _titleCtrl = TextEditingController();
  final _bodyCtrl = LivePreviewTextEditingController();
  final _undoCtrl = UndoHistoryController();
  final _sourceCtrl = TextEditingController();
  final _tagInputCtrl = TextEditingController();

  // Document-level undo/redo stacks so Live mode supports Ctrl+Z / Ctrl+Shift+Z across blocks.
  final List<String> _docUndoStack = <String>[];
  final List<String> _docRedoStack = <String>[];
  LivePreviewTextEditingController? _activeBlockCtrl;

  final List<String> _openTabIds = <String>[];

  VaultNavSection _navSection = VaultNavSection.folders;
  String _query = '';
  AcademicNoteType? _typeFilter;
  String? _tagFilter;
  String? _subjectFilter;
  String? _wikiAutocompleteQuery;
  int _wikiAutocompleteStart = -1;
  int _lastSelectionBase = -1;
  int _lastSelectionExtent = -1;
  bool _suppressSelectionCallback = false;

  _EditorPaneMode _paneMode = _EditorPaneMode.live;
  bool _showSidebar = true;
  bool _showContextPanel = true;
  bool _showFormattingBar = false;
  bool _showCitationField = false;
  bool _showMobileList = true;
  double _contextPanelWidth = 276.0;

  String? _loadedNoteId;
  AcademicNoteType _editingType = AcademicNoteType.permanent;
  String? _editingSubjectId;
  List<String> _editingTags = const [];
  bool _isPinned = false;
  bool _dirty = false;
  bool _saving = false;
  Timer? _autosaveTimer;

  @override
  void initState() {
    super.initState();
    _bodyCtrl.addListener(_handleBodySelectionChanged);
  }

  void _handleBodySelectionChanged() {
    if (_suppressSelectionCallback) return;
    final active = _paneMode == _EditorPaneMode.live
        ? _activeBlockCtrl
        : _bodyCtrl;
    if (active == null) return;
    final sel = active.selection;
    if (sel.baseOffset != _lastSelectionBase ||
        sel.extentOffset != _lastSelectionExtent) {
      _lastSelectionBase = sel.baseOffset;
      _lastSelectionExtent = sel.extentOffset;
      _detectWikiAutocomplete();
      if (mounted) setState(() {});
    }
  }

  void _pushDocHistory(String previousText) {
    if (_docUndoStack.isNotEmpty && _docUndoStack.last == previousText) return;
    _docUndoStack.add(previousText);
    if (_docUndoStack.length > 80) {
      _docUndoStack.removeAt(0);
    }
    _docRedoStack.clear();
  }

  void _docUndo() {
    if (_paneMode == _EditorPaneMode.source) {
      _undoCtrl.undo();
      return;
    }
    if (_docUndoStack.isEmpty) return;
    _docRedoStack.add(_bodyCtrl.text);
    final prev = _docUndoStack.removeLast();
    _applyBodyText(prev, recordHistory: false);
  }

  void _docRedo() {
    if (_paneMode == _EditorPaneMode.source) {
      _undoCtrl.redo();
      return;
    }
    if (_docRedoStack.isEmpty) return;
    _docUndoStack.add(_bodyCtrl.text);
    final next = _docRedoStack.removeLast();
    _applyBodyText(next, recordHistory: false);
  }

  void _applyBodyText(String nextText, {bool recordHistory = true}) {
    if (nextText == _bodyCtrl.text) return;
    if (recordHistory) {
      _pushDocHistory(_bodyCtrl.text);
    }
    _suppressSelectionCallback = true;
    try {
      _bodyCtrl.text = nextText;
    } finally {
      _suppressSelectionCallback = false;
    }
    _scheduleSave();
  }

  @override
  void dispose() {
    _autosaveTimer?.cancel();
    _bodyCtrl.removeListener(_handleBodySelectionChanged);
    _searchCtrl.dispose();
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    _undoCtrl.dispose();
    _sourceCtrl.dispose();
    _tagInputCtrl.dispose();
    super.dispose();
  }

  void _syncEditorFromNote(AcademicNote? note) {
    if (note == null) {
      _loadedNoteId = null;
      return;
    }
    if (!_openTabIds.contains(note.id)) {
      _openTabIds.add(note.id);
    }
    if (_loadedNoteId == note.id) return;
    _autosaveTimer?.cancel();
    _loadedNoteId = note.id;
    _suppressSelectionCallback = true;
    try {
      _titleCtrl.text = note.title;
      _bodyCtrl.text = note.content;
      _sourceCtrl.text = note.sourceRef ?? '';
      _docUndoStack.clear();
      _docRedoStack.clear();
      _activeBlockCtrl = null;
      _lastSelectionBase = _bodyCtrl.selection.baseOffset;
      _lastSelectionExtent = _bodyCtrl.selection.extentOffset;
    } finally {
      _suppressSelectionCallback = false;
    }
    _editingType = note.noteType;
    _editingSubjectId = note.subjectId;
    _editingTags = List<String>.from(note.tags);
    _isPinned = note.isPinned;
    _showCitationField = note.noteType == AcademicNoteType.literature ||
        (note.sourceRef?.isNotEmpty ?? false);
    _dirty = false;
    _wikiAutocompleteQuery = null;
  }

  void _detectWikiAutocomplete() {
    final ctrl = _paneMode == _EditorPaneMode.live
        ? _activeBlockCtrl
        : _bodyCtrl;
    if (ctrl == null) {
      if (_wikiAutocompleteQuery != null) {
        setState(() => _wikiAutocompleteQuery = null);
      }
      return;
    }
    final sel = ctrl.selection;
    if (!sel.isValid || sel.start != sel.end) {
      if (_wikiAutocompleteQuery != null) {
        setState(() => _wikiAutocompleteQuery = null);
      }
      return;
    }
    final cursor = sel.start;
    final prefix = ctrl.text.substring(0, cursor);
    final openIdx = prefix.lastIndexOf('[[');
    if (openIdx >= 0) {
      final afterOpen = prefix.substring(openIdx + 2);
      if (!afterOpen.contains(']]') && !afterOpen.contains('\n')) {
        setState(() {
          _wikiAutocompleteQuery = afterOpen;
          _wikiAutocompleteStart = openIdx;
        });
        return;
      }
    }
    if (_wikiAutocompleteQuery != null) {
      setState(() => _wikiAutocompleteQuery = null);
    }
  }

  void _completeWikiLink(String noteTitle) {
    final ctrl = _paneMode == _EditorPaneMode.live
        ? _activeBlockCtrl
        : _bodyCtrl;
    if (ctrl == null || _wikiAutocompleteStart < 0) return;
    final text = ctrl.text;
    final cursor = ctrl.selection.start.clamp(0, text.length);
    final replacement = '[[$noteTitle]]';
    final nextText =
        text.replaceRange(_wikiAutocompleteStart, cursor, replacement);
    ctrl.value = TextEditingValue(
      text: nextText,
      selection: TextSelection.collapsed(
        offset: _wikiAutocompleteStart + replacement.length,
      ),
    );
    _wikiAutocompleteQuery = null;
    _scheduleSave();
  }

  void _toggleCheckboxLine(int lineIndex) {
    final lines = _bodyCtrl.text.split('\n');
    if (lineIndex < 0 || lineIndex >= lines.length) return;
    final line = lines[lineIndex];
    if (line.contains('[ ]')) {
      lines[lineIndex] = line.replaceFirst('[ ]', '[x]');
    } else if (line.contains('[x]')) {
      lines[lineIndex] = line.replaceFirst('[x]', '[ ]');
    } else if (line.contains('[X]')) {
      lines[lineIndex] = line.replaceFirst('[X]', '[ ]');
    }
    _bodyCtrl.text = lines.join('\n');
    _saveNow();
  }

  void _scheduleSave() {
    _dirty = true;
    _autosaveTimer?.cancel();
    _autosaveTimer = Timer(const Duration(milliseconds: 520), _saveNow);
    setState(() {});
  }

  Future<void> _saveNow() async {
    final id = _loadedNoteId;
    if (id == null) return;
    _autosaveTimer?.cancel();
    if (mounted) setState(() => _saving = true);
    try {
      await ref.read(academicNotesRepositoryProvider).updateNote(
            id: id,
            title: _titleCtrl.text,
            content: _bodyCtrl.text,
            noteType: _editingType,
            subjectId: _editingSubjectId,
            clearSubject: _editingSubjectId == null,
            sourceRef: _sourceCtrl.text,
            tags: _editingTags,
            isPinned: _isPinned,
            nowUtc: DateTime.now().toUtc(),
          );
      if (mounted) {
        setState(() {
          _dirty = false;
          _saving = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _createNote(
    AcademicNoteType type, {
    String? title,
    String? subjectId,
  }) async {
    if (_dirty) await _saveNow();
    final template = switch (type) {
      AcademicNoteType.fleeting => '- [ ] Capture thought\n',
      AcademicNoteType.literature =>
        '> [!NOTE] Key Claims\n> \n\n## Quotes\n> \n\n## Connected Ideas\n- ',
      AcademicNoteType.permanent =>
        '## Core Idea\n\n\n## Intuition & Example\n\n\n## Connections\n- ',
      AcademicNoteType.moc =>
        '> [!TIP] Map of Content\n> Navigation hub connecting related notes.\n\n## Core Notes\n- \n\n## Open Questions\n- [ ] ',
    };
    final created = await ref.read(academicNotesRepositoryProvider).createNote(
          title: title ?? 'Untitled ${type.label}',
          content: template,
          noteType: type,
          subjectId: subjectId ?? _subjectFilter ?? _editingSubjectId,
          nowUtc: DateTime.now().toUtc(),
        );
    widget.onSelectNote(created.id);
    if (mounted) {
      setState(() {
        if (!_openTabIds.contains(created.id)) _openTabIds.add(created.id);
        _showMobileList = false;
        _loadedNoteId = null;
      });
    }
  }

  Future<void> _createFromTemplate(StudyNoteTemplate template) async {
    if (_dirty) await _saveNow();
    final now = DateTime.now();
    final created = await ref.read(academicNotesRepositoryProvider).createNote(
          title: template.resolveTitle(now),
          content: template.resolveContent(now),
          noteType: template.noteType,
          tags: template.defaultTags,
          subjectId: _subjectFilter ?? _editingSubjectId,
          nowUtc: now.toUtc(),
        );
    widget.onSelectNote(created.id);
    if (mounted) {
      setState(() {
        if (!_openTabIds.contains(created.id)) _openTabIds.add(created.id);
        _navSection = VaultNavSection.all;
        _showMobileList = false;
        _loadedNoteId = null;
      });
    }
  }

  Future<void> _openOrCreateDailyNote(List<AcademicNote> allNotes) async {
    final todayTitle = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final existing = allNotes.where((n) => n.title == todayTitle).firstOrNull;
    if (existing != null) {
      await _switchToNote(existing.id);
      return;
    }
    final dailyTemplate =
        kStudyNoteTemplates.firstWhere((t) => t.id == 'daily_study');
    await _createFromTemplate(dailyTemplate);
  }

  Future<void> _switchToNote(String noteId) async {
    if (_dirty) await _saveNow();
    widget.onSelectNote(noteId);
    if (mounted) {
      setState(() {
        if (!_openTabIds.contains(noteId)) _openTabIds.add(noteId);
        _showMobileList = false;
        _loadedNoteId = null;
      });
    }
  }

  void _closeTab(String tabId, List<AcademicNote> allNotes) {
    final idx = _openTabIds.indexOf(tabId);
    if (idx < 0) return;
    setState(() => _openTabIds.removeAt(idx));
    if (widget.selectedNoteId == tabId) {
      final fallback = _openTabIds.isNotEmpty
          ? _openTabIds[(idx - 1).clamp(0, _openTabIds.length - 1)]
          : (allNotes.where((n) => n.id != tabId).firstOrNull?.id);
      if (fallback != null) {
        _switchToNote(fallback);
      } else {
        widget.onSelectNote(null);
      }
    }
  }

  Future<void> _openOrCreateWikiLink(
    String target,
    List<AcademicNote> allNotes,
  ) async {
    final tLower = target.toLowerCase();
    final match = allNotes
        .where(
          (n) =>
              n.title.toLowerCase() == tLower ||
              (n.zettelId != null && n.zettelId!.toLowerCase() == tLower),
        )
        .firstOrNull;
    if (match != null) {
      await _switchToNote(match.id);
      return;
    }

    final create = await showDialog<bool>(
      context: context,
      builder: (ctx) => CustomDialog(
        title: 'Create linked note?',
        icon: LifeOsIcons.add,
        maxWidth: 400,
        actions: [
          SecondaryButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          PrimaryButton(
            color: LifeOsTokens.highlightCyan,
            foregroundColor: LifeOsTokens.bgPrimary,
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Create note'),
          ),
        ],
        child: Text(
          'No note named "$target" exists yet. Create it as a Permanent note and link it now?',
        ),
      ),
    );
    if (create == true) {
      await _createNote(AcademicNoteType.permanent, title: target);
    }
  }

  Future<void> _showQuickSwitcher(List<AcademicNote> allNotes) async {
    final picked = await showDialog<String>(
      context: context,
      builder: (ctx) {
        var filter = '';
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final q = filter.trim().toLowerCase();
            final matches = allNotes
                .where(
                  (n) =>
                      q.isEmpty ||
                      n.title.toLowerCase().contains(q) ||
                      (n.zettelId?.toLowerCase().contains(q) ?? false) ||
                      n.tags.any((t) => t.contains(q)),
                )
                .toList(growable: false);
            return CustomDialog(
              title: 'Quick Switcher',
              subtitle: 'Jump to any note or create a new one',
              icon: LifeOsIcons.search,
              maxWidth: 500,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SearchField(
                    autofocus: true,
                    hintText: 'Search by title, #tag, or Zettel ID...',
                    onChanged: (v) => setDialogState(() => filter = v),
                    onSubmitted: (v) {
                      if (matches.isNotEmpty) {
                        Navigator.of(ctx).pop('open:${matches.first.id}');
                      } else if (v.trim().isNotEmpty) {
                        Navigator.of(ctx).pop('new:${v.trim()}');
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 300),
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        if (q.isNotEmpty &&
                            !matches.any((n) => n.title.toLowerCase() == q))
                          ListTile(
                            dense: true,
                            leading: const Icon(
                              LifeOsIcons.add,
                              size: 15,
                              color: LifeOsTokens.highlightCyan,
                            ),
                            title: Text('Create "${filter.trim()}"'),
                            onTap: () =>
                                Navigator.of(ctx).pop('new:${filter.trim()}'),
                          ),
                        for (final n in matches.take(24))
                          ListTile(
                            dense: true,
                            leading: Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: n.noteType.color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            title: Text(n.title),
                            subtitle: n.tags.isNotEmpty
                                ? Text(
                                    n.tags.map((t) => '#$t').join(' '),
                                    style: const TextStyle(fontSize: 10.5),
                                  )
                                : null,
                            trailing: Text(
                              n.noteType.label,
                              style: LifeOsTokens.caption(
                                color: LifeOsSurfaceColors.of(ctx).textMuted,
                                size: 11,
                              ),
                            ),
                            onTap: () => Navigator.of(ctx).pop('open:${n.id}'),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
    if (picked == null) return;
    if (picked.startsWith('open:')) {
      await _switchToNote(picked.substring(5));
    } else if (picked.startsWith('new:')) {
      await _createNote(AcademicNoteType.permanent, title: picked.substring(4));
    }
  }

  void _insertAtCursor(String before, [String after = '']) {
    if (_paneMode == _EditorPaneMode.live) {
      _liveEditorKey.currentState?.insertFormatting(before, after);
      return;
    }
    final text = _bodyCtrl.text;
    final sel = _bodyCtrl.selection;
    final start = sel.isValid ? sel.start : text.length;
    final end = sel.isValid ? sel.end : text.length;
    final selected = text.substring(start, end);
    final replacement = '$before$selected$after';
    _bodyCtrl.value = TextEditingValue(
      text: text.replaceRange(start, end, replacement),
      selection: TextSelection.collapsed(
        offset: start + before.length + selected.length,
      ),
    );
    _scheduleSave();
  }

  Future<void> _convertUnlinkedMention(
    AcademicNote sourceNote,
    String targetTitle,
  ) async {
    final idx =
        sourceNote.content.toLowerCase().indexOf(targetTitle.toLowerCase());
    if (idx < 0) return;
    final original =
        sourceNote.content.substring(idx, idx + targetTitle.length);
    final updatedContent = sourceNote.content.replaceRange(
      idx,
      idx + targetTitle.length,
      '[[$original]]',
    );
    await ref.read(academicNotesRepositoryProvider).updateNote(
          id: sourceNote.id,
          title: sourceNote.title,
          content: updatedContent,
          noteType: sourceNote.noteType,
          nowUtc: DateTime.now().toUtc(),
        );
  }

  Future<void> _duplicateNote(AcademicNote note) async {
    if (_dirty) await _saveNow();
    final copy = await ref
        .read(academicNotesRepositoryProvider)
        .duplicateNote(source: note, nowUtc: DateTime.now().toUtc());
    await _switchToNote(copy.id);
  }

  Future<void> _restoreNote(AcademicNote note) async {
    await ref
        .read(academicNotesRepositoryProvider)
        .restoreNote(id: note.id, nowUtc: DateTime.now().toUtc());
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Restored "${note.title}"')),
      );
    }
  }

  Future<void> _confirmPermanentDelete(AcademicNote note) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => CustomDialog(
        title: 'Delete permanently?',
        icon: LifeOsIcons.alertTriangle,
        maxWidth: 400,
        actions: [
          SecondaryButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          PrimaryButton(
            color: LifeOsTokens.error,
            foregroundColor: Colors.white,
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete forever'),
          ),
        ],
        child: Text(
          '"${note.title}" will be removed permanently and cannot be restored.',
        ),
      ),
    );
    if (confirm == true) {
      await ref
          .read(academicNotesRepositoryProvider)
          .permanentlyDeleteNote(id: note.id);
    }
  }

  Future<void> _confirmMoveToTrash(AcademicNote note) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => CustomDialog(
        title: 'Move note to Trash?',
        icon: LifeOsIcons.delete,
        maxWidth: 400,
        actions: [
          SecondaryButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          PrimaryButton(
            color: LifeOsTokens.error,
            foregroundColor: Colors.white,
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Move to Trash'),
          ),
        ],
        child: Text(
          '"${note.title}" will be moved to Trash. You can restore it anytime from the Trash section.',
        ),
      ),
    );
    if (confirm == true) {
      await ref.read(academicNotesRepositoryProvider).softDeleteNote(
            id: note.id,
            nowUtc: DateTime.now().toUtc(),
          );
      _openTabIds.remove(note.id);
      _loadedNoteId = null;
      widget.onSelectNote(null);
      if (mounted) setState(() => _showMobileList = true);
    }
  }

  void _openContextBottomSheet({
    required AcademicNote activeNote,
    required List<AcademicNote> allNotes,
    required List<AcademicNoteLink> links,
    required List<StudySubjectItem> studySubjects,
    required List<ProjectItem> projects,
  }) {
    final surfaces = LifeOsSurfaceColors.of(context);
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
        minChildSize: 0.35,
        builder: (_, scrollCtrl) => ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
          child: VaultContextPanel(
            activeNote: activeNote,
            liveBody: _bodyCtrl.text,
            allNotes: allNotes,
            links: links,
            studySubjects: studySubjects,
            projects: projects,
            scrollController: scrollCtrl,
            onClose: () => Navigator.of(ctx).pop(),
            onOpenNote: (id) {
              Navigator.of(ctx).pop();
              _switchToNote(id);
            },
            onOpenOrCreateWikiLink: (t) {
              Navigator.of(ctx).pop();
              _openOrCreateWikiLink(t, allNotes);
            },
            onConvertUnlinkedMention: _convertUnlinkedMention,
            onTapTag: (tag) {
              Navigator.of(ctx).pop();
              setState(() {
                _tagFilter = tag;
                _navSection = VaultNavSection.all;
                _showMobileList = true;
              });
            },
            onFocusInStudyCenter: () {
              Navigator.of(ctx).pop();
              context.go(AppDestination.studyCenter.path);
            },
          ),
        ),
      ),
    );
  }

  String _relativeModified(DateTime dt) {
    final diff = DateTime.now().difference(dt.toLocal());
    if (diff.inSeconds < 45) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return DateFormat('MMM d').format(dt.toLocal());
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final notesAsync = ref.watch(academicNotesStreamProvider);
    final trashedNotes =
        ref.watch(academicTrashedNotesStreamProvider).value ?? const [];
    final links = ref.watch(academicNoteLinksStreamProvider).value ?? const [];
    final studySubjects =
        ref.watch(studySubjectsStreamProvider).value ?? const [];
    final projects = ref.watch(projectsStreamProvider).value ?? const [];

    final allNotes = notesAsync.value ?? const <AcademicNote>[];
    final liveIds = allNotes.map((n) => n.id).toSet();
    _openTabIds.removeWhere((id) => !liveIds.contains(id));

    final activeNote = widget.selectedNoteId != null
        ? allNotes.where((n) => n.id == widget.selectedNoteId).firstOrNull
        : (allNotes.isNotEmpty ? allNotes.first : null);
    _syncEditorFromNote(activeNote);

    // Keep wikilink resolution & mode synced on the single Live Preview controller.
    final resolvedKeys = <String>{
      for (final n in allNotes) ...[
        n.title.toLowerCase(),
        if (n.zettelId != null && n.zettelId!.isNotEmpty)
          n.zettelId!.toLowerCase(),
      ],
    };
    _suppressSelectionCallback = true;
    try {
      _bodyCtrl.resolvedNoteKeys = resolvedKeys;
      _bodyCtrl.livePreviewEnabled = _paneMode == _EditorPaneMode.live;
    } finally {
      _suppressSelectionCallback = false;
    }

    final linkCounts = <String, int>{};
    for (final l in links) {
      linkCounts[l.sourceNoteId] = (linkCounts[l.sourceNoteId] ?? 0) + 1;
      linkCounts[l.targetNoteId] = (linkCounts[l.targetNoteId] ?? 0) + 1;
    }

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.keyO, control: true): () =>
            _showQuickSwitcher(allNotes),
        const SingleActivator(LogicalKeyboardKey.keyO, meta: true): () =>
            _showQuickSwitcher(allNotes),
        const SingleActivator(LogicalKeyboardKey.keyS, control: true): _saveNow,
        const SingleActivator(LogicalKeyboardKey.keyS, meta: true): _saveNow,
        const SingleActivator(LogicalKeyboardKey.keyB, control: true): () =>
            setState(() => _showSidebar = !_showSidebar),
        const SingleActivator(LogicalKeyboardKey.keyB, meta: true): () =>
            setState(() => _showSidebar = !_showSidebar),
        const SingleActivator(LogicalKeyboardKey.keyE, control: true): () =>
            setState(() {
              _paneMode = _paneMode == _EditorPaneMode.read
                  ? _EditorPaneMode.live
                  : _EditorPaneMode.read;
            }),
      },
      child: Focus(
        autofocus: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isDesktop = constraints.maxWidth >= 760;
            final canPinContextPanel = constraints.maxWidth >= 1120;

            if (notesAsync.isLoading) {
              return const Padding(
                padding: EdgeInsets.all(LifeOsTokens.spaceLg),
                child: LoadingSkeleton(height: 220),
              );
            }

            final sidebar = VaultSidebar(
              section: _navSection,
              onSectionChanged: (s) => setState(() => _navSection = s),
              allNotes: allNotes,
              trashedNotes: trashedNotes,
              studySubjects: studySubjects,
              linkCounts: linkCounts,
              activeNoteId: activeNote?.id,
              searchQuery: _query,
              onSearchChanged: (v) => setState(() => _query = v),
              searchController: _searchCtrl,
              typeFilter: _typeFilter,
              onTypeFilterChanged: (t) => setState(() => _typeFilter = t),
              tagFilter: _tagFilter,
              onTagFilterChanged: (t) => setState(() => _tagFilter = t),
              subjectFilter: _subjectFilter,
              onSubjectFilterChanged: (s) => setState(() => _subjectFilter = s),
              onOpenNote: _switchToNote,
              onCreateNote: (t, {subjectId}) =>
                  _createNote(t, subjectId: subjectId),
              onCreateFromTemplate: _createFromTemplate,
              onOpenDailyNote: () => _openOrCreateDailyNote(allNotes),
              onOpenQuickSwitcher: () => _showQuickSwitcher(allNotes),
              onOpenGraphView: widget.onOpenGraphView ?? () {},
              onRestoreNote: _restoreNote,
              onPermanentlyDeleteNote: _confirmPermanentDelete,
              onCollapseSidebar: isDesktop
                  ? () => setState(() => _showSidebar = false)
                  : null,
              isMobile: !isDesktop,
            );

            final editor = activeNote == null
                ? _buildEmptyVault(surfaces, allNotes)
                : _buildEditor(
                    surfaces: surfaces,
                    activeNote: activeNote,
                    allNotes: allNotes,
                    links: links,
                    studySubjects: studySubjects,
                    projects: projects,
                    isCompact: !isDesktop,
                    canPinContextPanel: canPinContextPanel,
                  );

            if (isDesktop) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AnimatedContainer(
                    duration: LifeOsTokens.animNormal,
                    curve: LifeOsTokens.curveStandard,
                    width: _showSidebar ? 252 : 0,
                    clipBehavior: Clip.hardEdge,
                    decoration: const BoxDecoration(),
                    child: _showSidebar
                        ? OverflowBox(
                            alignment: AlignmentDirectional.topStart,
                            minWidth: 252,
                            maxWidth: 252,
                            child: sidebar,
                          )
                        : const SizedBox.shrink(),
                  ),
                  if (_showSidebar)
                    VerticalDivider(width: 1, color: surfaces.subtleBorder),
                  Expanded(child: editor),
                  if (canPinContextPanel &&
                      _showContextPanel &&
                      activeNote != null) ...[
                    // Draggable resize handle
                    MouseRegion(
                      cursor: SystemMouseCursors.resizeColumn,
                      child: GestureDetector(
                        behavior: HitTestBehavior.translucent,
                        onHorizontalDragUpdate: (d) {
                          setState(() {
                            _contextPanelWidth =
                                (_contextPanelWidth - d.delta.dx)
                                    .clamp(220.0, 380.0);
                          });
                        },
                        child: Container(
                          width: 5,
                          color: Colors.transparent,
                          child: Center(
                            child: Container(
                              width: 1,
                              color: surfaces.subtleBorder,
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: _contextPanelWidth,
                      child: VaultContextPanel(
                        activeNote: activeNote,
                        liveBody: _bodyCtrl.text,
                        allNotes: allNotes,
                        links: links,
                        studySubjects: studySubjects,
                        projects: projects,
                        onOpenNote: _switchToNote,
                        onOpenOrCreateWikiLink: (t) =>
                            _openOrCreateWikiLink(t, allNotes),
                        onConvertUnlinkedMention: _convertUnlinkedMention,
                        onTapTag: (tag) => setState(() {
                          _tagFilter = tag;
                          _navSection = VaultNavSection.all;
                          _showSidebar = true;
                        }),
                        onFocusInStudyCenter: () =>
                            context.go(AppDestination.studyCenter.path),
                        onClose: () =>
                            setState(() => _showContextPanel = false),
                      ),
                    ),
                  ],
                ],
              );
            }

            // Mobile / narrow single-pane experience
            if (_showMobileList || activeNote == null) {
              return sidebar;
            }
            return editor;
          },
        ),
      ),
    );
  }

  Widget _buildEmptyVault(
    LifeOsSurfaceColors surfaces,
    List<AcademicNote> allNotes,
  ) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500),
        child: Padding(
          padding: const EdgeInsets.all(LifeOsTokens.spaceXl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: LifeOsTokens.highlightCyan.withValues(alpha: 0.12),
                  borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusLg),
                ),
                child: const Icon(
                  LifeOsIcons.quran,
                  size: 24,
                  color: LifeOsTokens.highlightCyan,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Your Knowledge Workspace',
                style: LifeOsTokens.heading1(
                  color: Theme.of(context).colorScheme.onSurface,
                  size: 21,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Capture lecture notes, derive proofs in LaTeX, connect concepts '
                'with [[wikilinks]], and explore ideas in the Graph View.',
                textAlign: TextAlign.center,
                style: LifeOsTokens.bodySmall(color: surfaces.textMuted),
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  PrimaryButton(
                    icon: LifeOsIcons.calendarSingle,
                    onPressed: () => _openOrCreateDailyNote(allNotes),
                    child: const Text('Today’s Note'),
                  ),
                  SecondaryButton(
                    icon: LifeOsIcons.academic,
                    borderColor:
                        LifeOsTokens.highlightCyan.withValues(alpha: 0.45),
                    foregroundColor: LifeOsTokens.highlightCyan,
                    onPressed: () =>
                        _createFromTemplate(kStudyNoteTemplates.first),
                    child: const Text('Lecture Note'),
                  ),
                  SecondaryButton(
                    icon: LifeOsIcons.add,
                    onPressed: () => _createNote(AcademicNoteType.permanent),
                    child: const Text('Concept'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEditor({
    required LifeOsSurfaceColors surfaces,
    required AcademicNote activeNote,
    required List<AcademicNote> allNotes,
    required List<AcademicNoteLink> links,
    required List<StudySubjectItem> studySubjects,
    required List<ProjectItem> projects,
    required bool isCompact,
    required bool canPinContextPanel,
  }) {
    final validSubjectId = studySubjects.any((s) => s.id == _editingSubjectId)
        ? _editingSubjectId
        : null;
    final currentSubject = validSubjectId != null
        ? studySubjects.where((s) => s.id == validSubjectId).firstOrNull
        : null;
    final backlinkCount =
        links.where((l) => l.targetNoteId == activeNote.id).length;
    final wordCount = ZettelParser.countWords(_bodyCtrl.text);
    final readingMins = ZettelParser.estimateReadingMinutes(_bodyCtrl.text);

    final acMatches = _wikiAutocompleteQuery == null
        ? const <AcademicNote>[]
        : allNotes
            .where(
              (n) =>
                  n.id != activeNote.id &&
                  (_wikiAutocompleteQuery!.isEmpty ||
                      n.title.toLowerCase().contains(
                            _wikiAutocompleteQuery!.toLowerCase(),
                          )),
            )
            .take(6)
            .toList(growable: false);

    final effectiveMode = _paneMode;

    return Container(
      color: surfaces.canvasBackground,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Multi-Tab Bar (calm, slim, Obsidian-inspired)
          Container(
            height: 36,
            color: surfaces.sidebarBackground.withValues(alpha: 0.7),
            child: Row(
              children: [
                if (isCompact)
                  LifeOsIconButton(
                    icon: LifeOsIcons.chevronLeft,
                    tooltip: 'Back to notes',
                    size: 32,
                    iconSize: 15,
                    onPressed: () async {
                      if (_dirty) await _saveNow();
                      setState(() => _showMobileList = true);
                    },
                  )
                else if (!_showSidebar)
                  LifeOsIconButton(
                    icon: LifeOsIcons.panelOpen,
                    tooltip: 'Open sidebar (Ctrl+B)',
                    size: 32,
                    iconSize: 15,
                    color: surfaces.textMuted,
                    onPressed: () => setState(() => _showSidebar = true),
                  ),
                Expanded(
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final tabId in _openTabIds)
                        Builder(
                          builder: (context) {
                            final note = allNotes
                                .where((n) => n.id == tabId)
                                .firstOrNull;
                            if (note == null) return const SizedBox.shrink();
                            final isActive = tabId == activeNote.id;
                            return GestureDetector(
                              onTap: () => _switchToNote(tabId),
                              child: Container(
                                constraints:
                                    const BoxConstraints(maxWidth: 196),
                                padding: const EdgeInsetsDirectional.fromSTEB(
                                  12,
                                  0,
                                  6,
                                  0,
                                ),
                                decoration: BoxDecoration(
                                  color: isActive
                                      ? surfaces.canvasBackground
                                      : Colors.transparent,
                                  border: Border(
                                    right: BorderSide(
                                      color: surfaces.subtleBorder,
                                    ),
                                    top: BorderSide(
                                      color: isActive
                                          ? note.noteType.color
                                          : Colors.transparent,
                                      width: 2,
                                    ),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 5.5,
                                      height: 5.5,
                                      decoration: BoxDecoration(
                                        color: note.noteType.color,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 7),
                                    Flexible(
                                      child: Text(
                                        note.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: LifeOsTokens.caption(
                                          color: isActive
                                              ? Theme.of(context)
                                                  .colorScheme
                                                  .onSurface
                                              : surfaces.textMuted,
                                          size: 11.4,
                                          weight: isActive
                                              ? LifeOsTokens.weightMedium
                                              : LifeOsTokens.weightRegular,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 5),
                                    InkWell(
                                      onTap: () => _closeTab(tabId, allNotes),
                                      borderRadius: BorderRadius.circular(4),
                                      child: Padding(
                                        padding: const EdgeInsets.all(2),
                                        child: Icon(
                                          LifeOsIcons.close,
                                          size: 10.5,
                                          color: surfaces.textMuted,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ),
                LifeOsIconButton(
                  icon: LifeOsIcons.add,
                  tooltip: 'New note',
                  size: 32,
                  iconSize: 14,
                  color: surfaces.textMuted,
                  onPressed: () => _createNote(AcademicNoteType.permanent),
                ),
                LifeOsIconButton(
                  icon: LifeOsIcons.info,
                  tooltip: 'Toggle context panel',
                  size: 32,
                  iconSize: 14,
                  color: (canPinContextPanel && _showContextPanel)
                      ? LifeOsTokens.highlightCyan
                      : surfaces.textMuted,
                  onPressed: () {
                    if (canPinContextPanel) {
                      setState(() => _showContextPanel = !_showContextPanel);
                    } else {
                      _openContextBottomSheet(
                        activeNote: activeNote,
                        allNotes: allNotes,
                        links: links,
                        studySubjects: studySubjects,
                        projects: projects,
                      );
                    }
                  },
                ),
              ],
            ),
          ),
          Divider(height: 1, color: surfaces.subtleBorder),

          // Slim Action / Breadcrumb Bar
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(18, 7, 12, 7),
            child: Row(
              children: [
                // Breadcrumbs: Vault / Subject / Type
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        Text(
                          'Vault',
                          style: LifeOsTokens.caption(
                            color: surfaces.textMuted,
                            size: 11.2,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 5),
                          child: Text(
                            '/',
                            style: LifeOsTokens.caption(
                              color: surfaces.textMuted.withValues(alpha: 0.5),
                              size: 11,
                            ),
                          ),
                        ),
                        DropdownButtonHideUnderline(
                          child: DropdownButton<String?>(
                            value: validSubjectId,
                            isDense: true,
                            hint: Text(
                              'Inbox',
                              style: LifeOsTokens.caption(
                                color: surfaces.textMuted,
                                size: 11.2,
                              ),
                            ),
                            style: LifeOsTokens.caption(
                              color: currentSubject != null
                                  ? parseHexColor(currentSubject.colorHex)
                                  : surfaces.textMuted,
                              size: 11.2,
                              weight: LifeOsTokens.weightMedium,
                            ),
                            items: [
                              const DropdownMenuItem<String?>(
                                value: null,
                                child: Text('Inbox'),
                              ),
                              for (final s in studySubjects)
                                DropdownMenuItem<String?>(
                                  value: s.id,
                                  child: Text(s.name),
                                ),
                            ],
                            onChanged: (v) {
                              setState(() => _editingSubjectId = v);
                              _saveNow();
                            },
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Text(
                            '/',
                            style: LifeOsTokens.caption(
                              color: surfaces.textMuted.withValues(alpha: 0.5),
                              size: 11,
                            ),
                          ),
                        ),
                        DropdownButtonHideUnderline(
                          child: DropdownButton<AcademicNoteType>(
                            value: _editingType,
                            isDense: true,
                            style: LifeOsTokens.caption(
                              color: _editingType.color,
                              size: 11.2,
                              weight: LifeOsTokens.weightMedium,
                            ),
                            items: [
                              for (final t in AcademicNoteType.values)
                                DropdownMenuItem(
                                  value: t,
                                  child: Text(t.label),
                                ),
                            ],
                            onChanged: (v) {
                              if (v != null) {
                                setState(() => _editingType = v);
                                _saveNow();
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Undo / Redo (doc-level in Live mode, native in Source mode)
                if (effectiveMode != _EditorPaneMode.read)
                  ValueListenableBuilder<UndoHistoryValue>(
                    valueListenable: _undoCtrl,
                    builder: (_, undoVal, _) {
                      final canUndo = effectiveMode == _EditorPaneMode.live
                          ? _docUndoStack.isNotEmpty
                          : undoVal.canUndo;
                      final canRedo = effectiveMode == _EditorPaneMode.live
                          ? _docRedoStack.isNotEmpty
                          : undoVal.canRedo;
                      return TextFieldTapRegion(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            LifeOsIconButton(
                              icon: LifeOsIcons.arrowLeft,
                              tooltip: 'Undo (Ctrl+Z)',
                              size: 26,
                              iconSize: 13.5,
                              color: canUndo
                                  ? surfaces.textMuted
                                  : surfaces.textMuted.withValues(alpha: 0.3),
                              onPressed: canUndo ? _docUndo : null,
                            ),
                            LifeOsIconButton(
                              icon: LifeOsIcons.arrowRight,
                              tooltip: 'Redo (Ctrl+Shift+Z)',
                              size: 26,
                              iconSize: 13.5,
                              color: canRedo
                                  ? surfaces.textMuted
                                  : surfaces.textMuted.withValues(alpha: 0.3),
                              onPressed: canRedo ? _docRedo : null,
                            ),
                            const SizedBox(width: 4),
                          ],
                        ),
                      );
                    },
                  ),

                // Mode switcher (Live Preview / Source / Read) — single surface
                Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: surfaces.sidebarBackground,
                    borderRadius:
                        LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
                    border: Border.all(color: surfaces.subtleBorder),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final m in _EditorPaneMode.values)
                        InkWell(
                          onTap: () => setState(() => _paneMode = m),
                          borderRadius: BorderRadius.circular(5),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3.5,
                            ),
                            decoration: BoxDecoration(
                              color: effectiveMode == m
                                  ? surfaces.cardElevated
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              switch (m) {
                                _EditorPaneMode.live => 'Live',
                                _EditorPaneMode.source => 'Source',
                                _EditorPaneMode.read => 'Read',
                              },
                              style: LifeOsTokens.caption(
                                color: effectiveMode == m
                                    ? Theme.of(context).colorScheme.onSurface
                                    : surfaces.textMuted,
                                size: 11,
                                weight: effectiveMode == m
                                    ? LifeOsTokens.weightMedium
                                    : LifeOsTokens.weightRegular,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                LifeOsIconButton(
                  icon: LifeOsIcons.star,
                  tooltip: _isPinned ? 'Remove favorite' : 'Add to favorites',
                  size: 28,
                  iconSize: 14,
                  color: _isPinned ? LifeOsTokens.warning : surfaces.textMuted,
                  onPressed: () {
                    setState(() => _isPinned = !_isPinned);
                    _saveNow();
                  },
                ),
                PopupMenuButton<String>(
                  tooltip: 'More actions',
                  icon: Icon(
                    LifeOsIcons.more,
                    size: 15,
                    color: surfaces.textMuted,
                  ),
                  onSelected: (action) async {
                    switch (action) {
                      case 'copy_md':
                        await Clipboard.setData(
                          ClipboardData(
                            text: '# ${_titleCtrl.text}\n\n${_bodyCtrl.text}',
                          ),
                        );
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Markdown copied')),
                          );
                        }
                      case 'copy_link':
                        await Clipboard.setData(
                          ClipboardData(text: '[[${_titleCtrl.text}]]'),
                        );
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Wikilink copied')),
                          );
                        }
                      case 'toggle_fmt':
                        setState(
                          () => _showFormattingBar = !_showFormattingBar,
                        );
                      case 'toggle_cite':
                        setState(
                          () => _showCitationField = !_showCitationField,
                        );
                      case 'duplicate':
                        await _duplicateNote(activeNote);
                      case 'study_center':
                        if (mounted) {
                          context.go(AppDestination.studyCenter.path);
                        }
                      case 'trash':
                        await _confirmMoveToTrash(activeNote);
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'copy_md',
                      child: _MenuItemLabel(LifeOsIcons.copy, 'Copy Markdown'),
                    ),
                    const PopupMenuItem(
                      value: 'copy_link',
                      child:
                          _MenuItemLabel(LifeOsIcons.link, 'Copy [[wikilink]]'),
                    ),
                    PopupMenuItem(
                      value: 'toggle_fmt',
                      child: _MenuItemLabel(
                        LifeOsIcons.sliders,
                        _showFormattingBar
                            ? 'Hide formatting bar'
                            : 'Show formatting bar',
                      ),
                    ),
                    PopupMenuItem(
                      value: 'toggle_cite',
                      child: _MenuItemLabel(
                        LifeOsIcons.resource,
                        _showCitationField
                            ? 'Hide source citation'
                            : 'Add / edit citation',
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'duplicate',
                      child: _MenuItemLabel(LifeOsIcons.file, 'Duplicate note'),
                    ),
                    const PopupMenuItem(
                      value: 'study_center',
                      child: _MenuItemLabel(
                        LifeOsIcons.timer,
                        'Focus in Study Center',
                      ),
                    ),
                    const PopupMenuDivider(),
                    const PopupMenuItem(
                      value: 'trash',
                      child: _MenuItemLabel(
                        LifeOsIcons.delete,
                        'Move to Trash',
                        color: LifeOsTokens.error,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Optional minimalist formatting toolbar (visible only while editing)
          if (_showFormattingBar && effectiveMode != _EditorPaneMode.read)
            TextFieldTapRegion(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: surfaces.subtleBorder),
                    bottom: BorderSide(color: surfaces.subtleBorder),
                  ),
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _FmtBtn('H1', () => _insertAtCursor('# ')),
                      _FmtBtn('H2', () => _insertAtCursor('## ')),
                      _FmtBtn('H3', () => _insertAtCursor('### ')),
                      _FmtSep(),
                      _FmtBtn('B', () => _insertAtCursor('**', '**')),
                      _FmtBtn('I', () => _insertAtCursor('*', '*')),
                      _FmtBtn('~~S~~', () => _insertAtCursor('~~', '~~')),
                      _FmtBtn('==Hi==', () => _insertAtCursor('==', '==')),
                      _FmtSep(),
                      _FmtBtn('[[Link]]', () => _insertAtCursor('[[', ']]')),
                      _FmtBtn('- [ ]', () => _insertAtCursor('- [ ] ')),
                      _FmtBtn('Quote', () => _insertAtCursor('> ')),
                      _FmtBtn(
                        'Callout',
                        () => _insertAtCursor('> [!NOTE] Title\n> '),
                      ),
                      _FmtBtn(
                        'Table',
                        () => _insertAtCursor(
                          '| Column A | Column B |\n| --- | --- |\n| Value 1 | Value 2 |',
                        ),
                      ),
                      _FmtSep(),
                      _FmtBtn(r'$x$', () => _insertAtCursor(r'$', r'$')),
                      _FmtBtn(
                        r'$$…$$',
                        () => _insertAtCursor('\$\$\n', '\n\$\$'),
                      ),
                      _FmtBtn('Code', () => _insertAtCursor('```\n', '\n```')),
                    ],
                  ),
                ),
              ),
            ),

          // Live inline `[[` autocomplete strip
          if (_wikiAutocompleteQuery != null && acMatches.isNotEmpty)
            TextFieldTapRegion(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                decoration: BoxDecoration(
                  color: LifeOsTokens.highlightCyan.withValues(alpha: 0.09),
                  border: Border(
                    bottom: BorderSide(
                      color: LifeOsTokens.highlightCyan.withValues(alpha: 0.3),
                    ),
                  ),
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      const Icon(
                        LifeOsIcons.link,
                        size: 12,
                        color: LifeOsTokens.highlightCyan,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Link note:',
                        style: LifeOsTokens.caption(
                          color: LifeOsTokens.highlightCyan,
                          size: 11,
                        ),
                      ),
                      const SizedBox(width: 8),
                      for (final m in acMatches)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ActionChip(
                            visualDensity: VisualDensity.compact,
                            avatar: Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: m.noteType.color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            label: Text(
                              m.title,
                              style: const TextStyle(fontSize: 11),
                            ),
                            onPressed: () => _completeWikiLink(m.title),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),

          // Context-aware Live Preview strip (checkbox toggle, link jump, live LaTeX preview)
          if (effectiveMode == _EditorPaneMode.live)
            _buildLiveContextBar(surfaces, allNotes),

          // Main Single-Surface Writing / Reading Area
          Expanded(
            child: switch (effectiveMode) {
              _EditorPaneMode.read => SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: isCompact ? 18 : 36,
                    vertical: 22,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 740),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildDocumentHeader(
                            surfaces,
                            activeNote,
                            readOnly: true,
                          ),
                          const SizedBox(height: 18),
                          ZettelMarkdownPreview(
                            content: _bodyCtrl.text,
                            allNotes: allNotes,
                            onTapWikiLink: (t) =>
                                _openOrCreateWikiLink(t, allNotes),
                            onToggleCheckbox: _toggleCheckboxLine,
                            onTapTag: (tag) => setState(() {
                              _tagFilter = tag;
                              _navSection = VaultNavSection.all;
                              _showSidebar = true;
                            }),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              _EditorPaneMode.live => SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: isCompact ? 18 : 36,
                    vertical: 22,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 740),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildDocumentHeader(surfaces, activeNote),
                          const SizedBox(height: 18),
                          LiveBlockEditor(
                            key: _liveEditorKey,
                            markdown: _bodyCtrl.text,
                            allNotes: allNotes,
                            resolvedNoteKeys: _bodyCtrl.resolvedNoteKeys,
                            onChanged: _applyBodyText,
                            onTapWikiLink: (t) =>
                                _openOrCreateWikiLink(t, allNotes),
                            onTapTag: (tag) => setState(() {
                              _tagFilter = tag;
                              _navSection = VaultNavSection.all;
                              _showSidebar = true;
                            }),
                            onActiveControllerChanged: (ctrl) {
                              if (mounted) {
                                setState(() => _activeBlockCtrl = ctrl);
                              }
                            },
                            onActiveSelectionChanged: _handleBodySelectionChanged,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              _EditorPaneMode.source => SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: isCompact ? 18 : 40,
                    vertical: 22,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 740),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildDocumentHeader(surfaces, activeNote),
                          const SizedBox(height: 16),
                          _buildMarkdownInput(
                            surfaces: surfaces,
                            livePreview: false,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            },
          ),

          // Quiet Bottom Status Bar
          Container(
            height: 26,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: surfaces.sidebarBackground.withValues(alpha: 0.72),
              border: Border(top: BorderSide(color: surfaces.subtleBorder)),
            ),
            child: Row(
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _dirty ? LifeOsTokens.warning : LifeOsTokens.success,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  _saving ? 'Saving…' : (_dirty ? 'Editing' : 'Saved'),
                  style: LifeOsTokens.caption(
                    color: surfaces.textMuted,
                    size: 10.5,
                  ),
                ),
                if (activeNote.zettelId != null &&
                    activeNote.zettelId!.isNotEmpty) ...[
                  const SizedBox(width: 12),
                  Text(
                    activeNote.zettelId!,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 9.8,
                      color: surfaces.textMuted.withValues(alpha: 0.75),
                    ),
                  ),
                ],
                const Spacer(),
                Text(
                  isCompact
                      ? '$wordCount w · $backlinkCount links'
                      : '$backlinkCount backlinks  ·  $wordCount words  ·  ~${readingMins}m read',
                  style: LifeOsTokens.caption(
                    color: surfaces.textMuted,
                    size: 10.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDocumentHeader(
    LifeOsSurfaceColors surfaces,
    AcademicNote activeNote, {
    bool readOnly = false,
  }) {
    final modified = _relativeModified(activeNote.updatedAt);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (readOnly)
          SelectableText(
            _titleCtrl.text.isEmpty ? 'Untitled note' : _titleCtrl.text,
            style: LifeOsTokens.displayLarge(
              color: Theme.of(context).colorScheme.onSurface,
              size: 27,
              letterSpacing: -0.6,
            ),
          )
        else
          TextField(
            controller: _titleCtrl,
            style: LifeOsTokens.displayLarge(
              color: Theme.of(context).colorScheme.onSurface,
              size: 26,
              letterSpacing: -0.55,
            ),
            decoration: const InputDecoration(
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              isDense: true,
              contentPadding: EdgeInsets.zero,
              hintText: 'Note title...',
            ),
            onChanged: (_) => _scheduleSave(),
          ),
        if (_showCitationField) ...[
          const SizedBox(height: 8),
          TextField(
            controller: _sourceCtrl,
            readOnly: readOnly,
            style: LifeOsTokens.caption(
              color: LifeOsTokens.highlightCyan,
              size: 12,
            ),
            decoration: const InputDecoration(
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              isDense: true,
              contentPadding: EdgeInsets.zero,
              prefixIcon: Icon(
                LifeOsIcons.resource,
                size: 13,
                color: LifeOsTokens.highlightCyan,
              ),
              prefixIconConstraints:
                  BoxConstraints(minWidth: 20, minHeight: 16),
              hintText: 'Source citation (book, paper, DOI, URL)...',
            ),
            onChanged: (_) => _scheduleSave(),
          ),
        ],
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 5,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final tag in _editingTags)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: LifeOsTokens.secondary.withValues(alpha: 0.12),
                  borderRadius: LifeOsTokens.borderRadius(4),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '#$tag',
                      style: LifeOsTokens.caption(
                        color: LifeOsTokens.secondary,
                        size: 10.8,
                      ),
                    ),
                    if (!readOnly) ...[
                      const SizedBox(width: 4),
                      InkWell(
                        onTap: () {
                          setState(() {
                            _editingTags =
                                _editingTags.where((t) => t != tag).toList();
                          });
                          _saveNow();
                        },
                        child: const Icon(
                          LifeOsIcons.close,
                          size: 10,
                          color: LifeOsTokens.secondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            if (!readOnly)
              SizedBox(
                width: 84,
                child: TextField(
                  controller: _tagInputCtrl,
                  style: LifeOsTokens.caption(
                    color: surfaces.textMuted,
                    size: 11,
                  ),
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(vertical: 3),
                    hintText: '+ add tag',
                  ),
                  onSubmitted: (val) {
                    final clean =
                        val.trim().toLowerCase().replaceFirst('#', '');
                    if (clean.isNotEmpty && !_editingTags.contains(clean)) {
                      setState(() {
                        _editingTags = [..._editingTags, clean]..sort();
                      });
                      _saveNow();
                    }
                    _tagInputCtrl.clear();
                  },
                ),
              ),
            Text(
              '·  Modified $modified',
              style: LifeOsTokens.caption(
                color: surfaces.textMuted,
                size: 11,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Divider(height: 1, color: surfaces.subtleBorder),
      ],
    );
  }

  Widget _buildLiveContextBar(
    LifeOsSurfaceColors surfaces,
    List<AcademicNote> allNotes,
  ) {
    final ctrl = _activeBlockCtrl;
    if (ctrl == null) return const SizedBox.shrink();
    final sel = ctrl.selection;
    if (!sel.isValid) return const SizedBox.shrink();
    final offset = sel.baseOffset.clamp(0, ctrl.text.length);
    final doc = ctrl.document;
    final activeBlock = doc.blockAtOffset(offset);
    final activeGroup = doc.groupAtOffset(offset);
    final activeToken = ctrl.activeInlineToken();

    Widget? content;

    if (activeToken?.kind == LiveInlineKind.wikiLink) {
      final token = activeToken!;
      content = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            token.exists ? LifeOsIcons.link : LifeOsIcons.add,
            size: 12.5,
            color: token.exists
                ? LifeOsTokens.highlightCyan
                : LifeOsTokens.secondary,
          ),
          const SizedBox(width: 6),
          Text(
            token.exists
                ? 'Linked note: ${token.target}'
                : 'Unresolved link: ${token.target}',
            style: LifeOsTokens.caption(
              color: surfaces.textMuted,
              size: 11,
            ),
          ),
          const SizedBox(width: 10),
          InkWell(
            onTap: () => _openOrCreateWikiLink(token.target, allNotes),
            borderRadius: BorderRadius.circular(4),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: Text(
                token.exists ? 'Open note' : 'Create note',
                style: LifeOsTokens.caption(
                  color: token.exists
                      ? LifeOsTokens.highlightCyan
                      : LifeOsTokens.secondary,
                  size: 11,
                  weight: LifeOsTokens.weightMedium,
                ),
              ),
            ),
          ),
        ],
      );
    } else if (activeToken?.kind == LiveInlineKind.markdownLink) {
      final url = activeToken!.target;
      content = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            LifeOsIcons.externalLink,
            size: 12,
            color: LifeOsTokens.highlightCyan,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              url,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: LifeOsTokens.caption(color: surfaces.textMuted, size: 11),
            ),
          ),
          const SizedBox(width: 8),
          InkWell(
            onTap: () {
              Clipboard.setData(ClipboardData(text: url));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Link URL copied')),
              );
            },
            child: Text(
              'Copy URL',
              style: LifeOsTokens.caption(
                color: LifeOsTokens.highlightCyan,
                size: 11,
                weight: LifeOsTokens.weightMedium,
              ),
            ),
          ),
        ],
      );
    } else if (activeToken?.kind == LiveInlineKind.inlineMath) {
      final preview = ZettelParser.formatLatexPreview(activeToken!.target);
      content = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'LaTeX',
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 10,
              color: LifeOsTokens.success,
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              '= $preview',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 12,
                color: LifeOsTokens.success,
              ),
            ),
          ),
        ],
      );
    } else if (activeGroup?.kind == LiveBlockKind.mathBlock &&
        activeGroup!.tex.isNotEmpty) {
      final preview = ZettelParser.formatLatexPreview(activeGroup.tex);
      content = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Equation Preview',
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 10,
              color: LifeOsTokens.success,
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              preview,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 12.2,
                color: LifeOsTokens.success,
              ),
            ),
          ),
        ],
      );
    } else if (activeBlock?.kind == LiveBlockKind.checkbox) {
      final cb = activeBlock!;
      content = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            cb.checked ? LifeOsIcons.completed : LifeOsIcons.circle,
            size: 13,
            color: cb.checked
                ? LifeOsTokens.success
                : LifeOsTokens.highlightCyan,
          ),
          const SizedBox(width: 6),
          InkWell(
            onTap: () {
              ctrl.toggleCheckbox(cb);
              _scheduleSave();
            },
            child: Text(
              cb.checked ? 'Mark incomplete' : 'Mark complete',
              style: LifeOsTokens.caption(
                color: cb.checked
                    ? LifeOsTokens.success
                    : LifeOsTokens.highlightCyan,
                size: 11,
                weight: LifeOsTokens.weightMedium,
              ),
            ),
          ),
        ],
      );
    }

    if (content == null) return const SizedBox.shrink();

    return TextFieldTapRegion(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
        decoration: BoxDecoration(
          color: surfaces.sidebarBackground.withValues(alpha: 0.65),
          border: Border(bottom: BorderSide(color: surfaces.subtleBorder)),
        ),
        child: content,
      ),
    );
  }

  Widget _buildMarkdownInput({
    required LifeOsSurfaceColors surfaces,
    required bool livePreview,
  }) {
    final baseStyle = TextStyle(
      fontFamily: livePreview ? null : 'monospace',
      fontSize: livePreview ? 15.0 : 13.4,
      height: livePreview ? 1.72 : 1.68,
      color: Theme.of(context).colorScheme.onSurface,
    );

    final field = TextField(
      controller: _bodyCtrl,
      undoController: _undoCtrl,
      maxLines: null,
      minLines: 22,
      textAlignVertical: TextAlignVertical.top,
      style: baseStyle,
      cursorColor: LifeOsTokens.highlightCyan,
      decoration: const InputDecoration(
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        contentPadding: EdgeInsets.zero,
        hintText:
            'Start writing…\n\n'
            'Markdown formats inline as you write:\n'
            '• **bold**, *italic*, ~~strike~~, ==highlight==\n'
            '• # Headings (H1–H6), - [ ] Checklists, > Callouts\n'
            '• [[wikilinks]], \$E = mc^2\$ or \$\$equations\$\$, | tables |',
      ),
      onChanged: (_) {
        _detectWikiAutocomplete();
        _scheduleSave();
      },
    );

    if (!livePreview) return field;

    final span = _bodyCtrl.buildTextSpan(
      context: context,
      style: baseStyle,
      withComposing: false,
    );

    return LayoutBuilder(
      builder: (context, constraints) => Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: LiveBlockBackdropPainter(
                  span: span,
                  groups: _bodyCtrl.document.groups,
                  textDirection: Directionality.of(context),
                  surfaces: surfaces,
                ),
              ),
            ),
          ),
          field,
        ],
      ),
    );
  }
}

class _MenuItemLabel extends StatelessWidget {
  const _MenuItemLabel(this.icon, this.label, {this.color});

  final IconData icon;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 10),
        Text(label, style: TextStyle(fontSize: 12.5, color: color)),
      ],
    );
  }
}

class _FmtSep extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 14,
      margin: const EdgeInsets.symmetric(horizontal: 6),
      color: LifeOsSurfaceColors.of(context).subtleBorder,
    );
  }
}

class _FmtBtn extends StatelessWidget {
  const _FmtBtn(this.label, this.onTap);

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: 2),
      child: InkWell(
        onTap: onTap,
        borderRadius: LifeOsTokens.borderRadius(4),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
          child: Text(
            label,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 10.6,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ).copyWith(
              color: surfaces.textMuted.withValues(alpha: 0.95),
            ),
          ),
        ),
      ),
    );
  }
}
