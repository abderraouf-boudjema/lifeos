import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/routing/app_route.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/lifeos_widgets.dart';
import '../../../ambient_audio/data/ambient_audio_controller.dart';
import '../../../projects/data/projects_repository.dart';
import '../../data/study_center_providers.dart';
import '../../domain/study_models.dart';
import '../../domain/study_timer_math.dart';
import 'focus_tree_3d_widget.dart';

/// Reliable timestamp-backed Free & Pomodoro Study Timer view.
class StudyTimerView extends ConsumerStatefulWidget {
  const StudyTimerView({super.key, required this.onOpenSubjects});

  final VoidCallback onOpenSubjects;

  @override
  ConsumerState<StudyTimerView> createState() => _StudyTimerViewState();
}

class _StudyTimerViewState extends ConsumerState<StudyTimerView> {
  StudyTimerMode _selectedMode = StudyTimerMode.free;
  String? _selectedSubjectId;
  String? _selectedProjectId;
  bool _modeInitialized = false;
  bool _showSettings = false;
  final _topicController = TextEditingController();
  final _notesController = TextEditingController();
  String? _lastNotesSessionId;

  @override
  void dispose() {
    _topicController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final timerState = ref.watch(studyTimerControllerProvider);
    final controller = ref.read(studyTimerControllerProvider.notifier);
    final prefs = ref.watch(studyPreferencesStreamProvider).value ??
        const StudyPreferencesItem(id: 'study_preferences_default');
    final subjects = ref.watch(activeStudySubjectsProvider);
    final projects = ref.watch(projectsStreamProvider).value ?? const [];
    final activeProjects = projects
        .where((p) => p.status.dbValue == 'active')
        .toList(growable: false);

    if (!_modeInitialized) {
      _selectedMode = prefs.defaultMode;
      _selectedSubjectId = prefs.lastSelectedSubjectId;
      _modeInitialized = true;
    }

    final session = timerState.session;
    final hasActive = timerState.hasActiveSession;

    if (hasActive && session != null && _lastNotesSessionId != session.id) {
      _notesController.text = session.notes;
      _lastNotesSessionId = session.id;
    } else if (!hasActive && _lastNotesSessionId != null) {
      _notesController.clear();
      _lastNotesSessionId = null;
    }

    final resolvedSubject = _resolveSubject(subjects, _selectedSubjectId);
    final effectiveMode = hasActive ? session!.timerMode : _selectedMode;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 520;
        final dialSize = isCompact ? 236.0 : 272.0;

        return ListView(
          padding: EdgeInsetsDirectional.fromSTEB(
            isCompact ? LifeOsTokens.spaceMd : LifeOsTokens.spaceLg,
            LifeOsTokens.spaceMd,
            isCompact ? LifeOsTokens.spaceMd : LifeOsTokens.spaceLg,
            LifeOsTokens.spaceXl,
          ),
          children: [
            // Recovery / error banners
            if (timerState.recoveredNotice != null) ...[
              _InfoBanner(
                icon: LifeOsIcons.history,
                color: LifeOsTokens.highlightCyan,
                message: timerState.recoveredNotice!,
                onDismiss: controller.dismissNotice,
              ),
              const SizedBox(height: LifeOsTokens.spaceMd),
            ],
            if (timerState.errorMessage != null) ...[
              _InfoBanner(
                icon: LifeOsIcons.alertCircle,
                color: LifeOsTokens.error,
                message: timerState.errorMessage!,
                onDismiss: controller.dismissError,
              ),
              const SizedBox(height: LifeOsTokens.spaceMd),
            ],

            // Main Timer Stage
            ElevatedCard(
              padding: EdgeInsetsDirectional.symmetric(
                horizontal: isCompact ? 16 : 32,
                vertical: isCompact ? 22 : 30,
              ),
              child: Column(
                children: [
                  // Mode switcher (locked while a session is active)
                  if (!hasActive)
                    _ModeSegmentedControl(
                      mode: _selectedMode,
                      onChanged: (mode) => setState(() => _selectedMode = mode),
                    )
                  else
                    _ActivePhaseBadge(session: session!),
                  const SizedBox(height: LifeOsTokens.spaceLg),

                  // Circular Timer Dial + Live Growing 3D Tree
                  LayoutBuilder(
                    builder: (context, stageConstraints) {
                      final showSideBySide = stageConstraints.maxWidth >= 660;
                      final liveSeconds = hasActive
                          ? timerState.liveStudySeconds
                          : 0;
                      final targetSec = effectiveMode == StudyTimerMode.pomodoro
                          ? (prefs.pomodoroStudyMinutes * 60)
                          : (2 * 3600);
                      final treeSeed = hasActive && session != null
                          ? session.id
                          : (resolvedSubject?.id ?? 'preview-seed');

                      final dialWidget = _TimerDial(
                        size: dialSize,
                        timerState: timerState,
                        effectiveMode: effectiveMode,
                        prefs: prefs,
                        subjectColor:
                            resolvedSubject?.color ?? LifeOsTokens.primary,
                      );

                      final treeWidget = SizedBox(
                        width: showSideBySide ? 268 : double.infinity,
                        child: _IsolatedTreePreview(
                          child: LiveGrowingTreePanel(
                            seedKey: treeSeed,
                            studySeconds: liveSeconds,
                            targetSeconds: targetSec,
                            accentColor:
                                resolvedSubject?.color ?? LifeOsTokens.primary,
                            isActive: hasActive &&
                                session!.status == StudySessionStatus.active,
                            isPaused: hasActive &&
                                session!.status == StudySessionStatus.paused,
                            isBreak: hasActive && session!.status.isBreak,
                            height: showSideBySide ? dialSize : 210,
                          ),
                        ),
                      );

                      if (showSideBySide) {
                        return Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            dialWidget,
                            const SizedBox(width: LifeOsTokens.spaceXl),
                            treeWidget,
                          ],
                        );
                      }
                      return Column(
                        children: [
                          dialWidget,
                          const SizedBox(height: LifeOsTokens.spaceMd),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 340),
                            child: treeWidget,
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: LifeOsTokens.spaceMd),

                  // Pomodoro round indicators
                  if (effectiveMode == StudyTimerMode.pomodoro)
                    _PomodoroRoundsDots(
                      totalRounds: prefs.pomodoroRoundsBeforeLongBreak,
                      completedRounds: hasActive ? session!.completedRounds : 0,
                      isBreak: hasActive && session!.status.isBreak,
                    ),

                  if (hasActive && session != null) ...[
                    const SizedBox(height: LifeOsTokens.spaceMd),
                    // Live separated study vs break readouts
                    Wrap(
                      spacing: LifeOsTokens.spaceLg,
                      runSpacing: LifeOsTokens.spaceSm,
                      alignment: WrapAlignment.center,
                      children: [
                        _MiniReadout(
                          label: 'Study',
                          value: StudyTimerMath.formatDuration(
                            timerState.liveStudySeconds,
                          ),
                          color: LifeOsTokens.highlightCyan,
                        ),
                        _MiniReadout(
                          label: 'Break',
                          value: StudyTimerMath.formatDuration(
                            timerState.liveBreakSeconds,
                          ),
                          color: LifeOsTokens.secondary,
                        ),
                        _MiniReadout(
                          label: 'Subject',
                          value: session.subject,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ],

                  const SizedBox(height: LifeOsTokens.spaceLg),

                  // Idle configuration selectors
                  if (!hasActive) ...[
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 640),
                      child: Wrap(
                        spacing: LifeOsTokens.spaceSm,
                        runSpacing: LifeOsTokens.spaceSm,
                        alignment: WrapAlignment.center,
                        children: [
                          _SubjectDropdown(
                            subjects: subjects,
                            selectedId: resolvedSubject?.id,
                            onChanged: (id) =>
                                setState(() => _selectedSubjectId = id),
                            onManage: widget.onOpenSubjects,
                          ),
                          if (activeProjects.isNotEmpty)
                            _ProjectDropdown(
                              projects: activeProjects
                                  .map((p) => (id: p.id, name: p.name))
                                  .toList(growable: false),
                              selectedId: _selectedProjectId,
                              onChanged: (id) =>
                                  setState(() => _selectedProjectId = id),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: LifeOsTokens.spaceSm),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: TextField(
                        controller: _topicController,
                        textAlign: TextAlign.center,
                        decoration: const InputDecoration(
                          hintText: 'Optional focus topic or chapter...',
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(height: LifeOsTokens.spaceLg),
                    PrimaryButton(
                      height: 42,
                      width: 210,
                      isLoading: timerState.isBusy,
                      icon: LifeOsIcons.play,
                      color: LifeOsTokens.primary,
                      foregroundColor: Colors.white,
                      onPressed: () {
                        final subject = resolvedSubject;
                        controller.start(
                          mode: _selectedMode,
                          subjectId: subject?.id,
                          subjectName: subject?.name ?? 'General',
                          projectId: _selectedProjectId,
                          goalId: subject?.goalId,
                          topic: _topicController.text,
                        );
                        _topicController.clear();
                      },
                      child: Text(
                        _selectedMode == StudyTimerMode.pomodoro
                            ? 'Start Pomodoro'
                            : 'Start Study',
                      ),
                    ),
                  ] else ...[
                    // Active session controls
                    Wrap(
                      spacing: LifeOsTokens.spaceSm,
                      runSpacing: LifeOsTokens.spaceSm,
                      alignment: WrapAlignment.center,
                      children: [
                        PrimaryButton(
                          height: 40,
                          color: session!.status == StudySessionStatus.paused
                              ? LifeOsTokens.primary
                              : surfaces.cardElevated,
                          foregroundColor:
                              session.status == StudySessionStatus.paused
                                  ? Colors.white
                                  : Theme.of(context).colorScheme.onSurface,
                          icon: session.status == StudySessionStatus.paused
                              ? LifeOsIcons.play
                              : LifeOsIcons.pause,
                          isLoading: timerState.isBusy,
                          onPressed: () {
                            if (session.status == StudySessionStatus.paused) {
                              controller.resume();
                            } else {
                              controller.pause();
                            }
                          },
                          child: Text(
                            session.status == StudySessionStatus.paused
                                ? 'Resume'
                                : 'Pause',
                          ),
                        ),
                        if (session.timerMode == StudyTimerMode.pomodoro)
                          SecondaryButton(
                            height: 40,
                            icon: LifeOsIcons.arrowRight,
                            onPressed: timerState.isBusy
                                ? null
                                : controller.skipPomodoroPhase,
                            child: Text(
                              session.status.isBreak
                                  ? 'Skip break'
                                  : 'Skip to break',
                            ),
                          ),
                        SecondaryButton(
                          height: 40,
                          icon: LifeOsIcons.completed,
                          borderColor:
                              LifeOsTokens.success.withValues(alpha: 0.45),
                          foregroundColor: LifeOsTokens.success,
                          onPressed: timerState.isBusy
                              ? null
                              : () async {
                                  final saved = await controller.finish(
                                    notes: _notesController.text,
                                  );
                                  if (saved != null && context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Saved ${StudyTimerMath.formatCompact(saved.actualStudySeconds)} of ${saved.subject} to Study Journal.',
                                        ),
                                      ),
                                    );
                                  }
                                },
                          child: Text(
                            session.timerMode == StudyTimerMode.pomodoro
                                ? 'Stop & save'
                                : 'Finish & save',
                          ),
                        ),
                        GhostButton(
                          icon: LifeOsIcons.close,
                          color: LifeOsTokens.error,
                          onPressed: timerState.isBusy
                              ? null
                              : () => _confirmDiscard(context, controller),
                          child: const Text('Discard'),
                        ),
                      ],
                    ),
                    const SizedBox(height: LifeOsTokens.spaceMd),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: TextField(
                        controller: _notesController,
                        minLines: 1,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Session notes',
                          hintText: 'Key takeaways or blockers...',
                          isDense: true,
                        ),
                        onSubmitted: controller.updateNotes,
                      ),
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: LifeOsTokens.spaceMd),

            // Pomodoro configuration & Ambient Audio integration point
            ElevatedCard(
              padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceMd),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  InkWell(
                    onTap: () => setState(() => _showSettings = !_showSettings),
                    borderRadius:
                        LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          const Icon(
                            LifeOsIcons.sliders,
                            size: 15,
                            color: LifeOsTokens.secondary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Pomodoro & Focus Preferences',
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                          ),
                          Text(
                            '${prefs.pomodoroStudyMinutes}/${prefs.pomodoroShortBreakMinutes}/${prefs.pomodoroLongBreakMinutes} min · ${prefs.pomodoroRoundsBeforeLongBreak}x',
                            style: LifeOsTokens.caption(
                              color: surfaces.textMuted,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Icon(
                            _showSettings
                                ? LifeOsIcons.chevronUp
                                : LifeOsIcons.chevronDown,
                            size: 15,
                            color: surfaces.textMuted,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_showSettings) ...[
                    const SizedBox(height: LifeOsTokens.spaceMd),
                    Divider(height: 1, color: surfaces.subtleBorder),
                    const SizedBox(height: LifeOsTokens.spaceMd),
                    _PomodoroSettingsPanel(prefs: prefs),
                    const SizedBox(height: LifeOsTokens.spaceMd),
                    Divider(height: 1, color: surfaces.subtleBorder),
                    const SizedBox(height: LifeOsTokens.spaceMd),
                    _AmbientAudioPrepRow(prefs: prefs),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  StudySubjectItem? _resolveSubject(
    List<StudySubjectItem> subjects,
    String? id,
  ) {
    if (subjects.isEmpty) return null;
    if (id != null) {
      for (final s in subjects) {
        if (s.id == id) return s;
      }
    }
    return subjects.first;
  }

  Future<void> _confirmDiscard(
    BuildContext context,
    StudyTimerController controller,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => CustomDialog(
        title: 'Discard active session?',
        icon: LifeOsIcons.alertTriangle,
        maxWidth: 400,
        actions: [
          SecondaryButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep studying'),
          ),
          PrimaryButton(
            color: LifeOsTokens.error,
            foregroundColor: Colors.white,
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Mark cancelled'),
          ),
        ],
        child: const Text(
          'The session will be marked cancelled in your Study Journal rather than silently erased.',
        ),
      ),
    );
    if (confirmed == true) {
      await controller.cancel();
    }
  }
}

class _ModeSegmentedControl extends StatelessWidget {
  const _ModeSegmentedControl({
    required this.mode,
    required this.onChanged,
  });

  final StudyTimerMode mode;
  final ValueChanged<StudyTimerMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: surfaces.canvasBackground,
        borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusMd),
        border: Border.all(color: surfaces.subtleBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final item in StudyTimerMode.values)
            GestureDetector(
              onTap: () => onChanged(item),
              child: AnimatedContainer(
                duration: LifeOsTokens.animFast,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 7),
                decoration: BoxDecoration(
                  color: mode == item
                      ? surfaces.cardElevated
                      : Colors.transparent,
                  borderRadius:
                      LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
                  border: Border.all(
                    color: mode == item
                        ? surfaces.softBorder
                        : Colors.transparent,
                  ),
                ),
                child: Text(
                  item == StudyTimerMode.free ? 'Free Mode' : 'Pomodoro',
                  style: LifeOsTokens.label(
                    color: mode == item
                        ? Theme.of(context).colorScheme.onSurface
                        : surfaces.textMuted,
                    weight: mode == item
                        ? LifeOsTokens.weightMedium
                        : LifeOsTokens.weightRegular,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ActivePhaseBadge extends StatelessWidget {
  const _ActivePhaseBadge({required this.session});

  final StudyCenterSession session;

  @override
  Widget build(BuildContext context) {
    final color = switch (session.status) {
      StudySessionStatus.active => LifeOsTokens.highlightCyan,
      StudySessionStatus.paused => LifeOsTokens.warning,
      StudySessionStatus.breakShort ||
      StudySessionStatus.breakLong =>
        LifeOsTokens.secondary,
      _ => LifeOsTokens.textMuted,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusFull),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 7),
          Text(
            session.timerMode == StudyTimerMode.pomodoro
                ? '${session.status.label} · Round ${session.pomodoroRound}'
                : '${session.status.label} · Free Mode',
            style: LifeOsTokens.label(
              color: color,
              size: 11.5,
              weight: LifeOsTokens.weightMedium,
            ),
          ),
        ],
      ),
    );
  }
}

class _TimerDial extends StatelessWidget {
  const _TimerDial({
    required this.size,
    required this.timerState,
    required this.effectiveMode,
    required this.prefs,
    required this.subjectColor,
  });

  final double size;
  final StudyTimerState timerState;
  final StudyTimerMode effectiveMode;
  final StudyPreferencesItem prefs;
  final Color subjectColor;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final session = timerState.session;
    final hasActive = timerState.hasActiveSession;

    final String timeText;
    final double progress;
    final Color arcColor;
    final String subtitle;

    if (effectiveMode == StudyTimerMode.pomodoro) {
      if (hasActive && session != null) {
        final rem = timerState.remainingPhaseSeconds;
        final planned = session.plannedPhaseSeconds > 0
            ? session.plannedPhaseSeconds
            : prefs.pomodoroStudyMinutes * 60;
        final totalRoundSec = session.status.isBreak
            ? (session.status == StudySessionStatus.breakLong
                ? prefs.pomodoroLongBreakMinutes * 60
                : prefs.pomodoroShortBreakMinutes * 60)
            : prefs.pomodoroStudyMinutes * 60;
        final denom = math.max(totalRoundSec, planned);
        progress = denom > 0 ? (1 - rem / denom).clamp(0.0, 1.0) : 0.0;
        timeText = StudyTimerMath.formatDuration(rem);
        arcColor = session.status.isBreak
            ? LifeOsTokens.secondary
            : (session.status == StudySessionStatus.paused
                ? LifeOsTokens.warning
                : LifeOsTokens.highlightCyan);
        subtitle = session.status == StudySessionStatus.paused
            ? 'Paused'
            : (session.status.isBreak ? 'Rest & reset' : 'Deep focus');
      } else {
        timeText = StudyTimerMath.formatDuration(prefs.pomodoroStudyMinutes * 60);
        progress = 1.0;
        arcColor = subjectColor;
        subtitle =
            '${prefs.pomodoroStudyMinutes}m focus · ${prefs.pomodoroShortBreakMinutes}m break';
      }
    } else {
      if (hasActive && session != null) {
        final elapsed = timerState.liveStudySeconds;
        timeText = StudyTimerMath.formatDuration(elapsed, forceHours: true);
        progress = (elapsed % 3600) / 3600;
        arcColor = session.status == StudySessionStatus.paused
            ? LifeOsTokens.warning
            : LifeOsTokens.primary;
        subtitle = session.status == StudySessionStatus.paused
            ? 'Paused'
            : 'Active study';
      } else {
        timeText = '00:00:00';
        progress = 0.0;
        arcColor = subjectColor;
        subtitle = 'Open-ended focus';
      }
    }

    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _TimerDialPainter(
          progress: progress,
          color: arcColor,
          trackColor: surfaces.subtleBorder,
          isActive: hasActive && session!.status != StudySessionStatus.paused,
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                timeText,
                style: LifeOsTokens.numeric(
                  color: Theme.of(context).colorScheme.onSurface,
                  size: effectiveMode == StudyTimerMode.free ? 34 : 44,
                  weight: LifeOsTokens.weightSemibold,
                  letterSpacing: -1.0,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                style: LifeOsTokens.caption(
                  color: surfaces.textMuted,
                  size: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TimerDialPainter extends CustomPainter {
  const _TimerDialPainter({
    required this.progress,
    required this.color,
    required this.trackColor,
    required this.isActive,
  });

  final double progress;
  final Color color;
  final Color trackColor;
  final bool isActive;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 14;

    // Outer subtle tick ring
    final tickPaint = Paint()
      ..color = trackColor
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < 60; i++) {
      final angle = -math.pi / 2 + (2 * math.pi * i / 60);
      final isMajor = i % 5 == 0;
      final inner = radius + 6;
      final outer = radius + (isMajor ? 12 : 9);
      canvas.drawLine(
        Offset(center.dx + math.cos(angle) * inner,
            center.dy + math.sin(angle) * inner),
        Offset(center.dx + math.cos(angle) * outer,
            center.dy + math.sin(angle) * outer),
        tickPaint,
      );
    }

    // Track circle
    canvas.drawCircle(
      center,
      radius - 6,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6,
    );

    if (progress <= 0) return;

    final sweep = 2 * math.pi * progress.clamp(0.0, 1.0);
    final rect = Rect.fromCircle(center: center, radius: radius - 6);

    if (isActive) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        sweep,
        false,
        Paint()
          ..color = color.withValues(alpha: 0.2)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 12
          ..strokeCap = StrokeCap.round,
      );
    }

    canvas.drawArc(
      rect,
      -math.pi / 2,
      sweep,
      false,
      Paint()
        ..shader = SweepGradient(
          startAngle: -math.pi / 2,
          endAngle: 1.5 * math.pi,
          colors: [LifeOsTokens.primary, color],
        ).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _TimerDialPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.color != color ||
        oldDelegate.isActive != isActive;
  }
}

class _PomodoroRoundsDots extends StatelessWidget {
  const _PomodoroRoundsDots({
    required this.totalRounds,
    required this.completedRounds,
    required this.isBreak,
  });

  final int totalRounds;
  final int completedRounds;
  final bool isBreak;

  @override
  Widget build(BuildContext context) {
    final safeTotal = totalRounds.clamp(1, 12);
    final filled = completedRounds % safeTotal;
    final showAllFull = isBreak && completedRounds > 0 && filled == 0;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (int i = 0; i < safeTotal; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: AnimatedContainer(
              duration: LifeOsTokens.animFast,
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: (showAllFull || i < filled)
                    ? LifeOsTokens.highlightCyan
                    : Colors.white.withValues(alpha: 0.14),
              ),
            ),
          ),
        const SizedBox(width: 8),
        Text(
          '$completedRounds completed',
          style: LifeOsTokens.caption(
            color: LifeOsSurfaceColors.of(context).textMuted,
            size: 11,
          ),
        ),
      ],
    );
  }
}

class _MiniReadout extends StatelessWidget {
  const _MiniReadout({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label.toUpperCase(),
          style: LifeOsTokens.sectionOverline(
            color: surfaces.textMuted,
            size: 9.5,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: LifeOsTokens.numeric(
            color: color,
            size: 14,
            weight: LifeOsTokens.weightMedium,
          ),
        ),
      ],
    );
  }
}

class _SubjectDropdown extends StatelessWidget {
  const _SubjectDropdown({
    required this.subjects,
    required this.selectedId,
    required this.onChanged,
    required this.onManage,
  });

  final List<StudySubjectItem> subjects;
  final String? selectedId;
  final ValueChanged<String?> onChanged;
  final VoidCallback onManage;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    if (subjects.isEmpty) {
      return SecondaryButton(
        icon: LifeOsIcons.add,
        onPressed: onManage,
        child: const Text('Add subject'),
      );
    }

    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: surfaces.canvasBackground,
        borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
        border: Border.all(color: surfaces.softBorder),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String?>(
          value: selectedId,
          icon: Icon(
            LifeOsIcons.chevronDown,
            size: 14,
            color: surfaces.textMuted,
          ),
          items: [
            for (final s in subjects)
              DropdownMenuItem<String?>(
                value: s.id,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: s.color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(s.name, style: LifeOsTokens.bodySmall()),
                  ],
                ),
              ),
          ],
          onChanged: onChanged,
        ),
      ),
    );
  }
}

class _ProjectDropdown extends StatelessWidget {
  const _ProjectDropdown({
    required this.projects,
    required this.selectedId,
    required this.onChanged,
  });

