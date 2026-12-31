/// Pure-Dart, lossless UTF-16 Markdown parser powering Obsidian-style
/// single-surface Live Preview editing.
///
/// Every block and inline token stores exact `[start, end)` offsets into the
/// original canonical Markdown string so `TextEditingController.buildTextSpan`
/// always preserves a strict 1:1 character mapping (native cursor, selection,
/// arrow keys, IME, and Undo/Redo).
enum LiveBlockKind {
  paragraph,
  heading,
  checkbox,
  bulletList,
  orderedList,
  blockquote,
  callout,
  codeBlock,
  mathBlock,
  table,
  horizontalRule,
}

enum LiveInlineKind {
  boldItalic,
  bold,
  italic,
  strikethrough,
  highlight,
  inlineCode,
  inlineMath,
  wikiLink,
  markdownLink,
  tag,
}

final class LiveBlock {
  const LiveBlock({
    required this.kind,
    required this.start,
    required this.end,
    required this.startLine,
    required this.endLine,
    this.headingLevel = 0,
    this.prefixEnd = 0,
    this.checked = false,
    this.bracketStart = -1,
    this.bracketEnd = -1,
    this.calloutKind = '',
    this.language = '',
    this.isFenceLine = false,
    this.isTableHeader = false,
    this.isTableSeparator = false,
  });

  final LiveBlockKind kind;
  final int start;
  final int end;
  final int startLine;
  final int endLine;

  /// Heading level 1..6 for [LiveBlockKind.heading].
  final int headingLevel;

  /// End offset (exclusive) of the line prefix marker (e.g., `## `, `- [ ] `, `> `).
  final int prefixEnd;

  /// Checkbox state for [LiveBlockKind.checkbox].
  final bool checked;
  final int bracketStart;
  final int bracketEnd;

  /// Uppercase callout identifier (`NOTE`, `TIP`, `WARNING`, etc.).
  final String calloutKind;

  /// Code block language tag.
  final String language;

  /// True for opening/closing ```` ``` ```` or `$$` delimiter lines.
  final bool isFenceLine;

  final bool isTableHeader;
  final bool isTableSeparator;

  bool containsSelection(int selStart, int selEnd) {
    final lo = selStart <= selEnd ? selStart : selEnd;
    final hi = selStart <= selEnd ? selEnd : selStart;
    return lo <= end && hi >= start;
  }
}

/// Visual block group used to paint contiguous backgrounds (callouts, quotes,
/// code blocks, math blocks, tables, and horizontal rules) behind the editor.
final class LiveBlockGroup {
  const LiveBlockGroup({
    required this.kind,
    required this.start,
    required this.end,
    this.calloutKind = '',
    this.language = '',
    this.tex = '',
  });

  final LiveBlockKind kind;
  final int start;
  final int end;
  final String calloutKind;
  final String language;
  final String tex;
}

final class LiveInlineToken {
  const LiveInlineToken({
    required this.kind,
    required this.start,
    required this.end,
    required this.contentStart,
    required this.contentEnd,
    this.target = '',
    this.exists = false,
  });

  final LiveInlineKind kind;
  final int start;
  final int end;

  /// Range of the visible inner text (e.g., `Important` inside `**Important**`,
  /// `Alias` inside `[[Target|Alias]]`, `label` inside `[label](url)`).
  final int contentStart;
  final int contentEnd;

  /// Wikilink target note name or Markdown link URL.
  final String target;

  /// Whether a `[[wikilink]]` resolves to an existing note in the vault.
  final bool exists;

  bool touchesSelection(int selStart, int selEnd) {
    final lo = selStart <= selEnd ? selStart : selEnd;
    final hi = selStart <= selEnd ? selEnd : selStart;
    return lo <= end && hi >= start;
  }
}

final class LiveLineSpan {
  const LiveLineSpan({
    required this.index,
    required this.start,
    required this.end,
    required this.text,
  });

  final int index;
  final int start;
  final int end;
  final String text;
}

final class LiveMarkdownDocument {
  const LiveMarkdownDocument({
    required this.blocks,
    required this.groups,
    required this.lines,
  });

  final List<LiveBlock> blocks;
  final List<LiveBlockGroup> groups;
  final List<LiveLineSpan> lines;

  LiveBlock? blockAtOffset(int offset) {
    for (final b in blocks) {
      if (offset >= b.start && offset <= b.end) return b;
    }
    return null;
  }

  LiveBlockGroup? groupAtOffset(int offset) {
    for (final g in groups) {
      if (offset >= g.start && offset <= g.end) return g;
    }
    return null;
  }
}

