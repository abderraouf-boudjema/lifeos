import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../domain/live_markdown_parser.dart';

/// Cursor-aware `TextEditingController` delivering true single-surface,
/// Obsidian-style Live Preview directly inside Flutter's native `TextField`.
///
/// Guarantees a strict 1:1 plain-text mapping (`span.toPlainText() == text`)
/// so cursor positioning, arrow keys, cross-paragraph selection, IME input,
/// copy/paste, and `UndoHistoryController` undo/redo remain 100% native.
class LivePreviewTextEditingController extends TextEditingController {
  LivePreviewTextEditingController({super.text});

  bool _livePreviewEnabled = true;
  Set<String> _resolvedNoteKeys = const <String>{};

  String _cachedText = '';
  LiveMarkdownDocument _cachedDoc =
      const LiveMarkdownDocument(blocks: [], groups: [], lines: []);

  bool get livePreviewEnabled => _livePreviewEnabled;
  set livePreviewEnabled(bool value) {
    if (_livePreviewEnabled == value) return;
    _livePreviewEnabled = value;
    notifyListeners();
  }

  Set<String> get resolvedNoteKeys => _resolvedNoteKeys;
  set resolvedNoteKeys(Set<String> value) {
    if (_sameSet(_resolvedNoteKeys, value)) return;
    _resolvedNoteKeys = value;
    notifyListeners();
  }

  LiveMarkdownDocument get document {
    if (text != _cachedText) {
      _cachedText = text;
      _cachedDoc = LiveMarkdownParser.parse(text);
    }
    return _cachedDoc;
  }

  /// Returns the inline token touching the current cursor, if any.
  LiveInlineToken? activeInlineToken() {
    if (!selection.isValid) return null;
    final offset = selection.baseOffset.clamp(0, text.length);
    final doc = document;
    final line = doc.lines.where((l) => offset >= l.start && offset <= l.end).firstOrNull;
    if (line == null) return null;
    final block = doc.blockAtOffset(offset);
    if (block?.kind == LiveBlockKind.codeBlock ||
        block?.kind == LiveBlockKind.mathBlock) {
      return null;
    }
    final tokens = LiveMarkdownParser.parseInline(
      line.text,
      baseOffset: line.start,
      resolvedNoteKeys: _resolvedNoteKeys,
    );
    for (final t in tokens) {
      if (t.touchesSelection(selection.start, selection.end)) return t;
    }
    return null;
  }

  /// Toggles `[ ]` ↔ `[x]` at the given [block] preserving valid selection/undo.
  void toggleCheckbox(LiveBlock block) {
    if (block.kind != LiveBlockKind.checkbox) return;
    if (block.bracketStart < 0 || block.bracketEnd > text.length) return;
    final replacement = block.checked ? '[ ]' : '[x]';
    final nextText = text.replaceRange(
      block.bracketStart,
      block.bracketEnd,
      replacement,
    );
    value = value.copyWith(
      text: nextText,
      composing: TextRange.empty,
    );
  }

  static bool _sameSet(Set<String> a, Set<String> b) {
    if (a.length != b.length) return false;
    return a.containsAll(b);
  }

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final doc = document;
    final baseStyle = style ?? const TextStyle(fontSize: 15, height: 1.72);
    final surfaces = LifeOsSurfaceColors.of(context);
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final onSurfaceVariant = Theme.of(context).colorScheme.onSurfaceVariant;

    if (!_livePreviewEnabled) {
      return _buildSourceSpan(
        doc: doc,
        baseStyle: baseStyle.copyWith(
          fontFamily: 'monospace',
          fontSize: 13.4,
          height: 1.68,
          color: onSurface,
        ),
        onSurfaceVariant: onSurfaceVariant,
      );
    }

    final selStart = selection.isValid ? selection.start : -1;
    final selEnd = selection.isValid ? selection.end : -1;
    final hasSelection = selStart >= 0 && selEnd >= 0;

    final collapsedSyntax = baseStyle.copyWith(
      fontSize: 0.01,
      letterSpacing: 0,
      color: Colors.transparent,
      height: 1.0,
    );

    final visibleSyntax = baseStyle.copyWith(
      fontFamily: 'monospace',
      fontSize: 12.2,
      color: surfaces.textMuted.withValues(alpha: 0.78),
      fontWeight: FontWeight.w400,
      fontStyle: FontStyle.normal,
      decoration: TextDecoration.none,
    );

