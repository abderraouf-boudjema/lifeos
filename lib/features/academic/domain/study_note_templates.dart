import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_icons.dart';
import '../../../core/theme/design_tokens.dart';
import 'academic_note_models.dart';

/// Structured academic note template created on demand when the user selects it.
/// Never auto-inserts placeholder notes into the database.
@immutable
class StudyNoteTemplate {
  const StudyNoteTemplate({
    required this.id,
    required this.name,
    required this.description,
    required this.defaultTitle,
    required this.noteType,
    required this.defaultTags,
    required this.icon,
    required this.accentColor,
    required this.content,
  });

  final String id;
  final String name;
  final String description;
  final String defaultTitle;
  final AcademicNoteType noteType;
  final List<String> defaultTags;
  final IconData icon;
  final Color accentColor;
  final String content;

  String resolveTitle(DateTime now) =>
      defaultTitle.replaceAll('{DATE}', DateFormat('yyyy-MM-dd').format(now));

  String resolveContent(DateTime now) =>
      content.replaceAll('{DATE}', DateFormat('yyyy-MM-dd').format(now));
}

const List<StudyNoteTemplate> kStudyNoteTemplates = <StudyNoteTemplate>[
  StudyNoteTemplate(
    id: 'lecture_note',
    name: 'Lecture Note',
    description: 'Structured class or seminar notes with equations & questions',
    defaultTitle: 'Lecture — {DATE}',
    noteType: AcademicNoteType.literature,
    defaultTags: ['lecture'],
    icon: LifeOsIcons.academic,
    accentColor: LifeOsTokens.highlightCyan,
    content: '''
> [!NOTE] Lecture Overview
> Date: {DATE} · Lecturer / Course: 

## Learning Objectives
- [ ] Understand the core principle
- [ ] Work through key derivation

## Core Concepts
- 

## Key Equations & Proofs
\$\$
f(x) = 
\$\$

## Worked Example
- 

## Open Questions
- [ ] 

## Summary & Linked Notes
- 
''',
  ),
  StudyNoteTemplate(
    id: 'math_derivation',
    name: 'Math Derivation / Proof',
    description: 'Theorem, assumptions, step-by-step LaTeX proof & edge cases',
    defaultTitle: 'Theorem / Derivation',
    noteType: AcademicNoteType.permanent,
    defaultTags: ['math', 'proof'],
    icon: LifeOsIcons.sparkles,
    accentColor: LifeOsTokens.secondary,
    content: '''
> [!IMPORTANT] Statement
> State the theorem or identity precisely.

## Assumptions & Definitions
- 

## Derivation / Proof
\$\$
\\begin{aligned}
% Step 1
\\end{aligned}
\$\$

## Physical / Intuitive Meaning
- 

## Special Cases & Limits
| Case | Condition | Result |
| --- | --- | --- |
| Limit 1 | | |

## Related Theorems
- 
''',
  ),
  StudyNoteTemplate(
    id: 'paper_summary',
    name: 'Research Paper',
    description: 'Literature note for papers, articles & textbooks',
    defaultTitle: 'Paper — Author (Year)',
    noteType: AcademicNoteType.literature,
    defaultTags: ['paper', 'literature'],
    icon: LifeOsIcons.resource,
    accentColor: LifeOsTokens.highlightCyan,
    content: '''
> [!NOTE] Citation & Core Thesis
> Summarize the main claim in 1–2 sentences.

## Methodology
- 

## Key Findings
- 

## Important Equations / Data
\$\$

\$\$

## Critique & Limitations
- 

## Quotes
> 

## Connected Notes
- 
''',
  ),
  StudyNoteTemplate(
    id: 'atomic_concept',
    name: 'Atomic Concept',
    description: 'One concise, self-contained permanent Zettelkasten idea',
    defaultTitle: 'Untitled Concept',
    noteType: AcademicNoteType.permanent,
    defaultTags: [],
    icon: LifeOsIcons.layers,
    accentColor: LifeOsTokens.secondary,
    content: '''
## Core Idea


## Intuition & Example


## Counterexample / Boundary


## Connections
- 
''',
  ),
  StudyNoteTemplate(
    id: 'moc_index',
    name: 'Map of Content (MOC)',
    description: 'Topic hub linking related concepts into a study map',
    defaultTitle: 'MOC — Topic',
    noteType: AcademicNoteType.moc,
    defaultTags: ['moc'],
    icon: LifeOsIcons.version,
    accentColor: LifeOsTokens.success,
    content: '''
> [!TIP] Map of Content
> High-level navigation note organizing key concepts for this topic.

## Core Pillars
1. 
2. 
3. 

## Key Notes
- 

## Suggested Reading Order
- [ ] 

## Open Questions
- [ ] 
''',
  ),
  StudyNoteTemplate(
    id: 'daily_study',
    name: 'Daily Study Log',
    description: 'Plan study blocks, capture learnings & queue review items',
    defaultTitle: '{DATE}',
    noteType: AcademicNoteType.fleeting,
    defaultTags: ['daily'],
    icon: LifeOsIcons.calendarSingle,
    accentColor: LifeOsTokens.warning,
    content: '''
# {DATE}

> [!TIP] Today’s Focus
> One concrete outcome to achieve.

## Study Plan
- [ ] 

## Key Learnings & Captures
- 

## Review Next Session
- [ ] 

## Linked Ideas
- 
''',
  ),
  StudyNoteTemplate(
    id: 'fleeting_capture',
    name: 'Quick Capture',
    description: 'Raw fleeting note to process into permanent ideas later',
    defaultTitle: 'Capture — {DATE}',
    noteType: AcademicNoteType.fleeting,
    defaultTags: ['fleeting'],
    icon: LifeOsIcons.zap,
    accentColor: LifeOsTokens.warning,
    content: '''
- 

## To Process
- [ ] Distill into permanent note
- [ ] Link to relevant MOC
''',
  ),
];