final class LiveMarkdownParser {
  LiveMarkdownParser._();

  static final RegExp _headingRx = RegExp(r'^(#{1,6})(\s+)');
  static final RegExp _checkboxRx = RegExp(r'^(\s*[-*]\s+)(\[([ xX])\])(\s*)');
  static final RegExp _bulletRx = RegExp(r'^(\s*[-*]\s+)');
  static final RegExp _orderedRx = RegExp(r'^(\s*\d+\.\s+)');
  static final RegExp _calloutRx = RegExp(r'^(\s*>\s*\[!([A-Za-z]+)\]\s*)');
  static final RegExp _quoteRx = RegExp(r'^(\s*>\s?)');
  static final RegExp _hrRx = RegExp(r'^\s*(?:---+|[*]{3,}|___+)\s*$');

  // Single ordered non-overlapping inline scanner.
  static final RegExp _inlineRx = RegExp(
    r'(\[\[[^\[\]\n]+\]\])' // 1: wikilink
    r'|(\[[^\[\]\n]+\]\([^\s)]+\))' // 2: markdown link
    r'|(`[^`\n]+`)' // 3: inline code
    r'|(\$[^$\n]+\$)' // 4: inline math
    r'|(\*\*\*[^*\n]+\*\*\*)' // 5: bold+italic
    r'|(\*\*[^*\n]+\*\*)' // 6: bold
    r'|(~~[^~\n]+~~)' // 7: strikethrough
    r'|(==[^=\n]+==)' // 8: highlight
    r'|(\*(?![\s*])[^*\n]+(?<![\s*])\*)' // 9: italic
    r'|((?:^|\s)#[a-zA-Z][a-zA-Z0-9_/-]*)', // 10: inline tag
  );

  static LiveMarkdownDocument parse(String text) {
    final lines = _splitLines(text);
    final blocks = <LiveBlock>[];
    final groups = <LiveBlockGroup>[];

    var inCode = false;
    var codeLang = '';
    var codeGroupStart = -1;

    var inMath = false;
    var mathGroupStart = -1;
    final mathBuf = StringBuffer();

    var inCallout = false;
    var calloutKind = '';
    var calloutGroupStart = -1;

    var inQuote = false;
    var quoteGroupStart = -1;

    void flushQuote(int endOffset) {
      if (inQuote && quoteGroupStart >= 0) {
        groups.add(
          LiveBlockGroup(
            kind: LiveBlockKind.blockquote,
            start: quoteGroupStart,
            end: endOffset,
          ),
        );
        inQuote = false;
        quoteGroupStart = -1;
      }
      if (inCallout && calloutGroupStart >= 0) {
        groups.add(
          LiveBlockGroup(
            kind: LiveBlockKind.callout,
            start: calloutGroupStart,
            end: endOffset,
            calloutKind: calloutKind,
          ),
        );
        inCallout = false;
        calloutKind = '';
        calloutGroupStart = -1;
      }
    }

    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];
      final raw = line.text;
      final trimmed = raw.trim();

      // Fenced code blocks
      if (trimmed.startsWith('```') && !inMath) {
        flushQuote(i > 0 ? lines[i - 1].end : line.start);
        if (!inCode) {
          inCode = true;
          codeLang = trimmed.substring(3).trim();
          codeGroupStart = line.start;
          blocks.add(
            LiveBlock(
              kind: LiveBlockKind.codeBlock,
              start: line.start,
              end: line.end,
              startLine: i,
              endLine: i,
              language: codeLang,
              isFenceLine: true,
            ),
          );
        } else {
          blocks.add(
            LiveBlock(
              kind: LiveBlockKind.codeBlock,
              start: line.start,
              end: line.end,
              startLine: i,
              endLine: i,
              language: codeLang,
              isFenceLine: true,
            ),
          );
          groups.add(
            LiveBlockGroup(
              kind: LiveBlockKind.codeBlock,
              start: codeGroupStart,
              end: line.end,
              language: codeLang,
            ),
          );
          inCode = false;
          codeLang = '';
          codeGroupStart = -1;
        }
        continue;
      }
      if (inCode) {
        blocks.add(
          LiveBlock(
            kind: LiveBlockKind.codeBlock,
            start: line.start,
            end: line.end,
            startLine: i,
            endLine: i,
            language: codeLang,
          ),
        );
        continue;
      }

