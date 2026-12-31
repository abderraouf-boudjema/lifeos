import 'academic_note_models.dart';

/// Pure-Dart Obsidian/Zettelkasten parser for `[[wikilinks]]`, `#tags`,
/// heading outlines, related-note scoring, LaTeX readability previews,
/// Zettel ID generation, and unlinked mention discovery.
final class ZettelLinkMatch {
  const ZettelLinkMatch({
    required this.raw,
    required this.target,
    required this.display,
  });

  final String raw;
  final String target;
  final String display;
}

final class ZettelHeading {
  const ZettelHeading({
    required this.level,
    required this.text,
    required this.lineIndex,
  });

  final int level;
  final String text;
  final int lineIndex;
}

final class RelatedNoteSuggestion {
  const RelatedNoteSuggestion({
    required this.note,
    required this.score,
    required this.reasons,
  });

  final AcademicNote note;
  final int score;
  final List<String> reasons;
}

final class ZettelParser {
  ZettelParser._();

  static final RegExp _wikiLinkRegex = RegExp(r'\[\[([^\[\]\n]+)\]\]');
  static final RegExp _inlineTagRegex = RegExp(
    r'(?:^|\s)#([a-zA-Z][a-zA-Z0-9_/-]*)',
    multiLine: true,
  );
  static final RegExp _headingRegex = RegExp(r'^(#{1,4})\s+(.+?)\s*$');

  /// Generates a clean timestamp Zettel ID (`YYYYMMDDHHmm`).
  static String generateZettelId(DateTime utcNow) {
    final l = utcNow.toLocal();
    final y = l.year.toString().padLeft(4, '0');
    final m = l.month.toString().padLeft(2, '0');
    final d = l.day.toString().padLeft(2, '0');
    final h = l.hour.toString().padLeft(2, '0');
    final min = l.minute.toString().padLeft(2, '0');
    return '$y$m$d$h$min';
  }

  /// Extracts all `[[Target]]` and `[[Target|Alias]]` wikilinks from [content].
  static List<ZettelLinkMatch> extractWikiLinks(String content) {
    final matches = <ZettelLinkMatch>[];
    for (final m in _wikiLinkRegex.allMatches(content)) {
      final inner = m.group(1)!.trim();
      if (inner.isEmpty) continue;
      final pipeIdx = inner.indexOf('|');
      if (pipeIdx >= 0) {
        final target = inner.substring(0, pipeIdx).trim();
        final alias = inner.substring(pipeIdx + 1).trim();
        if (target.isEmpty) continue;
        matches.add(
          ZettelLinkMatch(
            raw: m.group(0)!,
            target: target,
            display: alias.isEmpty ? target : alias,
          ),
        );
      } else {
        matches.add(
          ZettelLinkMatch(raw: m.group(0)!, target: inner, display: inner),
        );
      }
    }
    return matches;
  }

  /// Extracts lowercase `#tags` from Markdown body while ignoring `# heading` lines
  /// and content inside fenced code blocks.
  static Set<String> extractInlineTags(String content) {
    final stripped = _stripCodeAndMathBlocks(content);
    final tags = <String>{};
    for (final m in _inlineTagRegex.allMatches(stripped)) {
      final tag = m.group(1)?.trim().toLowerCase();
      if (tag != null && tag.isNotEmpty) {
        tags.add(tag);
      }
    }
    return tags;
  }

  /// Extracts document headings (H1–H4) while skipping fenced code & `$$` math blocks.
  static List<ZettelHeading> extractHeadings(String content) {
    final lines = content.split('\n');
    final out = <ZettelHeading>[];
    var inCode = false;
    var inMath = false;

    for (int i = 0; i < lines.length; i++) {
      final trimmed = lines[i].trim();
      if (trimmed.startsWith('```') && !inMath) {
        inCode = !inCode;
        continue;
      }
      if (inCode) continue;
      if (trimmed == r'$$') {
        inMath = !inMath;
        continue;
      }
      if (inMath) continue;

      final match = _headingRegex.firstMatch(trimmed);
      if (match != null) {
        final level = match.group(1)!.length;
        final text = match.group(2)!.replaceAll(RegExp(r'\s+#+$'), '').trim();
        if (text.isNotEmpty) {
          out.add(ZettelHeading(level: level, text: text, lineIndex: i));
        }
      }
    }
    return out;
  }

