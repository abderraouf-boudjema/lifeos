import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/services/core_providers.dart';
import '../../../core/utils/id_generator.dart';

enum DashboardWidgetId {
  greetingAndStats('greeting_stats', 'Daily Greeting & Stats', 2),
  focusLauncher('focus_launcher', 'Focus Session & Garden XP', 1),
  quickCaptureInbox('quick_capture', 'Quick Capture & Inbox', 1),
  tasksAndDeadlines('tasks_deadlines', 'Tasks & Upcoming Deadlines', 1),
  todaySchedule('today_schedule', 'Today\'s Schedule', 1),
  activeProjects('active_projects', 'Active Projects', 1),
  spiritualAndQuran('spiritual_quran', 'Prayer & Quran Progress', 1),
  recentKnowledge('recent_knowledge', 'Recent Knowledge & Library', 1),
  weeklyActivity('weekly_activity', 'Personal Weekly Activity', 2),
  backupStatus('backup_status', 'Backup & System Status', 1);

  const DashboardWidgetId(this.id, this.title, this.defaultSpan);
  final String id;
  final String title;
  final int defaultSpan;

  static DashboardWidgetId? fromId(String id) {
    for (final w in DashboardWidgetId.values) {
      if (w.id == id) return w;
    }
    return null;
  }
}

class DashboardWidgetConfig {
  const DashboardWidgetConfig({
    required this.id,
    required this.visible,
    required this.span,
  });

  final DashboardWidgetId id;
  final bool visible;
  final int span;

  DashboardWidgetConfig copyWith({bool? visible, int? span}) {
    return DashboardWidgetConfig(
      id: id,
      visible: visible ?? this.visible,
      span: span ?? this.span,
    );
  }

  Map<String, Object?> toJson() => {
        'id': id.id,
        'visible': visible,
        'span': span,
      };

  static DashboardWidgetConfig? fromJson(Map<String, Object?> json) {
    final id = DashboardWidgetId.fromId(json['id'] as String? ?? '');
    if (id == null) return null;
    return DashboardWidgetConfig(
      id: id,
      visible: (json['visible'] as bool?) ?? true,
      span: ((json['span'] as int?) ?? id.defaultSpan).clamp(1, 2),
    );
  }
}

class DashboardLayoutState {
  const DashboardLayoutState({
    required this.layoutName,
    required this.widgets,
    required this.availableContexts,
  });

  final String layoutName;
  final List<DashboardWidgetConfig> widgets;
  final List<String> availableContexts;

  static List<DashboardWidgetConfig> defaultWidgets() => [
        for (final w in DashboardWidgetId.values)
          DashboardWidgetConfig(id: w, visible: true, span: w.defaultSpan),
      ];
}

class DashboardLayoutNotifier extends AsyncNotifier<DashboardLayoutState> {
  static const List<String> presetContexts = [
    'Default Home',
    'Deep Study',
    'Daily Planning',
  ];

  @override
  Future<DashboardLayoutState> build() async {
    return _loadLayout('Default Home');
  }

  Future<DashboardLayoutState> _loadLayout(String name) async {
    final db = ref.read(appDatabaseProvider);
    final row = await (db.select(db.dashboardLayouts)
          ..where((t) => t.name.equals(name) & t.deletedAt.isNull()))
        .getSingleOrNull();

    if (row == null) {
      return DashboardLayoutState(
        layoutName: name,
        widgets: _presetFor(name),
        availableContexts: presetContexts,
      );
    }

    final decoded = jsonDecode(row.layoutJson) as List<Object?>;
    final parsed = decoded
        .whereType<Map<String, Object?>>()
        .map(DashboardWidgetConfig.fromJson)
        .whereType<DashboardWidgetConfig>()
        .toList();

    // Ensure any newly introduced widgets appear at the end.
    final presentIds = parsed.map((e) => e.id).toSet();
    for (final w in DashboardWidgetId.values) {
      if (!presentIds.contains(w)) {
        parsed.add(
          DashboardWidgetConfig(id: w, visible: true, span: w.defaultSpan),
        );
      }
    }

    return DashboardLayoutState(
      layoutName: name,
      widgets: parsed,
      availableContexts: presetContexts,
    );
  }

  List<DashboardWidgetConfig> _presetFor(String name) {
    if (name == 'Deep Study') {
      return [
        for (final w in DashboardWidgetId.values)
          DashboardWidgetConfig(
            id: w,
            visible: w != DashboardWidgetId.spiritualAndQuran &&
                w != DashboardWidgetId.todaySchedule,
            span: w.defaultSpan,
          ),
      ];
    }
    if (name == 'Daily Planning') {
      return [
        for (final w in DashboardWidgetId.values)
          DashboardWidgetConfig(
            id: w,
            visible: w != DashboardWidgetId.recentKnowledge,
            span: w.defaultSpan,
          ),
      ];
    }
    return DashboardLayoutState.defaultWidgets();
  }

  Future<void> switchContext(String name) async {
    state = AsyncData(await _loadLayout(name));
  }

  Future<void> saveWidgets(List<DashboardWidgetConfig> widgets) async {
    final current = state.value ??
        DashboardLayoutState(
          layoutName: 'Default Home',
          widgets: widgets,
          availableContexts: presetContexts,
        );
    final db = ref.read(appDatabaseProvider);
    final now = ref.read(clockProvider).nowUtc();
    final json = jsonEncode(widgets.map((e) => e.toJson()).toList());

    final existing = await (db.select(db.dashboardLayouts)
          ..where((t) =>
              t.name.equals(current.layoutName) & t.deletedAt.isNull()))
        .getSingleOrNull();

    if (existing == null) {
      await db.into(db.dashboardLayouts).insert(
            DashboardLayoutsCompanion.insert(
              id: const UuidV4Generator().nextId(),
              name: current.layoutName,
              isDefault: Value(current.layoutName == 'Default Home'),
              layoutJson: Value(json),
              createdAt: now,
              updatedAt: now,
            ),
          );
    } else {
      await (db.update(db.dashboardLayouts)
            ..where((t) => t.id.equals(existing.id)))
          .write(
        DashboardLayoutsCompanion(
          layoutJson: Value(json),
          updatedAt: Value(now),
        ),
      );
    }

    state = AsyncData(
      DashboardLayoutState(
        layoutName: current.layoutName,
        widgets: widgets,
        availableContexts: presetContexts,
      ),
    );
  }
}

final dashboardLayoutProvider =
    AsyncNotifierProvider<DashboardLayoutNotifier, DashboardLayoutState>(
  DashboardLayoutNotifier.new,
);