      // Single-line display math `$$ ... $$`
      if (!inMath &&
          trimmed.startsWith(r'$$') &&
          trimmed.endsWith(r'$$') &&
          trimmed.length > 4) {
        flushQuote(i > 0 ? lines[i - 1].end : line.start);
        final tex = trimmed.substring(2, trimmed.length - 2).trim();
        blocks.add(
          LiveBlock(
            kind: LiveBlockKind.mathBlock,
            start: line.start,
            end: line.end,
            startLine: i,
            endLine: i,
          ),
        );
        groups.add(
          LiveBlockGroup(
            kind: LiveBlockKind.mathBlock,
            start: line.start,
            end: line.end,
            tex: tex,
          ),
        );
        continue;
      }

      // Multi-line display math `$$ ... $$`
      if (trimmed == r'$$') {
        flushQuote(i > 0 ? lines[i - 1].end : line.start);
        if (!inMath) {
          inMath = true;
          mathGroupStart = line.start;
          mathBuf.clear();
          blocks.add(
            LiveBlock(
              kind: LiveBlockKind.mathBlock,
              start: line.start,
              end: line.end,
              startLine: i,
              endLine: i,
              isFenceLine: true,
            ),
          );
        } else {
          blocks.add(
            LiveBlock(
              kind: LiveBlockKind.mathBlock,
              start: line.start,
              end: line.end,
              startLine: i,
              endLine: i,
              isFenceLine: true,
            ),
          );
          groups.add(
            LiveBlockGroup(
              kind: LiveBlockKind.mathBlock,
              start: mathGroupStart,
              end: line.end,
              tex: mathBuf.toString().trim(),
            ),
          );
          inMath = false;
          mathGroupStart = -1;
          mathBuf.clear();
        }
        continue;
      }
      if (inMath) {
        mathBuf.writeln(raw);
        blocks.add(
          LiveBlock(
            kind: LiveBlockKind.mathBlock,
            start: line.start,
            end: line.end,
            startLine: i,
            endLine: i,
          ),
        );
        continue;
      }

      // Markdown tables
      if (trimmed.contains('|') &&
          i + 1 < lines.length &&
          _isTableSeparator(lines[i + 1].text.trim())) {
        flushQuote(i > 0 ? lines[i - 1].end : line.start);
        final tableStart = line.start;
        blocks.add(
          LiveBlock(
            kind: LiveBlockKind.table,
            start: line.start,
            end: line.end,
            startLine: i,
            endLine: i,
            isTableHeader: true,
          ),
        );
        i++;
        final sep = lines[i];
        blocks.add(
          LiveBlock(
            kind: LiveBlockKind.table,
            start: sep.start,
            end: sep.end,
            startLine: i,
            endLine: i,
            isTableSeparator: true,
          ),
        );
        var lastEnd = sep.end;
        while (i + 1 < lines.length &&
            lines[i + 1].text.trim().isNotEmpty &&
            lines[i + 1].text.trim().contains('|')) {
          i++;
          final row = lines[i];
          blocks.add(
            LiveBlock(
              kind: LiveBlockKind.table,
              start: row.start,
              end: row.end,
              startLine: i,
              endLine: i,
            ),
          );
          lastEnd = row.end;
        }
        groups.add(
          LiveBlockGroup(
            kind: LiveBlockKind.table,
            start: tableStart,
            end: lastEnd,
          ),
        );
        continue;
      }

      // Callout header: `> [!NOTE] Title`
      final calloutMatch = _calloutRx.firstMatch(raw);
      if (calloutMatch != null) {
        flushQuote(i > 0 ? lines[i - 1].end : line.start);
        inCallout = true;
        calloutKind = calloutMatch.group(2)!.toUpperCase();
        calloutGroupStart = line.start;
        blocks.add(
          LiveBlock(
            kind: LiveBlockKind.callout,
            start: line.start,
            end: line.end,
            startLine: i,
            endLine: i,
            prefixEnd: line.start + calloutMatch.group(1)!.length,
            calloutKind: calloutKind,
          ),
        );
        continue;
      }

      // Quote line (continuation of callout or standalone blockquote)
      final quoteMatch = _quoteRx.firstMatch(raw);
      if (quoteMatch != null) {
        if (inCallout) {
          blocks.add(
            LiveBlock(
              kind: LiveBlockKind.callout,
              start: line.start,
              end: line.end,
              startLine: i,
              endLine: i,
              prefixEnd: line.start + quoteMatch.group(1)!.length,
              calloutKind: calloutKind,
            ),
          );
        } else {
          if (!inQuote) {
            inQuote = true;
            quoteGroupStart = line.start;
          }
          blocks.add(
            LiveBlock(
              kind: LiveBlockKind.blockquote,
              start: line.start,
              end: line.end,
              startLine: i,
              endLine: i,
              prefixEnd: line.start + quoteMatch.group(1)!.length,
            ),
          );
        }
        continue;
      }