  final List<({String id, String name})> projects;
  final String? selectedId;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final validId = projects.any((p) => p.id == selectedId) ? selectedId : null;

    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: surfaces.canvasBackground,
        borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
        border: Border.all(color: surfaces.softBorder),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String?>(
          value: validId,
          hint: Text(
            'Project (optional)',
            style: LifeOsTokens.caption(color: surfaces.textMuted),
          ),
          icon: Icon(
            LifeOsIcons.chevronDown,
            size: 14,
            color: surfaces.textMuted,
          ),
          items: [
            DropdownMenuItem<String?>(
              value: null,
              child: Text(
                'No project',
                style: LifeOsTokens.bodySmall(color: surfaces.textMuted),
              ),
            ),
            for (final p in projects)
              DropdownMenuItem<String?>(
                value: p.id,
                child: Text(p.name, style: LifeOsTokens.bodySmall()),
              ),
          ],
          onChanged: onChanged,
        ),
      ),
    );
  }
}

class _PomodoroSettingsPanel extends ConsumerWidget {
  const _PomodoroSettingsPanel({required this.prefs});

  final StudyPreferencesItem prefs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(studyCenterRepositoryProvider);

    return Wrap(
      spacing: LifeOsTokens.spaceMd,
      runSpacing: LifeOsTokens.spaceMd,
      children: [
        _StepperSetting(
          label: 'Study',
          value: '${prefs.pomodoroStudyMinutes} min',
          onDecrement: prefs.pomodoroStudyMinutes > 5
              ? () => repo.savePreferences(
                    pomodoroStudyMinutes: prefs.pomodoroStudyMinutes - 5,
                    nowUtc: DateTime.now().toUtc(),
                  )
              : null,
          onIncrement: prefs.pomodoroStudyMinutes < 180
              ? () => repo.savePreferences(
                    pomodoroStudyMinutes: prefs.pomodoroStudyMinutes + 5,
                    nowUtc: DateTime.now().toUtc(),
                  )
              : null,
        ),
        _StepperSetting(
          label: 'Short break',
          value: '${prefs.pomodoroShortBreakMinutes} min',
          onDecrement: prefs.pomodoroShortBreakMinutes > 1
              ? () => repo.savePreferences(
                    pomodoroShortBreakMinutes:
                        prefs.pomodoroShortBreakMinutes - 1,
                    nowUtc: DateTime.now().toUtc(),
                  )
              : null,
          onIncrement: prefs.pomodoroShortBreakMinutes < 60
              ? () => repo.savePreferences(
                    pomodoroShortBreakMinutes:
                        prefs.pomodoroShortBreakMinutes + 1,
                    nowUtc: DateTime.now().toUtc(),
                  )
              : null,
        ),
        _StepperSetting(
          label: 'Long break',
          value: '${prefs.pomodoroLongBreakMinutes} min',
          onDecrement: prefs.pomodoroLongBreakMinutes > 5
              ? () => repo.savePreferences(
                    pomodoroLongBreakMinutes:
                        prefs.pomodoroLongBreakMinutes - 5,
                    nowUtc: DateTime.now().toUtc(),
                  )
              : null,
          onIncrement: prefs.pomodoroLongBreakMinutes < 90
              ? () => repo.savePreferences(
                    pomodoroLongBreakMinutes:
                        prefs.pomodoroLongBreakMinutes + 5,
                    nowUtc: DateTime.now().toUtc(),
                  )
              : null,
        ),
        _StepperSetting(
          label: 'Long break after',
          value: '${prefs.pomodoroRoundsBeforeLongBreak} rounds',
          onDecrement: prefs.pomodoroRoundsBeforeLongBreak > 1
              ? () => repo.savePreferences(
                    pomodoroRoundsBeforeLongBreak:
                        prefs.pomodoroRoundsBeforeLongBreak - 1,
                    nowUtc: DateTime.now().toUtc(),
                  )
              : null,
          onIncrement: prefs.pomodoroRoundsBeforeLongBreak < 12
              ? () => repo.savePreferences(
                    pomodoroRoundsBeforeLongBreak:
                        prefs.pomodoroRoundsBeforeLongBreak + 1,
                    nowUtc: DateTime.now().toUtc(),
                  )
              : null,
        ),
      ],
    );
  }
}

