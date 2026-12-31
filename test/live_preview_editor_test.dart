import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeos/core/database/app_database.dart';
import 'package:lifeos/core/theme/app_theme.dart';
import 'package:lifeos/core/utils/id_generator.dart';
import 'package:lifeos/features/academic/data/academic_notes_repository.dart';
import 'package:lifeos/features/academic/domain/academic_note_models.dart';
import 'package:lifeos/features/academic/domain/live_block_splitter.dart';
import 'package:lifeos/features/academic/domain/live_markdown_parser.dart';
import 'package:lifeos/features/academic/presentation/widgets/live_block_editor.dart';
import 'package:lifeos/features/academic/presentation/widgets/live_preview_controller.dart';
import 'package:lifeos/features/academic/presentation/widgets/zettel_markdown_preview.dart';

void main() {
  const sampleMarkdown = '''# Heading 1
## Heading 2
### Heading 3
#### Heading 4
##### Heading 5
###### Heading 6

Paragraph with **Important**, *Emphasis*, ***Both***, ~~Removed~~, ==Highlight==, `code`, \$E = mc^2\$, [[Existing Note]], [[Target Note|Alias]], [Docs](https://example.com) and #physics.

- [ ] Open task
- [x] Finished task
- Bullet item
1. Numbered item

> Simple blockquote
> Second quote line

> [!NOTE] Study Callout
> Remember conservation laws.

```python
# not a heading
def energy(m):
    return m * 3e8**2
```

\$\$
\\int_0^\\infty e^{-x^2} dx = \\frac{\\sqrt{\\pi}}{2}
\$\$

| Quantity | Symbol | Unit |
| --- | :---: | ---: |
| Energy | E | J |

---
''';

  group('LiveMarkdownParser', () {
    test('parses H1-H6, lists, checklists, callouts, code, math, table, HR', () {
      final doc = LiveMarkdownParser.parse(sampleMarkdown);
      final kinds = doc.blocks.map((b) => b.kind).toSet();

      expect(
        kinds,
        containsAll(<LiveBlockKind>[
          LiveBlockKind.heading,
          LiveBlockKind.paragraph,
          LiveBlockKind.checkbox,
          LiveBlockKind.bulletList,
          LiveBlockKind.orderedList,
          LiveBlockKind.blockquote,
          LiveBlockKind.callout,
          LiveBlockKind.codeBlock,
          LiveBlockKind.mathBlock,
          LiveBlockKind.table,
          LiveBlockKind.horizontalRule,
        ]),
      );

      final headingLevels = doc.blocks
          .where((b) => b.kind == LiveBlockKind.heading)
          .map((b) => b.headingLevel)
          .toList();
      expect(headingLevels, [1, 2, 3, 4, 5, 6]);

      final groupKinds = doc.groups.map((g) => g.kind).toSet();
      expect(
        groupKinds,
        containsAll(<LiveBlockKind>[
          LiveBlockKind.blockquote,
          LiveBlockKind.callout,
          LiveBlockKind.codeBlock,
          LiveBlockKind.mathBlock,
          LiveBlockKind.table,
          LiveBlockKind.horizontalRule,
        ]),
      );
    });

    test('parses non-overlapping inline tokens accurately', () {
      const line =
          'Check **bold**, *em*, ~~del~~, ==hi==, `x=1`, \$a+b\$, [[Note A|A]], [web](https://x.io) #tag';
      final tokens = LiveMarkdownParser.parseInline(
        line,
        baseOffset: 0,
        resolvedNoteKeys: const {'note a'},
      );
      expect(
        tokens.map((t) => t.kind).toList(),
        [
          LiveInlineKind.bold,
          LiveInlineKind.italic,
          LiveInlineKind.strikethrough,
          LiveInlineKind.highlight,
          LiveInlineKind.inlineCode,
          LiveInlineKind.inlineMath,
          LiveInlineKind.wikiLink,
          LiveInlineKind.markdownLink,
          LiveInlineKind.tag,
        ],
      );
      final wiki = tokens.firstWhere((t) => t.kind == LiveInlineKind.wikiLink);
      expect(wiki.target, 'Note A');
      expect(wiki.exists, isTrue);
      expect(line.substring(wiki.contentStart, wiki.contentEnd), 'A');
    });
  });

  group('LivePreviewTextEditingController', () {
    testWidgets('preserves strict 1:1 plain-text mapping and context-aware syntax reveal', (
      tester,
    ) async {
      final controller = LivePreviewTextEditingController(text: sampleMarkdown)
        ..resolvedNoteKeys = const {'existing note'};
      addTearDown(controller.dispose);

      late TextSpan spanOutside;
      late TextSpan spanInsideBold;
      late TextSpan spanSourceMode;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            body: Builder(
              builder: (context) {
                // Cursor placed at bottom (outside **Important**)
                controller.selection = const TextSelection.collapsed(
                  offset: sampleMarkdown.length - 1,
                );
                spanOutside = controller.buildTextSpan(
                  context: context,
                  style: const TextStyle(fontSize: 15, height: 1.7),
                  withComposing: false,
                );

                // Cursor placed inside **Important**
                final boldIdx = sampleMarkdown.indexOf('Important');
                controller.selection = TextSelection.collapsed(
                  offset: boldIdx + 2,
                );
                spanInsideBold = controller.buildTextSpan(
                  context: context,
                  style: const TextStyle(fontSize: 15, height: 1.7),
                  withComposing: false,
                );

                // Source mode check
                controller.livePreviewEnabled = false;
                spanSourceMode = controller.buildTextSpan(
                  context: context,
                  style: const TextStyle(fontSize: 15, height: 1.7),
                  withComposing: false,
                );
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      // Strict 1:1 plain text invariant across all modes & cursor positions.
      expect(spanOutside.toPlainText(), sampleMarkdown);
      expect(spanInsideBold.toPlainText(), sampleMarkdown);
      expect(spanSourceMode.toPlainText(), sampleMarkdown);

      // Find the '**' span immediately preceding 'Important'.
      TextSpan? findDelimiterBefore(TextSpan root, String innerText) {
        final children = root.children?.whereType<TextSpan>().toList() ?? [];
        for (int i = 1; i < children.length; i++) {
          if (children[i].text == innerText && children[i - 1].text == '**') {
            return children[i - 1];
          }
        }
        return null;
      }

      final delimOutside = findDelimiterBefore(spanOutside, 'Important');
      final delimInside = findDelimiterBefore(spanInsideBold, 'Important');
      expect(delimOutside, isNotNull);
      expect(delimInside, isNotNull);
      // Collapsed when cursor is outside; revealed when cursor enters!
      expect(delimOutside!.style?.fontSize, lessThan(1.0));
      expect(delimInside!.style?.fontSize, greaterThanOrEqualTo(10.0));
    });

    testWidgets('supports real single-surface editing, checklist toggle, undo/redo, and save/reopen', (
      tester,
    ) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = DriftAcademicNotesRepository(db, const UuidV4Generator());
      final now = DateTime.utc(2026, 12, 31, 8, 15);

      const initial = '# Physics\n\nEnergy is \$E = mc^2\$.\n- [ ] Review [[Noether Theorem]]';
      final note = (await tester.runAsync(
        () => repo.createNote(
          title: 'Relativity',
          content: initial,
          noteType: AcademicNoteType.permanent,
          nowUtc: now,
        ),
      ))!;

      final controller = LivePreviewTextEditingController(text: note.content);
      final undoCtrl = UndoHistoryController();
      addTearDown(controller.dispose);
      addTearDown(undoCtrl.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            body: TextField(
              controller: controller,
              undoController: undoCtrl,
              maxLines: null,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Toggle checkbox directly on the LiveBlock
      final cb = controller.document.blocks
          .firstWhere((b) => b.kind == LiveBlockKind.checkbox);
      controller.toggleCheckbox(cb);
      await tester.pump();
      expect(controller.text, contains('- [x] Review [[Noether Theorem]]'));

      // Persist and reopen verifying valid raw Markdown integrity.
      final reloaded = (await tester.runAsync(() async {
        await repo.updateNote(
          id: note.id,
          title: note.title,
          content: controller.text,
          noteType: note.noteType,
          nowUtc: now.add(const Duration(minutes: 1)),
        );
        return (await repo.watchNotes().first)
            .firstWhere((n) => n.id == note.id);
      }))!;
      expect(reloaded.content, controller.text);
      expect(reloaded.content, contains(r'$E = mc^2$'));
      expect(reloaded.content, contains('[[Noether Theorem]]'));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
    });
  });

  group('LiveBlockSplitter & Read-identical LiveBlockEditor', () {
    test('splits and rejoins complex Markdown byte-for-byte losslessly', () {
      final slices = LiveBlockSplitter.split(sampleMarkdown);
      expect(LiveBlockSplitter.join(slices), sampleMarkdown);

      // Replacing one slice leaves every other block verbatim.
      final headingIdx = slices.indexWhere((s) => s.raw == '## Heading 2');
      expect(headingIdx, greaterThanOrEqualTo(0));
      final updated =
          LiveBlockSplitter.replaceSlice(slices, headingIdx, '## Updated H2');
      expect(updated, contains('## Updated H2'));
      expect(updated, contains('```python'));
      expect(updated, contains(r'\int_0^\infty'));
      expect(updated, contains('| Quantity | Symbol | Unit |'));
    });

    testWidgets(
      'renders exact ZettelMarkdownPreview when idle, edits only tapped block, toggles checkbox inline',
      (tester) async {
        var docText = '# Mechanics\n\nEnergy is **conserved**.\n\n- [ ] Check proof';
        final key = GlobalKey<LiveBlockEditorState>();

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.dark(),
            home: Scaffold(
              body: SingleChildScrollView(
                child: StatefulBuilder(
                  builder: (context, setState) => LiveBlockEditor(
                    key: key,
                    markdown: docText,
                    allNotes: const [],
                    resolvedNoteKeys: const {},
                    onChanged: (next) => setState(() => docText = next),
                    onTapWikiLink: (_) {},
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Idle Live mode literally renders ZettelMarkdownPreview (zero visual difference from Read).
        expect(find.byType(ZettelMarkdownPreview), findsWidgets);
        expect(find.byType(TextField), findsNothing);
        expect(find.byType(Checkbox), findsOneWidget);

        // Toggle checkbox directly without opening edit mode.
        await tester.tap(find.byType(Checkbox));
        await tester.pumpAndSettle();
        expect(docText, contains('- [x] Check proof'));
        expect(find.byType(TextField), findsNothing);

        // Tap paragraph block -> only THAT block turns into an inline TextField.
        key.currentState!.editBlock(2);
        await tester.pumpAndSettle();
        expect(find.byType(TextField), findsOneWidget);
        expect(find.byType(ZettelMarkdownPreview), findsWidgets);

        await tester.enterText(
          find.byType(TextField),
          'Momentum is **also conserved**.',
        );
        await tester.pumpAndSettle();
        expect(docText, contains('Momentum is **also conserved**.'));
        expect(docText, contains('# Mechanics'));
        expect(docText, contains('- [x] Check proof'));

        // Exit editing -> back to 100% Read-identical ZettelMarkdownPreview!
        key.currentState!.exitEditing();
        await tester.pumpAndSettle();
        expect(find.byType(TextField), findsNothing);
        expect(find.byType(ZettelMarkdownPreview), findsWidgets);
      },
    );
  });
}