      // Any non-quote line closes an open blockquote / callout group.
      flushQuote(i > 0 ? lines[i - 1].end : line.start);

      // Horizontal rule
      if (_hrRx.hasMatch(raw)) {
        blocks.add(
          LiveBlock(
            kind: LiveBlockKind.horizontalRule,
            start: line.start,
            end: line.end,
            startLine: i,
            endLine: i,
          ),
        );
        groups.add(
          LiveBlockGroup(
            kind: LiveBlockKind.horizontalRule,
            start: line.start,
            end: line.end,
          ),
        );
        continue;
      }

      // Headings H1–H6
      final hMatch = _headingRx.firstMatch(raw);
      if (hMatch != null) {
        blocks.add(
          LiveBlock(
            kind: LiveBlockKind.heading,
            start: line.start,
            end: line.end,
            startLine: i,
            endLine: i,
            headingLevel: hMatch.group(1)!.length,
            prefixEnd: line.start + hMatch.group(0)!.length,
          ),
        );
        continue;
      }

      // Checklists `- [ ]` / `- [x]`
      final cbMatch = _checkboxRx.firstMatch(raw);
      if (cbMatch != null) {
        final leadLen = cbMatch.group(1)!.length;
        final bracketLen = cbMatch.group(2)!.length;
        blocks.add(
          LiveBlock(
            kind: LiveBlockKind.checkbox,
            start: line.start,
            end: line.end,
            startLine: i,
            endLine: i,
            prefixEnd: line.start + cbMatch.group(0)!.length,
            checked: cbMatch.group(3)!.toLowerCase() == 'x',
            bracketStart: line.start + leadLen,
            bracketEnd: line.start + leadLen + bracketLen,
          ),
        );
        continue;
      }

      // Bullet list
      final bMatch = _bulletRx.firstMatch(raw);
      if (bMatch != null) {
        blocks.add(
          LiveBlock(
            kind: LiveBlockKind.bulletList,
            start: line.start,
            end: line.end,
            startLine: i,
            endLine: i,
            prefixEnd: line.start + bMatch.group(1)!.length,
          ),
        );
        continue;
      }

      // Ordered list
      final oMatch = _orderedRx.firstMatch(raw);
      if (oMatch != null) {
        blocks.add(
          LiveBlock(
            kind: LiveBlockKind.orderedList,
            start: line.start,
            end: line.end,
            startLine: i,
            endLine: i,
            prefixEnd: line.start + oMatch.group(1)!.length,
          ),
        );
        continue;
      }