  /// Scores related notes from real metadata: shared tags, shared subject, and
  /// 2-hop graph connections (excluding self and directly linked notes).
  static List<RelatedNoteSuggestion> computeRelatedNotes({
    required AcademicNote target,
    required List<AcademicNote> allNotes,
    required List<AcademicNoteLink> links,
    int limit = 6,
  }) {
    final directNeighbors = <String>{};
    final adj = <String, Set<String>>{};
    for (final l in links) {
      adj.putIfAbsent(l.sourceNoteId, () => <String>{}).add(l.targetNoteId);
      adj.putIfAbsent(l.targetNoteId, () => <String>{}).add(l.sourceNoteId);
      if (l.sourceNoteId == target.id) directNeighbors.add(l.targetNoteId);
      if (l.targetNoteId == target.id) directNeighbors.add(l.sourceNoteId);
    }

    final twoHop = <String, int>{};
    for (final nb in directNeighbors) {
      for (final second in adj[nb] ?? const <String>{}) {
        if (second != target.id && !directNeighbors.contains(second)) {
          twoHop[second] = (twoHop[second] ?? 0) + 1;
        }
      }
    }

    final targetTags = target.tags.toSet();
    final suggestions = <RelatedNoteSuggestion>[];

    for (final n in allNotes) {
      if (n.id == target.id || directNeighbors.contains(n.id)) continue;
      var score = 0;
      final reasons = <String>[];

      final sharedTags =
          n.tags.where((t) => targetTags.contains(t)).toList(growable: false);
      if (sharedTags.isNotEmpty) {
        score += sharedTags.length * 3;
        reasons.add(
          sharedTags.length == 1
              ? '#${sharedTags.first}'
              : '${sharedTags.length} shared tags',
        );
      }

      if (target.subjectId != null &&
          target.subjectId!.isNotEmpty &&
          n.subjectId == target.subjectId) {
        score += 2;
        reasons.add('Same subject');
      }

      final mutual = twoHop[n.id] ?? 0;
      if (mutual > 0) {
        score += mutual * 4;
        reasons.add(
          mutual == 1 ? '1 mutual link' : '$mutual mutual links',
        );
      }

      if (score > 0) {
        suggestions.add(
          RelatedNoteSuggestion(note: n, score: score, reasons: reasons),
        );
      }
    }

    suggestions.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;
      return b.note.updatedAt.compareTo(a.note.updatedAt);
    });

    return suggestions.take(limit).toList(growable: false);
  }

  /// Returns a short context snippet showing where [target] appears in [content].
  static String extractSnippet(String content, String target) {
    final lower = content.toLowerCase();
    final idx = lower.indexOf(target.toLowerCase());
    if (idx < 0) {
      final firstLine = content
          .split('\n')
          .map((l) => l.trim())
          .firstWhere(
            (l) => l.isNotEmpty && !l.startsWith('```') && l != r'$$',
            orElse: () => '',
          );
      return firstLine.length > 96
          ? '${firstLine.substring(0, 96)}…'
          : firstLine;
    }
    final start = (idx - 28).clamp(0, content.length);
    final end = (idx + target.length + 58).clamp(0, content.length);
    final raw = content.substring(start, end).replaceAll('\n', ' ').trim();
    return '${start > 0 ? '…' : ''}$raw${end < content.length ? '…' : ''}';
  }

  /// Computes basic word count for the note inspector and status bar.
  static int countWords(String content) {
    final trimmed = content.trim();
    if (trimmed.isEmpty) return 0;
    return trimmed.split(RegExp(r'\s+')).length;
  }

  /// Estimates reading time in minutes at ~200 words per minute.
  static int estimateReadingMinutes(String content) {
    final words = countWords(content);
    if (words == 0) return 0;
    return (words / 200).ceil().clamp(1, 999);
  }

  /// Lightweight pure-Dart LaTeX → Unicode preview for study equations.
  /// Never mutates stored raw LaTeX — only used for optional visual preview.
  static String formatLatexPreview(String tex) {
    var out = tex.trim();
    // Simple fractions: \frac{a}{b} -> (a)/(b)
    final fracRegex = RegExp(r'\\d?frac\{([^{}]+)\}\{([^{}]+)\}');
    for (int i = 0; i < 3 && fracRegex.hasMatch(out); i++) {
      out = out.replaceAllMapped(
        fracRegex,
        (m) => '(${m.group(1)}) / (${m.group(2)})',
      );
    }
    // Square roots: \sqrt{x} -> √(x)
    out = out.replaceAllMapped(
      RegExp(r'\\sqrt\{([^{}]+)\}'),
      (m) => '√(${m.group(1)})',
    );
    // \text{...} / \mathrm{...} / \mathbf{...}
    out = out.replaceAllMapped(
      RegExp(r'\\(?:text|mathrm|mathbf|mathcal|mathbb)\{([^{}]+)\}'),
      (m) => m.group(1)!,
    );
    // Common symbols
    const replacements = <String, String>{
      r'\alpha': 'α',
      r'\beta': 'β',
      r'\gamma': 'γ',
      r'\delta': 'δ',
      r'\Delta': 'Δ',
      r'\epsilon': 'ε',
      r'\varepsilon': 'ε',
      r'\zeta': 'ζ',
      r'\eta': 'η',
      r'\theta': 'θ',
      r'\Theta': 'Θ',
      r'\lambda': 'λ',
      r'\Lambda': 'Λ',
      r'\mu': 'μ',
      r'\nu': 'ν',
      r'\xi': 'ξ',
      r'\pi': 'π',
      r'\Pi': 'Π',
      r'\rho': 'ρ',
      r'\sigma': 'σ',
      r'\Sigma': 'Σ',
      r'\tau': 'τ',
      r'\phi': 'φ',
      r'\varphi': 'φ',
      r'\Phi': 'Φ',
      r'\psi': 'ψ',
      r'\Psi': 'Ψ',
      r'\omega': 'ω',
      r'\Omega': 'Ω',
      r'\Gamma': 'Γ',
      r'\infty': '∞',
      r'\partial': '∂',
      r'\nabla': '∇',
      r'\int': '∫',
      r'\iint': '∬',
      r'\oint': '∮',
      r'\sum': '∑',
      r'\prod': '∏',
      r'\pm': '±',
      r'\mp': '∓',
      r'\times': '×',
      r'\cdot': '·',
      r'\div': '÷',
      r'\neq': '≠',
      r'\ne': '≠',
      r'\approx': '≈',
      r'\equiv': '≡',
      r'\leq': '≤',
      r'\le': '≤',
      r'\geq': '≥',
      r'\ge': '≥',
      r'\ll': '≪',
      r'\gg': '≫',
      r'\rightarrow': '→',
      r'\to': '→',
      r'\leftarrow': '←',
      r'\Rightarrow': '⇒',
      r'\Leftarrow': '⇐',
      r'\Leftrightarrow': '⇔',
      r'\iff': '⟺',
      r'\forall': '∀',
      r'\exists': '∃',
      r'\in': '∈',
      r'\notin': '∉',
      r'\subset': '⊂',
      r'\subseteq': '⊆',
      r'\cup': '∪',
      r'\cap': '∩',
      r'\emptyset': '∅',
      r'\hbar': 'ℏ',
      r'\propto': '∝',
      r'\degree': '°',
      r'\ldots': '…',
      r'\cdots': '⋯',
      r'\quad': '  ',
      r'\qquad': '    ',
      r'\left': '',
      r'\right': '',
      r'\,': ' ',
      r'\;': ' ',
    };
    final keys = replacements.keys.toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    for (final k in keys) {
      out = out.replaceAll(k, replacements[k]!);
    }
    return out;
  }

  static String _stripCodeAndMathBlocks(String content) {
    final lines = content.split('\n');
    final buf = StringBuffer();
    var inCode = false;
    var inMath = false;
    for (final line in lines) {
      final t = line.trim();
      if (t.startsWith('```') && !inMath) {
        inCode = !inCode;
        continue;
      }
      if (t == r'$$' && !inCode) {
        inMath = !inMath;
        continue;
      }
      if (!inCode && !inMath) {
        buf.writeln(line);
      }
    }
    return buf.toString();
  }
}
