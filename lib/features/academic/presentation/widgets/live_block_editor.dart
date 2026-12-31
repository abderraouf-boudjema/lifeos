import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_theme.dart';
import '../../domain/academic_note_models.dart';
import '../../domain/live_block_splitter.dart';
import 'live_preview_controller.dart';
import 'zettel_markdown_preview.dart';

/// Read-identical Obsidian-style Live Preview editor.
///
/// Every **inactive** block is rendered verbatim with [ZettelMarkdownPreview],
/// guaranteeing zero visual difference between **Live** and **Read** modes
/// (real tables, formatted LaTeX math cards with Symbols/Raw TeX toggle,
/// code blocks with Copy button, callouts with icons, real checkboxes,
/// clickable `[[wikilinks]]`, `#tag` badges, bullet dots, and dividers).
///
/// Clicking any block swaps ONLY that block inline into an auto-focused
/// borderless `TextField` powered by [LivePreviewTextEditingController].
/// Pressing `Escape` or clicking outside commits and renders it right back
/// into identical Read output while keeping canonical raw Markdown lossless.
class LiveBlockEditor extends StatefulWidget {
  const LiveBlockEditor({
    super.key,
    required this.markdown,
    required this.allNotes,
    required this.resolvedNoteKeys,
    required this.onChanged,
    required this.onTapWikiLink,
    this.onTapTag,
    this.onActiveControllerChanged,
    this.onActiveSelectionChanged,
    this.onToggleCheckboxLine,
  });

  final String markdown;
  final List<AcademicNote> allNotes;
  final Set<String> resolvedNoteKeys;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onTapWikiLink;
  final ValueChanged<String>? onTapTag;

  /// Notifies the parent Vault toolbar/autocomplete which block controller is active.
  final ValueChanged<LivePreviewTextEditingController?>?
      onActiveControllerChanged;

  /// Called when cursor moves inside the active block (for `[[` autocomplete / context bar).
  final VoidCallback? onActiveSelectionChanged;

  /// Optional external checkbox handler; defaults to updating [markdown] directly.
  final ValueChanged<int>? onToggleCheckboxLine;

  @override
  State<LiveBlockEditor> createState() => LiveBlockEditorState();
}

class LiveBlockEditorState extends State<LiveBlockEditor> {
  final _blockFocus = FocusNode();
  final _blockCtrl = LivePreviewTextEditingController();

  int? _editingIndex;
  List<EditableBlockSlice> _slices = const [];
  String _lastSyncedMarkdown = '';
  bool _suppressListener = false;

  @override
  void initState() {
    super.initState();
    _syncSlices(widget.markdown);
    _blockCtrl.resolvedNoteKeys = widget.resolvedNoteKeys;
    _blockCtrl.addListener(_onBlockControllerChanged);
    _blockFocus.addListener(_onFocusChanged);
  }

  @override
  void didUpdateWidget(covariant LiveBlockEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    _blockCtrl.resolvedNoteKeys = widget.resolvedNoteKeys;

    if (widget.markdown != _lastSyncedMarkdown) {
      // External update (e.g., switched note, Undo/Redo, toolbar insert, checkbox toggle).
      final wasEditing = _editingIndex;
      _syncSlices(widget.markdown);
      if (wasEditing != null && wasEditing < _slices.length) {
        final slice = _slices[wasEditing];
        if (_blockCtrl.text != slice.raw) {
          _suppressListener = true;
          try {
            final safeOffset =
                _blockCtrl.selection.baseOffset.clamp(0, slice.raw.length);
            _blockCtrl.value = TextEditingValue(
              text: slice.raw,
              selection: TextSelection.collapsed(offset: safeOffset),
            );
          } finally {
            _suppressListener = false;
          }
        }
      } else {
        _exitEdit(notify: false);
      }
    }
  }

  @override
  void dispose() {
    _blockCtrl.removeListener(_onBlockControllerChanged);
    _blockFocus.removeListener(_onFocusChanged);
    _blockFocus.dispose();
    _blockCtrl.dispose();
    super.dispose();
  }

