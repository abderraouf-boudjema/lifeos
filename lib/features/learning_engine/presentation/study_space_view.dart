import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/services/core_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/lifeos_widgets.dart';
import '../data/learning_engine.dart';

/// Virtual Personal Study Space representing the user's academic journey.
/// Elements unlock through real achievements (no virtual currency).
class StudySpaceView extends ConsumerStatefulWidget {
  const StudySpaceView({super.key});

  @override
  ConsumerState<StudySpaceView> createState() => _StudySpaceViewState();
}

class _StudySpaceViewState extends ConsumerState<StudySpaceView> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref
          .read(learningEngineProvider)
          .ensureDefaultSpaceItems(ref.read(clockProvider).nowUtc());
    });
  }

  Future<void> _togglePlaced(StudySpaceItemRow item) async {
    if (!item.isUnlocked) return;
    final db = ref.read(appDatabaseProvider);
    await (db.update(db.studySpaceItems)..where((t) => t.id.equals(item.id)))
        .write(
      StudySpaceItemsCompanion(
        isPlaced: Value(!item.isPlaced),
        updatedAt: Value(ref.read(clockProvider).nowUtc()),
      ),
    );
  }

  IconData _iconForCategory(String cat) {
    return switch (cat) {
      'desk' => LifeOsIcons.layers,
      'bookshelf' => LifeOsIcons.quran,
      'window' => LifeOsIcons.moon,
      'plant' => LifeOsIcons.sparkles,
      'telescope' => LifeOsIcons.compass,
      'blackboard' => LifeOsIcons.edit,
      'starmap' => LifeOsIcons.star,
      'instrument' => LifeOsIcons.cpu,
      'trophy' => LifeOsIcons.shieldCheck,
      _ => LifeOsIcons.apps,
    };
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final items = ref.watch(studySpaceItemsStreamProvider).value ?? const [];
    final placed = items.where((i) => i.isUnlocked && i.isPlaced).toList();

    return ListView(
      padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
      children: [
        Text(
          'Personal Study Space',
          style: LifeOsTokens.heading2(
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Your persistent virtual study environment. Unlock items through real learning achievements.',
          style: LifeOsTokens.bodySmall(color: surfaces.textMuted),
        ),
        const SizedBox(height: 14),
        Container(
          height: 300,
          decoration: BoxDecoration(
            borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusLg),
            border: Border.all(color: surfaces.softBorder),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF0C1020), Color(0xFF15192B), Color(0xFF1D1B2A)],
            ),
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(painter: _RoomGridPainter()),
              ),
              for (final item in placed)
                Positioned(
                  left: (item.posX.clamp(0.08, 0.88)) * 620,
                  top: (item.posY.clamp(0.10, 0.80)) * 260,
                  child: Tooltip(
                    message: item.name,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: LifeOsTokens.surfaceElevated.withValues(alpha: 0.9),
                        borderRadius: LifeOsTokens.borderRadius(
                          LifeOsTokens.radiusMd,
                        ),
                        border: Border.all(
                          color: LifeOsTokens.highlightCyan.withValues(alpha: 0.5),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _iconForCategory(item.category),
                            size: 15,
                            color: LifeOsTokens.highlightCyan,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            item.name,
                            style: LifeOsTokens.caption(
                              color: LifeOsTokens.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Environment Collection',
          style: LifeOsTokens.heading3(
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final item in items)
              SizedBox(
                width: 260,
                child: ElevatedCard(
                  onTap: item.isUnlocked ? () => _togglePlaced(item) : null,
                  padding: const EdgeInsetsDirectional.all(12),
                  child: Row(
                    children: [
                      Icon(
                        item.isUnlocked
                            ? _iconForCategory(item.category)
                            : LifeOsIcons.locked,
                        size: 18,
                        color: item.isUnlocked
                            ? LifeOsTokens.highlightCyan
                            : surfaces.textMuted,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.name,
                              style: LifeOsTokens.label(
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                            Text(
                              item.isUnlocked
                                  ? (item.isPlaced ? 'Placed in room' : 'Unlocked (tap to place)')
                                  : 'Unlock via achievement: ${item.unlockedByAchievementKey ?? ''}',
                              style: LifeOsTokens.caption(
                                color: surfaces.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _RoomGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final floorY = size.height * 0.68;
    final wallPaint = Paint()
      ..color = const Color(0x14FFFFFF)
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, floorY), Offset(size.width, floorY), wallPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