class _StepperSetting extends StatelessWidget {
  const _StepperSetting({
    required this.label,
    required this.value,
    this.onDecrement,
    this.onIncrement,
  });

  final String label;
  final String value;
  final VoidCallback? onDecrement;
  final VoidCallback? onIncrement;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: surfaces.canvasBackground,
        borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
        border: Border.all(color: surfaces.subtleBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: LifeOsTokens.caption(
                  color: surfaces.textMuted,
                  size: 10.5,
                ),
              ),
              Text(
                value,
                style: LifeOsTokens.numeric(
                  color: Theme.of(context).colorScheme.onSurface,
                  size: 13,
                  weight: LifeOsTokens.weightMedium,
                ),
              ),
            ],
          ),
          const SizedBox(width: 10),
          LifeOsIconButton(
            icon: LifeOsIcons.chevronLeft,
            tooltip: 'Decrease $label',
            size: 26,
            iconSize: 14,
            onPressed: onDecrement,
          ),
          LifeOsIconButton(
            icon: LifeOsIcons.chevronRight,
            tooltip: 'Increase $label',
            size: 26,
            iconSize: 14,
            onPressed: onIncrement,
          ),
        ],
      ),
    );
  }
}

class _AmbientAudioPrepRow extends ConsumerWidget {
  const _AmbientAudioPrepRow({required this.prefs});

