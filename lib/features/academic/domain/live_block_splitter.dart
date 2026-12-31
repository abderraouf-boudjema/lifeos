/// Lossless line-range block splitter for the Read-identical Live Preview editor.
///
/// Invariant: joining every block's [raw] with `'\n'` ALWAYS equals the exact
/// original canonical Markdown string byte-for-byte.
final class EditableBlockSlice {
  const EditableBlockSlice({
    required this.index,
    required this.startLine,
    required this.endLine,
    required this.startOffset,
    required this.endOffset,
    required this.raw,
    required this.isBlank,
  });

  final int index;

  /// 0-based inclusive start and end line indices.
  final int startLine;
  final int endLine;

  /// UTF-16 `[startOffset, endOffset)` inside the canonical document string.
  final int startOffset;
  final int endOffset;

  /// Exact raw Markdown text of this block (no trailing newline).
  final String raw;

  /// True for blank separator lines between blocks.
  final bool isBlank;
}

final class LiveBlockSplitter {
  LiveBlockSplitter._();

  static final RegExp _headingRx = RegExp(r'^#{1,6}\s+');
  static final RegExp _hrRx = RegExp(r'^\s*(?:---+|[*]{3,}|___+)\s*$');

  /// Splits [markdown] into lossless editable blocks matching what
  /// `ZettelMarkdownPreview` renders visually as cohesive units:
  /// - Fenced code blocks (` ``` ... ``` `) as one unit
  /// - Display math blocks (`$$ ... $$`) as one unit
  /// - Markdown tables as one unit
  /// - Callouts (`> [!NOTE]` + continuation `>` lines) as one unit
  /// - Multi-line blockquotes as one unit
  /// - Individual headings & horizontal rules as their own units
  /// - Individual checklist lines (`- [ ]` / `- [x]`) as their own units
  ///   so clicking a checkbox only affects that line
  /// - Consecutive paragraph / list lines grouped cleanly
  /// - Blank lines preserved exactly so round-tripping never loses spacing
  static List<EditableBlockSlice> split(String markdown) {
    final lines = markdown.split('\n');
    final lineOffsets = <int>[];
    var cursor = 0;
    for (final l in lines) {
      lineOffsets.add(cursor);
      cursor += l.length + 1;
    }

    final slices = <EditableBlockSlice>[];
    void emit(int sLine, int eLine, {bool isBlank = false}) {
      final raw = lines.sublist(sLine, eLine + 1).join('\n');
      final sOff = lineOffsets[sLine];
      final eOff = lineOffsets[eLine] + lines[eLine].length;
      slices.add(
        EditableBlockSlice(
          index: slices.length,
          startLine: sLine,
          endLine: eLine,
          startOffset: sOff,
          endOffset: eOff,
          raw: raw,
          isBlank: isBlank,
        ),
      );
    }

    var i = 0;
    while (i < lines.length) {
      final trimmed = lines[i].trim();

      // Blank separator line(s)
      if (trimmed.isEmpty) {
        emit(i, i, isBlank: true);
        i++;
        continue;
      }

      // Fenced code block
      if (trimmed.startsWith('```')) {
        final start = i;
        i++;
        while (i < lines.length && !lines[i].trim().startsWith('```')) {
          i++;
        }
        final end = i < lines.length ? i : lines.length - 1;
        emit(start, end);
        i = end + 1;
        continue;
      }

      // Display math block (single-line or multi-line $$...$$)
      if (trimmed.startsWith(r'$$') &&
          trimmed.endsWith(r'$$') &&
          trimmed.length > 4) {
        emit(i, i);
        i++;
        continue;
      }
      if (trimmed == r'$$') {
        final start = i;
        i++;
        while (i < lines.length && lines[i].trim() != r'$$') {
          i++;
        }
        final end = i < lines.length ? i : lines.length - 1;
        emit(start, end);
        i = end + 1;
        continue;
      }

      // Markdown table
      if (trimmed.contains('|') &&
          i + 1 < lines.length &&
          _isTableSeparator(lines[i + 1].trim())) {
        final start = i;
        i += 2;
        while (i < lines.length &&
            lines[i].trim().isNotEmpty &&
            lines[i].trim().contains('|')) {
          i++;
        }
        emit(start, i - 1);
        continue;
      }

      // Callout or multi-line blockquote
      if (trimmed.startsWith('>') || trimmed == '>') {
        final start = i;
        i++;
        while (i < lines.length && lines[i].trim().startsWith('>')) {
          i++;
        }
        emit(start, i - 1);
        continue;
      }

      // Horizontal rule
      if (_hrRx.hasMatch(lines[i])) {
        emit(i, i);
        i++;
        continue;
      }

      // Heading (single line)
      if (_headingRx.hasMatch(trimmed)) {
        emit(i, i);
        i++;
        continue;
      }

      // Checkbox line (single line so clicking toggles cleanly)
      if (_isCheckbox(trimmed)) {
        emit(i, i);
        i++;
        continue;
      }

      // Paragraph or list block: group until blank line or structural block start
      final start = i;
      i++;
      while (i < lines.length) {
        final next = lines[i].trim();
        if (next.isEmpty ||
            next.startsWith('```') ||
            next.startsWith(r'$$') ||
            next.startsWith('>') ||
            _hrRx.hasMatch(lines[i]) ||
            _headingRx.hasMatch(next) ||
            _isCheckbox(next) ||
            (next.contains('|') &&
                i + 1 < lines.length &&
                _isTableSeparator(lines[i + 1].trim()))) {
          break;
        }
        i++;
      }
      emit(start, i - 1);
    }

    return slices;
  }

  /// Replaces the exact slice at [sliceIndex] with [newRaw] and returns the
  /// canonical joined Markdown string.
  static String replaceSlice(
    List<EditableBlockSlice> slices,
    int sliceIndex,
    String newRaw,
  ) {
    final buf = StringBuffer();
    for (int i = 0; i < slices.length; i++) {
      if (i > 0) buf.write('\n');
      buf.write(i == sliceIndex ? newRaw : slices[i].raw);
    }
    return buf.toString();
  }

  /// Rejoins [slices] verbatim. Guaranteed equal to original input.
  static String join(List<EditableBlockSlice> slices) =>
      slices.map((s) => s.raw).join('\n');

  static bool _isCheckbox(String trimmed) =>
      RegExp(r'^[-*]\s+\[[ xX]\](\s+.*)?$').hasMatch(trimmed);

  static bool _isTableSeparator(String line) {
    final cleaned = line.replaceAll('|', '').trim();
    if (cleaned.isEmpty) return false;
    return RegExp(r'^[\s:\-]+$').hasMatch(cleaned) && cleaned.contains('-');
  }
}