    final children = <InlineSpan>[];

    for (int i = 0; i < doc.lines.length; i++) {
      final line = doc.lines[i];
      final block = doc.blocks[i];
      final isLineActive =
          hasSelection && block.containsSelection(selStart, selEnd);

      switch (block.kind) {
        case LiveBlockKind.codeBlock:
          children.add(
            TextSpan(
              text: line.text,
              style: baseStyle.copyWith(
                fontFamily: 'monospace',
                fontSize: 12.8,
                height: 1.56,
                color: block.isFenceLine
                    ? (isLineActive
                        ? surfaces.textMuted
                        : LifeOsTokens.highlightCyan.withValues(alpha: 0.52))
                    : LifeOsTokens.highlightCyan,
              ),
            ),
          );

        case LiveBlockKind.mathBlock:
          children.add(
            TextSpan(
              text: line.text,
              style: baseStyle.copyWith(
                fontFamily: 'monospace',
                fontSize: block.isFenceLine ? 12.0 : 13.8,
                height: 1.6,
                color: block.isFenceLine
                    ? LifeOsTokens.success.withValues(
                        alpha: isLineActive ? 0.85 : 0.42,
                      )
                    : LifeOsTokens.success,
              ),
            ),
          );

        case LiveBlockKind.horizontalRule:
          children.add(
            TextSpan(
              text: line.text,
              style: isLineActive
                  ? visibleSyntax
                  : collapsedSyntax.copyWith(fontSize: 0.01, height: 1.4),
            ),
          );

        case LiveBlockKind.table:
          final isHeader = block.isTableHeader;
          final isSep = block.isTableSeparator;
          children.add(
            TextSpan(
              text: line.text,
              style: baseStyle.copyWith(
                fontFamily: 'monospace',
                fontSize: 12.8,
                height: 1.65,
                fontWeight: isHeader ? FontWeight.w600 : FontWeight.w400,
                color: isSep
                    ? surfaces.textMuted.withValues(alpha: 0.42)
                    : (isHeader ? LifeOsTokens.highlightCyan : onSurface),
              ),
            ),
          );

        case LiveBlockKind.heading:
          final hStyle = _headingStyle(baseStyle, block.headingLevel, onSurface, onSurfaceVariant);
          final pLen = (block.prefixEnd - line.start).clamp(0, line.text.length);
          children.add(
            TextSpan(
              text: line.text.substring(0, pLen),
              style: isLineActive
                  ? visibleSyntax.copyWith(
                      fontSize: math.max(12.0, (hStyle.fontSize ?? 16) * 0.72),
                      color: LifeOsTokens.highlightCyan.withValues(alpha: 0.7),
                    )
                  : collapsedSyntax,
            ),
          );
          _appendInlineStyled(
            children: children,
            lineText: line.text,
            fromOffset: pLen,
            baseOffset: line.start,
            lineStyle: hStyle,
            visibleSyntax: visibleSyntax,
            collapsedSyntax: collapsedSyntax,
            selStart: selStart,
            selEnd: selEnd,
            hasSelection: hasSelection,
            surfaces: surfaces,
          );

        case LiveBlockKind.checkbox:
          final pLen = (block.prefixEnd - line.start).clamp(0, line.text.length);
          final bStart =
              (block.bracketStart - line.start).clamp(0, line.text.length);
          final bEnd =
              (block.bracketEnd - line.start).clamp(bStart, line.text.length);
          children.add(
            TextSpan(
              text: line.text.substring(0, bStart),
              style: isLineActive ? visibleSyntax : visibleSyntax.copyWith(
                color: surfaces.textMuted.withValues(alpha: 0.35),
              ),
            ),
          );
          children.add(
            TextSpan(
              text: line.text.substring(bStart, bEnd),
              style: baseStyle.copyWith(
                fontFamily: 'monospace',
                fontSize: 13.0,
                fontWeight: FontWeight.w600,
                color: block.checked
                    ? LifeOsTokens.success
                    : LifeOsTokens.highlightCyan,
                backgroundColor: (block.checked
                        ? LifeOsTokens.success
                        : LifeOsTokens.highlightCyan)
                    .withValues(alpha: 0.14),
              ),
            ),
          );
          if (pLen > bEnd) {
            children.add(
              TextSpan(
                text: line.text.substring(bEnd, pLen),
                style: baseStyle,
              ),
            );
          }
          final taskStyle = block.checked
              ? baseStyle.copyWith(
                  color: surfaces.textMuted,
                  decoration: TextDecoration.lineThrough,
                  decorationColor: surfaces.textMuted.withValues(alpha: 0.7),
                )
              : baseStyle.copyWith(color: onSurface);
          _appendInlineStyled(
            children: children,
            lineText: line.text,
            fromOffset: pLen,
            baseOffset: line.start,
            lineStyle: taskStyle,
            visibleSyntax: visibleSyntax,
            collapsedSyntax: collapsedSyntax,
            selStart: selStart,
            selEnd: selEnd,
            hasSelection: hasSelection,
            surfaces: surfaces,
          );

        case LiveBlockKind.callout:
          final calloutColor = _calloutColor(block.calloutKind);
          final pLen = (block.prefixEnd - line.start).clamp(0, line.text.length);
          final isHeaderLine = line.text.trimLeft().startsWith('>') &&
              line.text.contains('[!');
          children.add(
            TextSpan(
              text: line.text.substring(0, pLen),
              style: isLineActive
                  ? visibleSyntax.copyWith(
                      color: calloutColor.withValues(alpha: 0.85),
                    )
                  : collapsedSyntax,
            ),
          );
          final cStyle = isHeaderLine
              ? baseStyle.copyWith(
                  color: calloutColor,
                  fontWeight: FontWeight.w600,
                  fontSize: 14.0,
                )
              : baseStyle.copyWith(
                  color: onSurface,
                  fontSize: 14.0,
                  height: 1.62,
                );
          _appendInlineStyled(
            children: children,
            lineText: line.text,
            fromOffset: pLen,
            baseOffset: line.start,
            lineStyle: cStyle,
            visibleSyntax: visibleSyntax,
            collapsedSyntax: collapsedSyntax,
            selStart: selStart,
            selEnd: selEnd,
            hasSelection: hasSelection,
            surfaces: surfaces,
          );

        case LiveBlockKind.blockquote:
          final pLen = (block.prefixEnd - line.start).clamp(0, line.text.length);
          children.add(
            TextSpan(
              text: line.text.substring(0, pLen),
              style: isLineActive
                  ? visibleSyntax.copyWith(
                      color: LifeOsTokens.secondary.withValues(alpha: 0.85),
                    )
                  : collapsedSyntax,
            ),
          );
          _appendInlineStyled(
            children: children,
            lineText: line.text,
            fromOffset: pLen,
            baseOffset: line.start,
            lineStyle: baseStyle.copyWith(
              color: onSurfaceVariant,
              fontStyle: FontStyle.italic,
            ),
            visibleSyntax: visibleSyntax,
            collapsedSyntax: collapsedSyntax,
            selStart: selStart,
            selEnd: selEnd,
            hasSelection: hasSelection,
            surfaces: surfaces,
          );

        case LiveBlockKind.bulletList:
        case LiveBlockKind.orderedList:
          final pLen = (block.prefixEnd - line.start).clamp(0, line.text.length);
          children.add(
            TextSpan(
              text: line.text.substring(0, pLen),
              style: baseStyle.copyWith(
                fontFamily: 'monospace',
                fontSize: 13.5,
                color: LifeOsTokens.highlightCyan,
                fontWeight: FontWeight.w600,
              ),
            ),
          );
          _appendInlineStyled(
            children: children,
            lineText: line.text,
            fromOffset: pLen,
            baseOffset: line.start,
            lineStyle: baseStyle.copyWith(color: onSurface),
            visibleSyntax: visibleSyntax,
            collapsedSyntax: collapsedSyntax,
            selStart: selStart,
            selEnd: selEnd,
            hasSelection: hasSelection,
            surfaces: surfaces,
          );

        case LiveBlockKind.paragraph:
          _appendInlineStyled(
            children: children,
            lineText: line.text,
            fromOffset: 0,
            baseOffset: line.start,
            lineStyle: baseStyle.copyWith(color: onSurface),
            visibleSyntax: visibleSyntax,
            collapsedSyntax: collapsedSyntax,
            selStart: selStart,
            selEnd: selEnd,
            hasSelection: hasSelection,
            surfaces: surfaces,
          );
      }

      if (i < doc.lines.length - 1) {
        children.add(TextSpan(text: '\n', style: baseStyle));
      }
    }