      // Paragraph
      blocks.add(
        LiveBlock(
          kind: LiveBlockKind.paragraph,
          start: line.start,
          end: line.end,
          startLine: i,
          endLine: i,
        ),
      );
    }

    // Flush trailing open groups gracefully.
    final docEnd = lines.isEmpty ? 0 : lines.last.end;
    flushQuote(docEnd);
    if (inCode && codeGroupStart >= 0) {
      groups.add(
        LiveBlockGroup(
          kind: LiveBlockKind.codeBlock,
          start: codeGroupStart,
          end: docEnd,
          language: codeLang,
        ),
      );
    }
    if (inMath && mathGroupStart >= 0) {
      groups.add(
        LiveBlockGroup(
          kind: LiveBlockKind.mathBlock,
          start: mathGroupStart,
          end: docEnd,
          tex: mathBuf.toString().trim(),
        ),
      );
    }

    return LiveMarkdownDocument(blocks: blocks, groups: groups, lines: lines);
  }

  /// Extracts non-overlapping inline tokens within `[lineText]` offset by [baseOffset].
  static List<LiveInlineToken> parseInline(
    String lineText, {
    required int baseOffset,
    required Set<String> resolvedNoteKeys,
  }) {
    final out = <LiveInlineToken>[];
    for (final m in _inlineRx.allMatches(lineText)) {
      final raw = m.group(0)!;
      final absStart = baseOffset + m.start;
      final absEnd = baseOffset + m.end;

      if (m.group(1) != null) {
        // [[Target]] or [[Target|Alias]]
        final inner = raw.substring(2, raw.length - 2);
        final pipeIdx = inner.indexOf('|');
        if (pipeIdx >= 0) {
          final target = inner.substring(0, pipeIdx).trim();
          out.add(
            LiveInlineToken(
              kind: LiveInlineKind.wikiLink,
              start: absStart,
              end: absEnd,
              contentStart: absStart + 2 + pipeIdx + 1,
              contentEnd: absEnd - 2,
              target: target,
              exists: resolvedNoteKeys.contains(target.toLowerCase()),
            ),
          );
        } else {
          final target = inner.trim();
          out.add(
            LiveInlineToken(
              kind: LiveInlineKind.wikiLink,
              start: absStart,
              end: absEnd,
              contentStart: absStart + 2,
              contentEnd: absEnd - 2,
              target: target,
              exists: resolvedNoteKeys.contains(target.toLowerCase()),
            ),
          );
        }
      } else if (m.group(2) != null) {
        // [label](url)
        final closeBracket = raw.indexOf('](');
        if (closeBracket > 1) {
          final url = raw.substring(closeBracket + 2, raw.length - 1);
          out.add(
            LiveInlineToken(
              kind: LiveInlineKind.markdownLink,
              start: absStart,
              end: absEnd,
              contentStart: absStart + 1,
              contentEnd: absStart + closeBracket,
              target: url,
              exists: true,
            ),
          );
        }
      } else if (m.group(3) != null) {
        // `code`
        out.add(
          LiveInlineToken(
            kind: LiveInlineKind.inlineCode,
            start: absStart,
            end: absEnd,
            contentStart: absStart + 1,
            contentEnd: absEnd - 1,
          ),
        );
      } else if (m.group(4) != null) {
        // $math$
        out.add(
          LiveInlineToken(
            kind: LiveInlineKind.inlineMath,
            start: absStart,
            end: absEnd,
            contentStart: absStart + 1,
            contentEnd: absEnd - 1,
            target: raw.substring(1, raw.length - 1),
          ),
        );
      } else if (m.group(5) != null) {
        // ***bold italic***
        out.add(
          LiveInlineToken(
            kind: LiveInlineKind.boldItalic,
            start: absStart,
            end: absEnd,
            contentStart: absStart + 3,
            contentEnd: absEnd - 3,
          ),
        );
      } else if (m.group(6) != null) {
        // **bold**
        out.add(
          LiveInlineToken(
            kind: LiveInlineKind.bold,
            start: absStart,
            end: absEnd,
            contentStart: absStart + 2,
            contentEnd: absEnd - 2,
          ),
        );
      } else if (m.group(7) != null) {
        // ~~strikethrough~~
        out.add(
          LiveInlineToken(
            kind: LiveInlineKind.strikethrough,
            start: absStart,
            end: absEnd,
            contentStart: absStart + 2,
            contentEnd: absEnd - 2,
          ),
        );
      } else if (m.group(8) != null) {
        // ==highlight==
        out.add(
          LiveInlineToken(
            kind: LiveInlineKind.highlight,
            start: absStart,
            end: absEnd,
            contentStart: absStart + 2,
            contentEnd: absEnd - 2,
          ),
        );
      } else if (m.group(9) != null) {
        // *italic*
        out.add(
          LiveInlineToken(
            kind: LiveInlineKind.italic,
            start: absStart,
            end: absEnd,
            contentStart: absStart + 1,
            contentEnd: absEnd - 1,
          ),
        );
      } else if (m.group(10) != null) {
        // #tag (skip leading whitespace if present)
        final leading = raw.startsWith(RegExp(r'\s')) ? 1 : 0;
        out.add(
          LiveInlineToken(
            kind: LiveInlineKind.tag,
            start: absStart + leading,
            end: absEnd,
            contentStart: absStart + leading,
            contentEnd: absEnd,
            target: raw.substring(leading + 1).toLowerCase(),
          ),
        );
      }
    }
    return out;
  }

  static List<LiveLineSpan> _splitLines(String text) {
    final result = <LiveLineSpan>[];
    var start = 0;
    var index = 0;
    for (int i = 0; i < text.length; i++) {
      if (text.codeUnitAt(i) == 0x0A) {
        result.add(
          LiveLineSpan(
            index: index++,
            start: start,
            end: i,
            text: text.substring(start, i),
          ),
        );
        start = i + 1;
      }
    }
    result.add(
      LiveLineSpan(
        index: index,
        start: start,
        end: text.length,
        text: text.substring(start),
      ),
    );
    return result;
  }

  static bool _isTableSeparator(String line) {
    final cleaned = line.replaceAll('|', '').trim();
    if (cleaned.isEmpty) return false;
    return RegExp(r'^[\s:\-]+$').hasMatch(cleaned) && cleaned.contains('-');
  }
}
