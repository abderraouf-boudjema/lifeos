import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_theme.dart';
import '../../domain/academic_note_models.dart';
import '../../domain/zettel_parser.dart';

/// Academic-grade Markdown & Zettelkasten reader supporting:
/// - Headings (`#`, `##`, `###`, `####`)
/// - Markdown tables (`| col | col |` with `:---`, `:---:`, `---:` alignment)
/// - Interactive task checkboxes (`- [ ]` / `- [x]`)
/// - Callouts (`> [!NOTE]`, `TIP`, `WARNING`, `IMPORTANT`, `EXAMPLE`, `QUESTION`, `SUMMARY`)
/// - Multi-line blockquotes (`>`)
/// - Nested bullet lists, numbered lists, horizontal rules (`---`)
/// - Fenced code blocks with language header & copy button
/// - Display math blocks (`$$ ... $$`) with LaTeX / readable Unicode toggle & copy button
/// - Inline `**bold**`, `*italic*`, `~~strike~~`, `==highlight==`, `` `code` ``, `$math$`
/// - Clickable `[[WikiLinks]]`, `[[Target|Alias]]`, `[text](url)`, and `#tags`
class ZettelMarkdownPreview extends StatelessWidget {
  const ZettelMarkdownPreview({
    super.key,
    required this.content,
    required this.allNotes,
    required this.onTapWikiLink,
    this.onToggleCheckbox,
    this.onTapTag,
    this.maxReadingWidth,
  });

  final String content;
  final List<AcademicNote> allNotes;
  final ValueChanged<String> onTapWikiLink;

  /// Called with the exact 0-based line index when a user clicks a `- [ ]` checkbox.
  final ValueChanged<int>? onToggleCheckbox;

  /// Called when the user clicks an inline `#tag` badge.
  final ValueChanged<String>? onTapTag;

  /// Optional max width for comfortable reading mode.
  final double? maxReadingWidth;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final onSurfaceVariant = Theme.of(context).colorScheme.onSurfaceVariant;