    return TextSpan(style: baseStyle, children: children);
  }

  TextSpan _buildSourceSpan({
    required LiveMarkdownDocument doc,
    required TextStyle baseStyle,
    required Color onSurfaceVariant,
  }) {
    final children = <InlineSpan>[];
    for (int i = 0; i < doc.lines.length; i++) {
      final line = doc.lines[i];
      final block = doc.blocks[i];
      final color = switch (block.kind) {
        LiveBlockKind.heading => LifeOsTokens.highlightCyan,
        LiveBlockKind.codeBlock => LifeOsTokens.secondary,
        LiveBlockKind.mathBlock => LifeOsTokens.success,
        LiveBlockKind.callout => _calloutColor(block.calloutKind),
        LiveBlockKind.blockquote => onSurfaceVariant,
        _ => baseStyle.color,
      };
      children.add(
        TextSpan(
          text: line.text,
          style: baseStyle.copyWith(
            color: color,
            fontWeight: block.kind == LiveBlockKind.heading
                ? FontWeight.w600
                : FontWeight.w400,
          ),
        ),
      );
      if (i < doc.lines.length - 1) {
        children.add(TextSpan(text: '\n', style: baseStyle));
      }
    }
    return TextSpan(style: baseStyle, children: children);
  }

  void _appendInlineStyled({
    required List<InlineSpan> children,
    required String lineText,
    required int fromOffset,
    required int baseOffset,
    required TextStyle lineStyle,
    required TextStyle visibleSyntax,
    required TextStyle collapsedSyntax,
    required int selStart,
    required int selEnd,
    required bool hasSelection,
    required LifeOsSurfaceColors surfaces,
  }) {
    if (fromOffset >= lineText.length) return;
    final sub = lineText.substring(fromOffset);
    final tokens = LiveMarkdownParser.parseInline(
      sub,
      baseOffset: baseOffset + fromOffset,
      resolvedNoteKeys: _resolvedNoteKeys,
    );

    var cursor = fromOffset;
    for (final t in tokens) {
      final localStart = (t.start - baseOffset).clamp(fromOffset, lineText.length);
      final localEnd = (t.end - baseOffset).clamp(localStart, lineText.length);
      final localContentStart =
          (t.contentStart - baseOffset).clamp(localStart, localEnd);
      final localContentEnd =
          (t.contentEnd - baseOffset).clamp(localContentStart, localEnd);

      if (localStart > cursor) {
        children.add(
          TextSpan(
            text: lineText.substring(cursor, localStart),
            style: lineStyle,
          ),
        );
      }

      final isActive = hasSelection && t.touchesSelection(selStart, selEnd);
      final syntaxStyle = isActive ? visibleSyntax : collapsedSyntax;

      // Opening syntax delimiter (e.g., **, *, [[Target|, [, `, $)
      if (localContentStart > localStart) {
        children.add(
          TextSpan(
            text: lineText.substring(localStart, localContentStart),
            style: syntaxStyle,
          ),
        );
      }

      // Styled inner content
      if (localContentEnd > localContentStart) {
        final contentStyle = _inlineContentStyle(t, lineStyle, surfaces);
        children.add(
          TextSpan(
            text: lineText.substring(localContentStart, localContentEnd),
            style: contentStyle,
          ),
        );
      }

      // Closing syntax delimiter (e.g., **, *, ]], ](url), `, $)
      if (localEnd > localContentEnd) {
        children.add(
          TextSpan(
            text: lineText.substring(localContentEnd, localEnd),
            style: syntaxStyle,
          ),
        );
      }

      cursor = localEnd;
    }

    if (cursor < lineText.length) {
      children.add(
        TextSpan(text: lineText.substring(cursor), style: lineStyle),
      );
    }
  }

  TextStyle _inlineContentStyle(
    LiveInlineToken token,
    TextStyle base,
    LifeOsSurfaceColors surfaces,
  ) {
    return switch (token.kind) {
      LiveInlineKind.boldItalic => base.copyWith(
          fontWeight: FontWeight.w700,
          fontStyle: FontStyle.italic,
        ),
      LiveInlineKind.bold => base.copyWith(fontWeight: FontWeight.w700),
      LiveInlineKind.italic => base.copyWith(fontStyle: FontStyle.italic),
      LiveInlineKind.strikethrough => base.copyWith(
          decoration: TextDecoration.lineThrough,
          color: surfaces.textMuted,
        ),
      LiveInlineKind.highlight => base.copyWith(
          backgroundColor: LifeOsTokens.warning.withValues(alpha: 0.24),
          color: const Color(0xFFFFE5A3),
        ),
      LiveInlineKind.inlineCode => base.copyWith(
          fontFamily: 'monospace',
          fontSize: (base.fontSize ?? 14.5) - 1.5,
          color: LifeOsTokens.highlightCyan,
          backgroundColor: surfaces.cardElevated,
        ),
      LiveInlineKind.inlineMath => base.copyWith(
          fontFamily: 'monospace',
          fontSize: (base.fontSize ?? 14.5) - 0.8,
          fontStyle: FontStyle.italic,
          color: LifeOsTokens.success,
          backgroundColor: LifeOsTokens.success.withValues(alpha: 0.11),
        ),
      LiveInlineKind.wikiLink => base.copyWith(
          color: token.exists
              ? LifeOsTokens.highlightCyan
              : LifeOsTokens.secondary,
          fontWeight: FontWeight.w500,
          decoration: TextDecoration.underline,
          decorationStyle: token.exists
              ? TextDecorationStyle.solid
              : TextDecorationStyle.dashed,
          decorationColor: (token.exists
                  ? LifeOsTokens.highlightCyan
                  : LifeOsTokens.secondary)
              .withValues(alpha: 0.65),
        ),
      LiveInlineKind.markdownLink => base.copyWith(
          color: LifeOsTokens.highlightCyan,
          decoration: TextDecoration.underline,
          decorationColor: LifeOsTokens.highlightCyan.withValues(alpha: 0.55),
        ),
      LiveInlineKind.tag => base.copyWith(
          fontSize: (base.fontSize ?? 14.5) - 1.6,
          color: LifeOsTokens.secondary,
          backgroundColor: LifeOsTokens.secondary.withValues(alpha: 0.14),
        ),
    };
  }

  TextStyle _headingStyle(
    TextStyle base,
    int level,
    Color onSurface,
    Color onSurfaceVariant,
  ) {
    return switch (level) {
      1 => base.copyWith(
          fontSize: 25,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.5,
          height: 1.42,
          color: onSurface,
        ),
      2 => base.copyWith(
          fontSize: 20.5,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.35,
          height: 1.45,
          color: onSurface,
        ),
      3 => base.copyWith(
          fontSize: 17.2,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
          height: 1.48,
          color: onSurface,
        ),
      4 => base.copyWith(
          fontSize: 15.4,
          fontWeight: FontWeight.w600,
          height: 1.5,
          color: onSurface,
        ),
      5 => base.copyWith(
          fontSize: 14.2,
          fontWeight: FontWeight.w600,
          height: 1.52,
          color: onSurfaceVariant,
        ),
      _ => base.copyWith(
          fontSize: 13.4,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
          height: 1.52,
          color: onSurfaceVariant,
        ),
    };
  }

  static Color _calloutColor(String kind) => switch (kind) {
        'TIP' || 'HINT' || 'SUCCESS' || 'SUMMARY' => LifeOsTokens.success,
        'WARNING' || 'CAUTION' || 'QUESTION' => LifeOsTokens.warning,
        'DANGER' || 'BUG' || 'ERROR' => LifeOsTokens.error,
        'IMPORTANT' || 'EXAMPLE' => LifeOsTokens.secondary,
        _ => LifeOsTokens.highlightCyan,
      };
}