  final StudyPreferencesItem prefs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final player = ref.watch(ambientAudioControllerProvider);
    final controller = ref.read(ambientAudioControllerProvider.notifier);

    return Wrap(
      spacing: LifeOsTokens.spaceMd,
      runSpacing: LifeOsTokens.spaceSm,
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: WrapAlignment.spaceBetween,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              LifeOsIcons.sparkles,
              size: 15,
              color: player.currentTrack?.category.color ??
                  LifeOsTokens.secondary,
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  player.currentTrack == null
                      ? 'Ambient Audio · Offline'
                      : '${player.currentTrack!.title} · ${player.isPlaying ? "Playing" : "Paused"}',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                Text(
                  'Shared global player — runs independently of Study Timer.',
                  style: LifeOsTokens.caption(
                    color: surfaces.textMuted,
                    size: 11,
                  ),
                ),
              ],
            ),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            LifeOsIconButton(
              icon: player.isPlaying ? LifeOsIcons.pause : LifeOsIcons.play,
              tooltip: player.isPlaying ? 'Pause audio' : 'Play audio',
              size: 30,
              iconSize: 15,
              color: LifeOsTokens.highlightCyan,
              onPressed: controller.togglePlayPause,
            ),
            LifeOsIconButton(
              icon: LifeOsIcons.chevronRight,
              tooltip: 'Next track',
              size: 28,
              iconSize: 14,
              onPressed: controller.next,
            ),
            const SizedBox(width: 4),
            SecondaryButton(
              height: 30,
              onPressed: () => context.go(AppDestination.ambientAudio.path),
              child: const Text('Library'),
            ),
          ],
        ),
      ],
    );
  }
}

class _IsolatedTreePreview extends StatelessWidget {
  const _IsolatedTreePreview({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    try {
      return child;
    } catch (_) {
      return const SizedBox.shrink();
    }
  }
}

class _InfoBanner extends StatelessWidget {
  const _InfoBanner({
    required this.icon,
    required this.color,
    required this.message,
    required this.onDismiss,
  });

  final IconData icon;
  final Color color;
  final String message;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusMd),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: LifeOsTokens.bodySmall(
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ),
          LifeOsIconButton(
            icon: LifeOsIcons.close,
            tooltip: 'Dismiss',
            size: 26,
            iconSize: 14,
            onPressed: onDismiss,
          ),
        ],
      ),
    );
  }
}