    Widget body;
    if (content.trim().isEmpty) {
      body = Padding(
        padding: const EdgeInsets.symmetric(vertical: 28),
        child: Text(
          'Empty note — start writing in Markdown, use [[wikilinks]] to connect ideas, '
          '\$LaTeX\$ or \$\$blocks\$\$ for math, | tables |, > [!NOTE] callouts, or - [ ] checklists.',
          style: LifeOsTokens.bodyMedium(color: surfaces.textMuted)
              .copyWith(height: 1.65),
        ),
      );
    } else {
      final resolvedKeys = <String>{
        for (final n in allNotes) ...[
          n.title.toLowerCase(),
          if (n.zettelId != null && n.zettelId!.isNotEmpty)
            n.zettelId!.toLowerCase(),
        ],
      };

      final lines = content.split('\n');
      final widgets = <Widget>[];
      var inCodeBlock = false;
      var codeLang = '';
      var inMathBlock = false;
      final buf = StringBuffer();

      for (int i = 0; i < lines.length; i++) {
        final rawLine = lines[i];
        final trimmed = rawLine.trim();

        // Fenced code blocks (with optional language tag)
        if (trimmed.startsWith('```') && !inMathBlock) {
          if (inCodeBlock) {
            widgets.add(
              _CodeBlock(
                text: buf.toString().trimRight(),
                language: codeLang,
              ),
            );
            buf.clear();
            codeLang = '';
            inCodeBlock = false;
          } else {
            codeLang = trimmed.substring(3).trim();
            inCodeBlock = true;
          }
          continue;
        }
        if (inCodeBlock) {
          buf.writeln(rawLine);
          continue;
        }

        // Display math blocks (`$$ ... $$`)
        if (trimmed == r'$$') {
          if (inMathBlock) {
            widgets.add(_MathBlock(text: buf.toString().trim()));
            buf.clear();
            inMathBlock = false;
          } else {
            inMathBlock = true;
          }
          continue;
        }
        if (trimmed.startsWith(r'$$') &&
            trimmed.endsWith(r'$$') &&
            trimmed.length > 4) {
          widgets.add(
            _MathBlock(text: trimmed.substring(2, trimmed.length - 2).trim()),
          );
          continue;
        }
        if (inMathBlock) {
          buf.writeln(rawLine);
          continue;
        }

        if (trimmed.isEmpty) {
          widgets.add(const SizedBox(height: 10));
          continue;
        }

        // Horizontal rule
        if (trimmed == '---' || trimmed == '***' || trimmed == '___') {
          widgets.add(
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Divider(height: 1, color: surfaces.subtleBorder),
            ),
          );
          continue;
        }

        // Markdown Tables
        if (trimmed.contains('|') &&
            i + 1 < lines.length &&
            _isTableSeparator(lines[i + 1].trim())) {
          final headers = _splitTableRow(trimmed);
          final aligns = _parseTableAlignments(lines[i + 1].trim(), headers.length);
          final rows = <List<String>>[];
          i += 2;
          while (i < lines.length &&
              lines[i].trim().isNotEmpty &&
              lines[i].trim().contains('|')) {
            rows.add(_splitTableRow(lines[i].trim(), minColumns: headers.length));
            i++;
          }
          i--; // Loop increment compensation
          widgets.add(
            _MarkdownTable(
              headers: headers,
              alignments: aligns,
              rows: rows,
              resolvedKeys: resolvedKeys,
              surfaces: surfaces,
              buildRichLine: _buildRichLine,
            ),
          );
          continue;
        }

        // Obsidian Callouts: > [!NOTE] Optional title
        final calloutMatch =
            RegExp(r'^>\s*\[!([A-Za-z]+)\]\s*(.*)$').firstMatch(trimmed);
        if (calloutMatch != null) {
          final kind = calloutMatch.group(1)!.toUpperCase();
          final customTitle = calloutMatch.group(2)!.trim();
          final bodyLines = <String>[];
          while (i + 1 < lines.length && lines[i + 1].trim().startsWith('>')) {
            i++;
            bodyLines.add(lines[i].trim().replaceFirst(RegExp(r'^>\s?'), ''));
          }
          widgets.add(
            _CalloutBox(
              kind: kind,
              title: customTitle.isEmpty ? _titleCase(kind) : customTitle,
              body: bodyLines.join('\n'),
              resolvedKeys: resolvedKeys,
              surfaces: surfaces,
              buildRichLine: _buildRichLine,
            ),
          );
          continue;
        }

        // Multi-line Blockquotes
        if (trimmed.startsWith('> ') || trimmed == '>') {
          final qLines = <String>[
            trimmed == '>' ? '' : trimmed.substring(2),
          ];
          while (i + 1 < lines.length) {
            final next = lines[i + 1].trim();
            if (next.startsWith('> ') || next == '>') {
              i++;
              qLines.add(next == '>' ? '' : next.substring(2));
            } else {
              break;
            }
          }
          widgets.add(
            Container(
              width: double.infinity,
              margin: const EdgeInsets.symmetric(vertical: 8),
              padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 14, 10),
              decoration: BoxDecoration(
                color: LifeOsTokens.secondary.withValues(alpha: 0.06),
                borderRadius: const BorderRadiusDirectional.only(
                  topEnd: Radius.circular(6),
                  bottomEnd: Radius.circular(6),
                ),
                border: const Border(
                  left: BorderSide(color: LifeOsTokens.secondary, width: 2.5),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final ql in qLines)
                    ql.isEmpty
                        ? const SizedBox(height: 6)
                        : _buildRichLine(
                            ql,
                            baseStyle: LifeOsTokens.bodyMedium(
                              color: onSurfaceVariant,
                              size: 14,
                              height: 1.6,
                            ).copyWith(fontStyle: FontStyle.italic),
                            resolvedKeys: resolvedKeys,
                            surfaces: surfaces,
                          ),
                ],
              ),
            ),
          );
          continue;
        }

        // Headings (with crisp academic hierarchy H1–H6)
        if (trimmed.startsWith('###### ')) {
          widgets.add(
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 2),
              child: _buildRichLine(
                trimmed.substring(7),
                baseStyle: LifeOsTokens.caption(
                  color: onSurfaceVariant,
                  size: 12.6,
                  weight: LifeOsTokens.weightSemibold,
                  letterSpacing: 0.25,
                ),
                resolvedKeys: resolvedKeys,
                surfaces: surfaces,
              ),
            ),
          );
        } else if (trimmed.startsWith('##### ')) {
          widgets.add(
            Padding(
              padding: const EdgeInsets.only(top: 14, bottom: 3),
              child: _buildRichLine(
                trimmed.substring(6),
                baseStyle: LifeOsTokens.caption(
                  color: onSurfaceVariant,
                  size: 13.4,
                  weight: LifeOsTokens.weightSemibold,
                ),
                resolvedKeys: resolvedKeys,
                surfaces: surfaces,
              ),
            ),
          );
        } else if (trimmed.startsWith('#### ')) {
          widgets.add(
            Padding(
              padding: const EdgeInsets.only(top: 16, bottom: 4),
              child: _buildRichLine(
                trimmed.substring(5),
                baseStyle: LifeOsTokens.heading3(
                  color: onSurfaceVariant,
                  size: 14,
                  weight: LifeOsTokens.weightSemibold,
                ),
                resolvedKeys: resolvedKeys,
                surfaces: surfaces,
              ),
            ),
          );
        } else if (trimmed.startsWith('### ')) {
          widgets.add(
            Padding(
              padding: const EdgeInsets.only(top: 18, bottom: 6),
              child: _buildRichLine(
                trimmed.substring(4),
                baseStyle: LifeOsTokens.heading3(
                  color: onSurface,
                  size: 16,
                  weight: LifeOsTokens.weightSemibold,
                ),
                resolvedKeys: resolvedKeys,
                surfaces: surfaces,
              ),
            ),
          );
        } else if (trimmed.startsWith('## ')) {
          widgets.add(
            Padding(
              padding: const EdgeInsets.only(top: 22, bottom: 8),
              child: _buildRichLine(
                trimmed.substring(3),
                baseStyle: LifeOsTokens.heading2(
                  color: onSurface,
                  size: 18.5,
                  weight: LifeOsTokens.weightSemibold,
                ),
                resolvedKeys: resolvedKeys,
                surfaces: surfaces,
              ),
            ),
          );
        } else if (trimmed.startsWith('# ')) {
          widgets.add(
            Padding(
              padding: const EdgeInsets.only(top: 24, bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildRichLine(
                    trimmed.substring(2),
                    baseStyle: LifeOsTokens.heading1(
                      color: onSurface,
                      size: 23,
                      letterSpacing: -0.45,
                    ),
                    resolvedKeys: resolvedKeys,
                    surfaces: surfaces,
                  ),
                  const SizedBox(height: 6),
                  Divider(height: 1, color: surfaces.subtleBorder),
                ],
              ),
            ),
          );
        } else if (RegExp(r'^[-*]\s+\[([ xX])\]\s+(.*)$').hasMatch(trimmed)) {
          // Interactive Obsidian checkbox
          final m = RegExp(r'^[-*]\s+\[([ xX])\]\s+(.*)$').firstMatch(trimmed)!;
          final checked = m.group(1)!.toLowerCase() == 'x';
          final text = m.group(2)!;
          final indent = _computeIndentDepth(rawLine);
          final lineIndex = i;
          widgets.add(
            Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                indent * 18.0,
                3,
                0,
                3,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 22,
                    height: 22,
                    child: Checkbox(
                      value: checked,
                      onChanged: onToggleCheckbox == null
                          ? null
                          : (_) => onToggleCheckbox!(lineIndex),
                      activeColor: LifeOsTokens.secondary,
                      side: BorderSide(
                        color: surfaces.softBorder,
                        width: 1.4,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: _buildRichLine(
                        text,
                        baseStyle: LifeOsTokens.bodyMedium(
                          color: checked ? surfaces.textMuted : onSurface,
                          size: 14.2,
                          height: 1.6,
                        ).copyWith(
                          decoration:
                              checked ? TextDecoration.lineThrough : null,
                        ),
                        resolvedKeys: resolvedKeys,
                        surfaces: surfaces,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        } else if (RegExp(r'^(\d+)\.\s+(.*)$').hasMatch(trimmed)) {
          final m = RegExp(r'^(\d+)\.\s+(.*)$').firstMatch(trimmed)!;
          final indent = _computeIndentDepth(rawLine);
          widgets.add(
            Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                6 + indent * 18.0,
                3,
                0,
                3,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 24,
                    child: Text(
                      '${m.group(1)}.',
                      style: LifeOsTokens.bodyMedium(
                        color: LifeOsTokens.highlightCyan,
                        size: 14,
                        weight: LifeOsTokens.weightMedium,
                      ),
                    ),
                  ),
                  Expanded(
                    child: _buildRichLine(
                      m.group(2)!,
                      baseStyle: LifeOsTokens.bodyMedium(
                        color: onSurface,
                        size: 14.2,
                        height: 1.62,
                      ),
                      resolvedKeys: resolvedKeys,
                      surfaces: surfaces,
                    ),
                  ),
                ],
              ),
            ),
          );
        } else if (trimmed.startsWith('- ') || trimmed.startsWith('* ')) {
          final indent = _computeIndentDepth(rawLine);
          widgets.add(
            Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                8 + indent * 18.0,
                3,
                0,
                3,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Container(
                      width: indent == 0 ? 5 : 4.5,
                      height: indent == 0 ? 5 : 4.5,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: indent == 0
                            ? LifeOsTokens.highlightCyan
                            : Colors.transparent,
                        border: indent == 0
                            ? null
                            : Border.all(color: surfaces.textMuted, width: 1.1),
                      ),
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: _buildRichLine(
                      trimmed.substring(2),
                      baseStyle: LifeOsTokens.bodyMedium(
                        color: onSurface,
                        size: 14.2,
                        height: 1.62,
                      ),
                      resolvedKeys: resolvedKeys,
                      surfaces: surfaces,
                    ),
                  ),
                ],
              ),
            ),
          );
        } else {
          widgets.add(
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: _buildRichLine(
                rawLine,
                baseStyle: LifeOsTokens.bodyMedium(
                  color: onSurface,
                  size: 14.5,
                  height: 1.66,
                ),
                resolvedKeys: resolvedKeys,
                surfaces: surfaces,
              ),
            ),
          );
        }
      }

      // Close unclosed trailing code or math block gracefully.
      if (inCodeBlock && buf.isNotEmpty) {
        widgets.add(
          _CodeBlock(text: buf.toString().trimRight(), language: codeLang),
        );
      } else if (inMathBlock && buf.isNotEmpty) {
        widgets.add(_MathBlock(text: buf.toString().trim()));
      }

      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: widgets,
      );
    }

    if (maxReadingWidth != null) {
      return Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxReadingWidth!),
          child: body,
        ),
      );
    }
    return body;
  }

  static int _computeIndentDepth(String rawLine) {
    var spaces = 0;
    for (int i = 0; i < rawLine.length; i++) {
      final c = rawLine[i];
      if (c == ' ') {
        spaces++;
      } else if (c == '\t') {
        spaces += 2;
      } else {
        break;
      }
    }
    return (spaces ~/ 2).clamp(0, 4);
  }

  static bool _isTableSeparator(String line) {
    final cleaned = line.replaceAll('|', '').trim();
    if (cleaned.isEmpty) return false;
    return RegExp(r'^[\s:\-]+$').hasMatch(cleaned) && cleaned.contains('-');
  }

  static List<String> _splitTableRow(String line, {int minColumns = 0}) {
    var trimmed = line.trim();
    if (trimmed.startsWith('|')) trimmed = trimmed.substring(1);
    if (trimmed.endsWith('|')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    final cells = trimmed.split('|').map((c) => c.trim()).toList();
    while (cells.length < minColumns) {
      cells.add('');
    }
    return cells;
  }

  static List<TextAlign> _parseTableAlignments(String sepLine, int count) {
    final rawCells = _splitTableRow(sepLine, minColumns: count);
    return rawCells.map((c) {
      final t = c.trim();
      final left = t.startsWith(':');
      final right = t.endsWith(':');
      if (left && right) return TextAlign.center;
      if (right) return TextAlign.right;
      return TextAlign.left;
    }).toList(growable: false);
  }

  static String _titleCase(String s) {
    if (s.isEmpty) return s;
    return s[0].toUpperCase() + s.substring(1).toLowerCase();
  }

  static final RegExp _tokenRegex = RegExp(
    r'(\[\[[^\[\]\n]+\]\]|\[[^\[\]\n]+\]\([^\s)]+\)|\*\*[^*\n]+\*\*|\*[^*\n]+\*|~~[^~\n]+~~|==[^=\n]+==|`[^`\n]+`|\$[^$\n]+\$|(?:^|\s)#[a-zA-Z][a-zA-Z0-9_/-]*)',
  );

  Widget _buildRichLine(
    String line, {
    required TextStyle baseStyle,
    required Set<String> resolvedKeys,
    required LifeOsSurfaceColors surfaces,
    TextAlign textAlign = TextAlign.start,
  }) {
    final spans = <InlineSpan>[];
    var cursor = 0;

    for (final m in _tokenRegex.allMatches(line)) {
      if (m.start > cursor) {
        spans.add(
          TextSpan(text: line.substring(cursor, m.start), style: baseStyle),
        );
      }
      final token = m.group(0)!;
      if (token.startsWith('[[')) {
        final inner = token.substring(2, token.length - 2).trim();
        final pipe = inner.indexOf('|');
        final target = pipe >= 0 ? inner.substring(0, pipe).trim() : inner;
        final display = pipe >= 0 ? inner.substring(pipe + 1).trim() : target;
        final exists = resolvedKeys.contains(target.toLowerCase());
        spans.add(
          TextSpan(
            text: display,
            style: baseStyle.copyWith(
              color: exists
                  ? LifeOsTokens.highlightCyan
                  : LifeOsTokens.secondary,
              fontWeight: FontWeight.w500,
              decoration: TextDecoration.underline,
              decorationStyle: exists
                  ? TextDecorationStyle.solid
                  : TextDecorationStyle.dashed,
              decorationColor: (exists
                      ? LifeOsTokens.highlightCyan
                      : LifeOsTokens.secondary)
                  .withValues(alpha: 0.6),
            ),
            recognizer: TapGestureRecognizer()
              ..onTap = () => onTapWikiLink(target),
          ),
        );
      } else if (token.startsWith('[')) {
        // Standard Markdown link: [label](url)
        final closeBracket = token.indexOf('](');
        if (closeBracket > 0) {
          final label = token.substring(1, closeBracket);
          final url = token.substring(closeBracket + 2, token.length - 1);
          spans.add(
            TextSpan(
              text: label,
              style: baseStyle.copyWith(
                color: LifeOsTokens.highlightCyan,
                decoration: TextDecoration.underline,
                decorationColor:
                    LifeOsTokens.highlightCyan.withValues(alpha: 0.5),
              ),
              recognizer: TapGestureRecognizer()
                ..onTap = () {
                  Clipboard.setData(ClipboardData(text: url));
                },
            ),
          );
        } else {
          spans.add(TextSpan(text: token, style: baseStyle));
        }
      } else if (token.startsWith('**')) {
        spans.add(
          TextSpan(
            text: token.substring(2, token.length - 2),
            style: baseStyle.copyWith(fontWeight: FontWeight.w700),
          ),
        );
      } else if (token.startsWith('~~')) {
        spans.add(
          TextSpan(
            text: token.substring(2, token.length - 2),
            style: baseStyle.copyWith(
              decoration: TextDecoration.lineThrough,
              color: surfaces.textMuted,
            ),
          ),
        );
      } else if (token.startsWith('==')) {
        spans.add(
          TextSpan(
            text: ' ${token.substring(2, token.length - 2)} ',
            style: baseStyle.copyWith(
              backgroundColor: LifeOsTokens.warning.withValues(alpha: 0.22),
              color: const Color(0xFFFFE5A3),
            ),
          ),
        );
      } else if (token.startsWith('*')) {
        spans.add(
          TextSpan(
            text: token.substring(1, token.length - 1),
            style: baseStyle.copyWith(fontStyle: FontStyle.italic),
          ),
        );
      } else if (token.startsWith('`')) {
        spans.add(
          TextSpan(
            text: ' ${token.substring(1, token.length - 1)} ',
            style: baseStyle.copyWith(
              fontFamily: 'monospace',
              fontSize: (baseStyle.fontSize ?? 14) - 1.2,
              color: LifeOsTokens.highlightCyan,
              backgroundColor: surfaces.cardElevated,
            ),
          ),
        );
      } else if (token.startsWith(r'$')) {
        final rawTex = token.substring(1, token.length - 1);
        spans.add(
          TextSpan(
            text: ' ${ZettelParser.formatLatexPreview(rawTex)} ',
            style: baseStyle.copyWith(
              fontFamily: 'monospace',
              fontSize: (baseStyle.fontSize ?? 14) - 0.5,
              color: LifeOsTokens.success,
              backgroundColor: LifeOsTokens.success.withValues(alpha: 0.10),
            ),
          ),
        );
      } else if (token.trimLeft().startsWith('#')) {
        final leadingSpace = token.startsWith(' ') ? ' ' : '';
        final tagText = token.trim();
        final cleanTag = tagText.substring(1).toLowerCase();
        if (leadingSpace.isNotEmpty) {
          spans.add(TextSpan(text: leadingSpace, style: baseStyle));
        }
        spans.add(
          TextSpan(
            text: ' $tagText ',
            style: baseStyle.copyWith(
              fontSize: (baseStyle.fontSize ?? 14) - 2.0,
              color: LifeOsTokens.secondary,
              backgroundColor: LifeOsTokens.secondary.withValues(alpha: 0.14),
            ),
            recognizer: onTapTag == null
                ? null
                : (TapGestureRecognizer()..onTap = () => onTapTag!(cleanTag)),
          ),
        );
      }
      cursor = m.end;
    }

    if (cursor < line.length) {
      spans.add(TextSpan(text: line.substring(cursor), style: baseStyle));
    }

    return SelectableText.rich(
      TextSpan(children: spans),
      textAlign: textAlign,
    );
  }
}