/// Paints calm, Obsidian-style block backdrops (blockquote bars, callout cards,
/// code block surfaces, LaTeX math cards, table frames & horizontal rules)
/// directly behind the single editable `TextField`.
class LiveBlockBackdropPainter extends CustomPainter {
  const LiveBlockBackdropPainter({
    required this.span,
    required this.groups,
    required this.textDirection,
    required this.surfaces,
  });

  final TextSpan span;
  final List<LiveBlockGroup> groups;
  final TextDirection textDirection;
  final LifeOsSurfaceColors surfaces;

  @override
  void paint(Canvas canvas, Size size) {
    if (groups.isEmpty || size.width <= 0) return;
    // Stay snappy on very large documents.
    final renderGroups = groups.length > 80 ? groups.take(80) : groups;

    final tp = TextPainter(
      text: span,
      textDirection: textDirection,
    )..layout(maxWidth: size.width);

    final plainLen = span.toPlainText().length;
    for (final g in renderGroups) {
      final safeStart = g.start.clamp(0, plainLen);
      final safeEnd = math.max(safeStart, g.end.clamp(0, plainLen));
      final boxes = tp.getBoxesForSelection(
        TextSelection(baseOffset: safeStart, extentOffset: safeEnd),
      );

      double top;
      double bottom;
      if (boxes.isNotEmpty) {
        top = boxes.first.top;
        bottom = boxes.last.bottom;
        for (final b in boxes) {
          if (b.top < top) top = b.top;
          if (b.bottom > bottom) bottom = b.bottom;
        }
      } else {
        final caret = tp.getOffsetForCaret(
          TextPosition(offset: safeStart),
          Rect.zero,
        );
        top = caret.dy;
        bottom = caret.dy + 22;
      }

      if (g.kind == LiveBlockKind.horizontalRule) {
        final y = (top + bottom) / 2;
        canvas.drawLine(
          Offset(0, y),
          Offset(size.width, y),
          Paint()
            ..color = surfaces.subtleBorder.withValues(alpha: 0.9)
            ..strokeWidth = 1.0,
        );
        continue;
      }

      final rect = Rect.fromLTRB(-10, top - 4, size.width + 10, bottom + 4);
      final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(8));

      switch (g.kind) {
        case LiveBlockKind.codeBlock:
          canvas.drawRRect(
            rrect,
            Paint()..color = surfaces.sidebarBackground.withValues(alpha: 0.92),
          );
          canvas.drawRRect(
            rrect,
            Paint()
              ..color = surfaces.subtleBorder
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.0,
          );
          if (g.language.isNotEmpty) {
            _paintCornerBadge(canvas, g.language, rect.right - 8, rect.top + 5,
                surfaces.textMuted);
          }

        case LiveBlockKind.mathBlock:
          canvas.drawRRect(
            rrect,
            Paint()..color = LifeOsTokens.success.withValues(alpha: 0.065),
          );
          canvas.drawRRect(
            rrect,
            Paint()
              ..color = LifeOsTokens.success.withValues(alpha: 0.22)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.0,
          );
          _paintCornerBadge(
            canvas,
            'LaTeX',
            rect.right - 8,
            rect.top + 5,
            LifeOsTokens.success.withValues(alpha: 0.72),
          );

        case LiveBlockKind.callout:
          final c = LivePreviewTextEditingController._calloutColor(g.calloutKind);
          canvas.drawRRect(
            rrect,
            Paint()..color = c.withValues(alpha: 0.075),
          );
          canvas.drawRect(
            Rect.fromLTRB(rect.left, rect.top, rect.left + 3, rect.bottom),
            Paint()..color = c,
          );

        case LiveBlockKind.blockquote:
          canvas.drawRRect(
            rrect,
            Paint()..color = LifeOsTokens.secondary.withValues(alpha: 0.055),
          );
          canvas.drawRect(
            Rect.fromLTRB(rect.left, rect.top, rect.left + 2.5, rect.bottom),
            Paint()..color = LifeOsTokens.secondary.withValues(alpha: 0.85),
          );

        case LiveBlockKind.table:
          canvas.drawRRect(
            rrect,
            Paint()..color = surfaces.cardBackground.withValues(alpha: 0.42),
          );
          canvas.drawRRect(
            rrect,
            Paint()
              ..color = surfaces.subtleBorder
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.0,
          );

        default:
          break;
      }
    }
  }

  void _paintCornerBadge(
    Canvas canvas,
    String text,
    double right,
    double top,
    Color color,
  ) {
    final badge = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: 'monospace',
          fontSize: 9.5,
          color: color,
        ),
      ),
      textDirection: textDirection,
    )..layout();
    badge.paint(canvas, Offset(right - badge.width, top));
  }

  @override
  bool shouldRepaint(covariant LiveBlockBackdropPainter old) =>
      old.span != span || old.groups != groups;
}