  void _syncSlices(String markdown) {
    _lastSyncedMarkdown = markdown;
    _slices = LiveBlockSplitter.split(markdown);
  }

  void _onBlockControllerChanged() {
    if (_suppressListener) return;
    final idx = _editingIndex;
    if (idx != null && idx < _slices.length) {
      final current = _slices[idx];
      if (_blockCtrl.text != current.raw) {
        final nextMarkdown =
            LiveBlockSplitter.replaceSlice(_slices, idx, _blockCtrl.text);
        _lastSyncedMarkdown = nextMarkdown;
        // Keep slice bounds consistent for subsequent edits without losing _editingIndex.
        final diff = _blockCtrl.text.length - current.raw.length;
        final updated = List<EditableBlockSlice>.from(_slices);
        updated[idx] = EditableBlockSlice(
          index: current.index,
          startLine: current.startLine,
          endLine: current.endLine,
          startOffset: current.startOffset,
          endOffset: current.endOffset + diff,
          raw: _blockCtrl.text,
          isBlank: _blockCtrl.text.trim().isEmpty,
        );
        _slices = updated;
        widget.onChanged(nextMarkdown);
      }
    }
    widget.onActiveSelectionChanged?.call();
  }

  void _onFocusChanged() {
    if (!_blockFocus.hasFocus && _editingIndex != null) {
      _exitEdit();
    }
  }