class _MarkdownTable extends StatelessWidget {
  const _MarkdownTable({
    required this.headers,
    required this.alignments,
    required this.rows,
    required this.resolvedKeys,
    required this.surfaces,
    required this.buildRichLine,
  });

  final List<String> headers;
  final List<TextAlign> alignments;
  final List<List<String>> rows;
  final Set<String> resolvedKeys;
  final LifeOsSurfaceColors surfaces;
  final Widget Function(
    String line, {
    required TextStyle baseStyle,
    required Set<String> resolvedKeys,
    required LifeOsSurfaceColors surfaces,
    TextAlign textAlign,
  }) buildRichLine;

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
        border: Border.all(color: surfaces.subtleBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 360),
          child: Table(
            defaultColumnWidth: const IntrinsicColumnWidth(),
            border: TableBorder(
              horizontalInside: BorderSide(color: surfaces.subtleBorder),
              verticalInside: BorderSide(color: surfaces.subtleBorder),
            ),
            children: [
              TableRow(
                decoration: BoxDecoration(
                  color: surfaces.sidebarBackground.withValues(alpha: 0.9),
                ),
                children: [
                  for (int c = 0; c < headers.length; c++)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 9,
                      ),
                      child: buildRichLine(
                        headers[c],
                        baseStyle: LifeOsTokens.label(
                          color: onSurface,
                          weight: LifeOsTokens.weightSemibold,
                          size: 12.5,
                        ),
                        resolvedKeys: resolvedKeys,
                        surfaces: surfaces,
                        textAlign: c < alignments.length
                            ? alignments[c]
                            : TextAlign.left,
                      ),
                    ),
                ],
              ),
              for (int r = 0; r < rows.length; r++)
                TableRow(
                  decoration: BoxDecoration(
                    color: r.isOdd
                        ? surfaces.cardBackground.withValues(alpha: 0.35)
                        : Colors.transparent,
                  ),
                  children: [
                    for (int c = 0; c < headers.length; c++)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        child: buildRichLine(
                          c < rows[r].length ? rows[r][c] : '',
                          baseStyle: LifeOsTokens.bodySmall(
                            color: onSurface,
                            size: 13,
                          ),
                          resolvedKeys: resolvedKeys,
                          surfaces: surfaces,
                          textAlign: c < alignments.length
                              ? alignments[c]
                              : TextAlign.left,
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CodeBlock extends StatefulWidget {
  const _CodeBlock({required this.text, this.language = ''});

  final String text;
  final String language;

  @override
  State<_CodeBlock> createState() => _CodeBlockState();
}

class _CodeBlockState extends State<_CodeBlock> {
  bool _copied = false;

  void _copy() {
    Clipboard.setData(ClipboardData(text: widget.text));
    setState(() => _copied = true);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: surfaces.sidebarBackground,
        borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusMd),
        border: Border.all(color: surfaces.subtleBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: surfaces.subtleBorder)),
            ),
            child: Row(
              children: [
                Text(
                  widget.language.isEmpty
                      ? 'code'
                      : widget.language.toLowerCase(),
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10.5,
                    color: surfaces.textMuted,
                  ),
                ),
                const Spacer(),
                InkWell(
                  onTap: _copy,
                  borderRadius: BorderRadius.circular(4),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _copied ? LifeOsIcons.check : LifeOsIcons.copy,
                          size: 11.5,
                          color: _copied
                              ? LifeOsTokens.success
                              : surfaces.textMuted,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _copied ? 'Copied' : 'Copy',
                          style: LifeOsTokens.caption(
                            color: _copied
                                ? LifeOsTokens.success
                                : surfaces.textMuted,
                            size: 10.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.all(14),
            child: SelectableText(
              widget.text,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 12.6,
                color: LifeOsTokens.highlightCyan,
                height: 1.52,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MathBlock extends StatefulWidget {
  const _MathBlock({required this.text});

  final String text;

  @override
  State<_MathBlock> createState() => _MathBlockState();
}

class _MathBlockState extends State<_MathBlock> {
  bool _showRaw = false;
  bool _copied = false;

  void _copy() {
    Clipboard.setData(ClipboardData(text: widget.text));
    setState(() => _copied = true);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final displayed =
        _showRaw ? widget.text : ZettelParser.formatLatexPreview(widget.text);

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: LifeOsTokens.success.withValues(alpha: 0.06),
        borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusMd),
        border: Border.all(
          color: LifeOsTokens.success.withValues(alpha: 0.22),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 5, 8, 2),
            child: Row(
              children: [
                Text(
                  'LaTeX',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10,
                    color: LifeOsTokens.success.withValues(alpha: 0.78),
                    letterSpacing: 0.4,
                  ),
                ),
                const Spacer(),
                InkWell(
                  onTap: () => setState(() => _showRaw = !_showRaw),
                  borderRadius: BorderRadius.circular(4),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    child: Text(
                      _showRaw ? 'Symbols' : 'Raw TeX',
                      style: LifeOsTokens.caption(
                        color: surfaces.textMuted,
                        size: 10.5,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                InkWell(
                  onTap: _copy,
                  borderRadius: BorderRadius.circular(4),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    child: Icon(
                      _copied ? LifeOsIcons.check : LifeOsIcons.copy,
                      size: 11.5,
                      color:
                          _copied ? LifeOsTokens.success : surfaces.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(18, 8, 18, 16),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SelectableText(
                displayed,
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: _showRaw ? 13 : 14.5,
                  color: LifeOsTokens.success,
                  height: 1.55,
                  letterSpacing: _showRaw ? 0.1 : 0.25,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CalloutBox extends StatelessWidget {
  const _CalloutBox({
    required this.kind,
    required this.title,
    required this.body,
    required this.resolvedKeys,
    required this.surfaces,
    required this.buildRichLine,
  });

  final String kind;
  final String title;
  final String body;
  final Set<String> resolvedKeys;
  final LifeOsSurfaceColors surfaces;
  final Widget Function(
    String line, {
    required TextStyle baseStyle,
    required Set<String> resolvedKeys,
    required LifeOsSurfaceColors surfaces,
    TextAlign textAlign,
  }) buildRichLine;

  @override
  Widget build(BuildContext context) {
    final color = switch (kind) {
      'TIP' || 'HINT' || 'SUCCESS' || 'SUMMARY' => LifeOsTokens.success,
      'WARNING' || 'CAUTION' || 'QUESTION' => LifeOsTokens.warning,
      'DANGER' || 'BUG' || 'ERROR' => LifeOsTokens.error,
      'IMPORTANT' || 'EXAMPLE' => LifeOsTokens.secondary,
      _ => LifeOsTokens.highlightCyan,
    };
    final icon = switch (kind) {
      'TIP' || 'HINT' => LifeOsIcons.sparkles,
      'WARNING' || 'CAUTION' || 'DANGER' => LifeOsIcons.alertTriangle,
      'QUESTION' => LifeOsIcons.help,
      'IMPORTANT' => LifeOsIcons.alertCircle,
      'EXAMPLE' => LifeOsIcons.layers,
      'SUMMARY' => LifeOsIcons.checkDouble,
      _ => LifeOsIcons.info,
    };

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 10),
      padding: const EdgeInsetsDirectional.fromSTEB(14, 11, 14, 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.075),
        borderRadius: const BorderRadiusDirectional.only(
          topEnd: Radius.circular(8),
          bottomEnd: Radius.circular(8),
        ),
        border: Border(left: BorderSide(color: color, width: 3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 8),
              Text(
                title,
                style: LifeOsTokens.label(
                  color: color,
                  weight: LifeOsTokens.weightSemibold,
                  size: 12.8,
                ),
              ),
            ],
          ),
          if (body.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            for (final line in body.split('\n'))
              buildRichLine(
                line,
                baseStyle: LifeOsTokens.bodySmall(
                  color: Theme.of(context).colorScheme.onSurface,
                  size: 13.6,
                  height: 1.58,
                ),
                resolvedKeys: resolvedKeys,
                surfaces: surfaces,
                textAlign: TextAlign.start,
              ),
          ],
        ],
      ),
    );
  }
}