  /// Opens the block at [index] for inline editing.
  void editBlock(int index, {bool placeAtEnd = true}) {
    if (index < 0 || index >= _slices.length) return;
    // Re-split cleanly before starting a fresh edit session so offsets match 1:1.
    _syncSlices(widget.markdown);
    if (index >= _slices.length) index = _slices.length - 1;
    final slice = _slices[index];

    _suppressListener = true;
    try {
      _blockCtrl.value = TextEditingValue(
        text: slice.raw,
        selection: TextSelection.collapsed(
          offset: placeAtEnd ? slice.raw.length : 0,
        ),
      );
    } finally {
      _suppressListener = false;
    }

    setState(() => _editingIndex = index);
    widget.onActiveControllerChanged?.call(_blockCtrl);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _editingIndex == index) {
        _blockFocus.requestFocus();
      }
    });
  }

  /// Appends a fresh line/block at the bottom and focuses it immediately.
  void appendAndEditNewBlock() {
    final trimmedRight = widget.markdown;
    if (trimmedRight.isEmpty) {
      _syncSlices('');
      editBlock(0);
      return;
    }
    final needsExtraLine = !trimmedRight.endsWith('\n\n');
    final appended = trimmedRight.endsWith('\n')
        ? (needsExtraLine ? '$trimmedRight\n' : trimmedRight)
        : '$trimmedRight\n\n';
    _syncSlices(appended);
    widget.onChanged(appended);
    editBlock(_slices.length - 1);
  }

  /// Exits inline block editing back to pixel-identical Read rendering.
  void exitEditing() => _exitEdit();

  void _exitEdit({bool notify = true}) {
    if (_editingIndex == null) return;
    // Re-split cleanly so multi-line edits or newly inserted blocks split properly.
    _syncSlices(_lastSyncedMarkdown);
    if (mounted) {
      setState(() => _editingIndex = null);
    } else {
      _editingIndex = null;
    }
    if (notify) {
      widget.onActiveControllerChanged?.call(null);
    }
  }

  /// Inserts formatting directly into the currently active block (or appends).
  void insertFormatting(String before, [String after = '']) {
    if (_editingIndex == null) {
      final appended = widget.markdown.isEmpty
          ? '$before$after'
          : '${widget.markdown}\n\n$before$after';
      _syncSlices(appended);
      widget.onChanged(appended);
      editBlock(_slices.length - 1);
      final targetPos = _blockCtrl.text.length - after.length;
      _blockCtrl.selection = TextSelection.collapsed(
        offset: targetPos.clamp(0, _blockCtrl.text.length),
      );
      return;
    }
    final text = _blockCtrl.text;
    final sel = _blockCtrl.selection;
    final start = sel.isValid ? sel.start : text.length;
    final end = sel.isValid ? sel.end : text.length;
    final selected = text.substring(start, end);
    final replacement = '$before$selected$after';
    _blockCtrl.value = TextEditingValue(
      text: text.replaceRange(start, end, replacement),
      selection: TextSelection.collapsed(
        offset: start + before.length + selected.length,
      ),
    );
    _blockFocus.requestFocus();
  }

  void _toggleCheckboxInSlice(EditableBlockSlice slice, int localLineIdx) {
    if (widget.onToggleCheckboxLine != null) {
      widget.onToggleCheckboxLine!(slice.startLine + localLineIdx);
      return;
    }
    final lines = slice.raw.split('\n');
    if (localLineIdx < 0 || localLineIdx >= lines.length) return;
    final line = lines[localLineIdx];
    if (line.contains('[ ]')) {
      lines[localLineIdx] = line.replaceFirst('[ ]', '[x]');
    } else if (line.contains('[x]')) {
      lines[localLineIdx] = line.replaceFirst('[x]', '[ ]');
    } else if (line.contains('[X]')) {
      lines[localLineIdx] = line.replaceFirst('[X]', '[ ]');
    }
    final next = LiveBlockSplitter.replaceSlice(
      _slices,
      slice.index,
      lines.join('\n'),
    );
    _syncSlices(next);
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final isEmptyDoc = widget.markdown.trim().isEmpty && _editingIndex == null;

    if (isEmptyDoc) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => editBlock(0),
        child: MouseRegion(
          cursor: SystemMouseCursors.text,
          child: Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 240),
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'Click anywhere to start writing…\n\n'
              'Type Markdown (# headings, **bold**, - [ ] tasks, > [!NOTE] callouts, '
              '| tables |, [[wikilinks]], \$LaTeX\$ or \$\$blocks\$\$). '
              'Blocks render exactly like Read mode the moment you finish editing them.',
              style: LifeOsTokens.bodyMedium(color: surfaces.textMuted)
                  .copyWith(height: 1.68),
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (int i = 0; i < _slices.length; i++)
          _editingIndex == i
              ? _buildEditingBlock(surfaces, i)
              : _buildRenderedBlock(_slices[i]),

        // Generous clickable area beneath the note so typing new blocks feels effortless.
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: appendAndEditNewBlock,
          child: const MouseRegion(
            cursor: SystemMouseCursors.text,
            child: SizedBox(height: 220),
          ),
        ),
      ],
    );
  }

  Widget _buildRenderedBlock(EditableBlockSlice slice) {
    if (slice.isBlank) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => editBlock(slice.index),
        child: const MouseRegion(
          cursor: SystemMouseCursors.text,
          child: SizedBox(height: 10),
        ),
      );
    }

    return MouseRegion(
      cursor: SystemMouseCursors.text,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => editBlock(slice.index),
        child: ZettelMarkdownPreview(
          content: slice.raw,
          allNotes: widget.allNotes,
          onTapWikiLink: widget.onTapWikiLink,
          onTapTag: widget.onTapTag,
          onToggleCheckbox: (localIdx) =>
              _toggleCheckboxInSlice(slice, localIdx),
        ),
      ),
    );
  }

  Widget _buildEditingBlock(LifeOsSurfaceColors surfaces, int index) {
    final baseStyle = TextStyle(
      fontSize: 14.5,
      height: 1.66,
      color: Theme.of(context).colorScheme.onSurface,
    );

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): _exitEdit,
      },
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 2),
        padding: const EdgeInsetsDirectional.fromSTEB(10, 2, 0, 2),
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(
              color: LifeOsTokens.highlightCyan.withValues(alpha: 0.45),
              width: 2,
            ),
          ),
        ),
        child: TextField(
          controller: _blockCtrl,
          focusNode: _blockFocus,
          maxLines: null,
          cursorColor: LifeOsTokens.highlightCyan,
          style: baseStyle,
          decoration: const InputDecoration(
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            isDense: true,
            contentPadding: EdgeInsets.symmetric(vertical: 3),
          ),
          onTapOutside: (_) => _exitEdit(),
        ),
      ),
    );
  }
}
