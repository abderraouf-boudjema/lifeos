import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/services/core_providers.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/lifeos_widgets.dart';
import '../../data/fitness_running_repository.dart';
import '../../domain/running_math.dart';

const List<(String, String)> kRunTypes = [
  ('easy', 'Easy Run'),
  ('long', 'Long Run'),
  ('recovery', 'Recovery Run'),
  ('tempo', 'Tempo Run'),
  ('interval', 'Interval Training'),
  ('fartlek', 'Fartlek'),
  ('hill', 'Hill Training'),
  ('race', 'Race'),
  ('free', 'Free Run'),
];

Future<void> showRunTrackerFlow(
  BuildContext context, {
  PlannedWorkoutRow? plannedWorkout,
  bool useMiles = false,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _RunTrackerFlowDialog(
      plannedWorkout: plannedWorkout,
      useMiles: useMiles,
    ),
  );
}

class _RunTrackerFlowDialog extends ConsumerStatefulWidget {
  const _RunTrackerFlowDialog({
    this.plannedWorkout,
    required this.useMiles,
  });

  final PlannedWorkoutRow? plannedWorkout;
  final bool useMiles;

  @override
  ConsumerState<_RunTrackerFlowDialog> createState() =>
      _RunTrackerFlowDialogState();
}

class _RunTrackerFlowDialogState extends ConsumerState<_RunTrackerFlowDialog> {
  // 0 = pre-run, 1 = active full-screen, 2 = post-run summary
  int _stage = 0;

  late final TextEditingController _titleCtrl = TextEditingController(
    text: widget.plannedWorkout?.title ?? 'Morning Run',
  );
  late final TextEditingController _distCtrl = TextEditingController(
    text: widget.plannedWorkout != null &&
            widget.plannedWorkout!.estimatedDistanceKm > 0
        ? widget.plannedWorkout!.estimatedDistanceKm.toStringAsFixed(1)
        : '5.0',
  );
  final _eleCtrl = TextEditingController(text: '0');
  final _hrCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _weatherCtrl = TextEditingController();
  final _terrainCtrl = TextEditingController();
  final _shoesCtrl = TextEditingController();

  late String _runType = widget.plannedWorkout?.sessionType ?? 'easy';
  String _gpsMode = 'manual';
  bool _isOfficialRace = false;

  // Active run state
  Timer? _ticker;
  DateTime? _startedAt;
  int _elapsedSeconds = 0;
  bool _paused = false;
  final List<int> _lapTimestamps = [];

  // Post-run state
  int _rpe = 5;
  int _fatigue = 3;
  int _soreness = 2;
  int _sleepQuality = 4;
  String _perceivedDiff = 'expected';
  bool _painReported = false;
  bool _illnessReported = false;
  List<String> _achievedPrs = const [];
  String? _adaptiveRec;
  bool _saving = false;

  @override
  void dispose() {
    _ticker?.cancel();
    _titleCtrl.dispose();
    _distCtrl.dispose();
    _eleCtrl.dispose();
    _hrCtrl.dispose();
    _notesCtrl.dispose();
    _weatherCtrl.dispose();
    _terrainCtrl.dispose();
    _shoesCtrl.dispose();
    super.dispose();
  }

  void _startActiveRun() {
    _startedAt = ref.read(clockProvider).nowUtc();
    _elapsedSeconds = 0;
    _paused = false;
    _lapTimestamps.clear();
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_paused && mounted) {
        setState(() => _elapsedSeconds++);
      }
    });
    setState(() => _stage = 1);
  }

  void _recordLap() {
    setState(() => _lapTimestamps.add(_elapsedSeconds));
  }

  Future<void> _confirmFinish() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Finish Run?'),
        content: const Text(
          'Confirm you want to finish this session and proceed to summary.',
        ),
        actions: [
          GhostButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep Running'),
          ),
          PrimaryButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Finish Run'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      _ticker?.cancel();
      setState(() => _stage = 2);
    }
  }

  Future<void> _saveRun() async {
    setState(() => _saving = true);
    final now = ref.read(clockProvider).nowUtc();
    final start = _startedAt ?? now.subtract(Duration(seconds: _elapsedSeconds));
    final distKm = double.tryParse(_distCtrl.text.trim()) ?? 0.0;
    final distMeters = (widget.useMiles
            ? distKm * RunningMath.metersPerMile
            : distKm * 1000.0)
        .clamp(0.0, 200000.0);
    final ele = double.tryParse(_eleCtrl.text.trim()) ?? 0.0;
    final hr = int.tryParse(_hrCtrl.text.trim());

    final repo = ref.read(fitnessRunningRepositoryProvider);
    final dur = _elapsedSeconds > 0 ? _elapsedSeconds : 1800;

    // Generate lap splits if manual laps were tapped, or uniform km splits.
    final splits = <ComputedSplit>[];
    if (_lapTimestamps.isNotEmpty && distMeters > 0) {
      var prevT = 0;
      final perLapDist = distMeters / _lapTimestamps.length;
      for (var i = 0; i < _lapTimestamps.length; i++) {
        final lapDur = (_lapTimestamps[i] - prevT).clamp(1, 86400);
        prevT = _lapTimestamps[i];
        splits.add(
          ComputedSplit(
            splitIndex: i + 1,
            distanceMeters: perLapDist,
            durationSeconds: lapDur,
            paceSecPerKm: RunningMath.paceSecPerKm(perLapDist, lapDur),
            elevationChangeMeters: 0,
          ),
        );
      }
    } else if (distMeters >= 1000) {
      final fullKms = distMeters ~/ 1000;
      final secPerKm = (dur / (distMeters / 1000.0)).round();
      for (var i = 1; i <= fullKms; i++) {
        splits.add(
          ComputedSplit(
            splitIndex: i,
            distanceMeters: 1000,
            durationSeconds: secPerKm,
            paceSecPerKm: secPerKm.toDouble(),
            elevationChangeMeters: 0,
          ),
        );
      }
    }

    final res = await repo.recordRun(
      title: _titleCtrl.text,
      runType: _runType,
      startedAt: start,
      endedAt: now,
      durationSeconds: dur,
      distanceMeters: distMeters,
      elevationGainMeters: ele,
      isOfficialRace: _isOfficialRace,
      gpsMode: _gpsMode,
      rpe: _rpe,
      avgHeartRate: hr,
      weather: _weatherCtrl.text,
      terrain: _terrainCtrl.text,
      shoes: _shoesCtrl.text,
      notes: _notesCtrl.text,
      plannedWorkoutId: widget.plannedWorkout?.id,
      splits: splits,
      nowUtc: now,
    );

    final rec = await repo.recordTrainingFeedback(
      activityId: res.activityId,
      plannedWorkoutId: widget.plannedWorkout?.id,
      rpe: _rpe,
      fatigue: _fatigue,
      muscleSoreness: _soreness,
      sleepQuality: _sleepQuality,
      perceivedDifficulty: _perceivedDiff,
      painReported: _painReported,
      illnessReported: _illnessReported,
      notes: _notesCtrl.text,
      nowUtc: now,
    );

    if (mounted) {
      setState(() {
        _achievedPrs = res.newPrs;
        _adaptiveRec = rec;
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);

    if (_stage == 1) {
      // High-contrast, outdoor-readable Active Run interface.
      final distKm = double.tryParse(_distCtrl.text.trim()) ?? 0.0;
      final distM = distKm * 1000.0;
      final pace = RunningMath.paceSecPerKm(distM, _elapsedSeconds);
      final speed = RunningMath.speedKmh(distM, _elapsedSeconds);

      return Dialog.fullscreen(
        backgroundColor: const Color(0xFF06080D),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsetsDirectional.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    StatusBadge(
                      label: _gpsMode == 'manual'
                          ? 'MANUAL TIMER MODE'
                          : 'GPS UNAVAILABLE · MANUAL FALLBACK',
                      color: LifeOsTokens.highlightCyan,
                    ),
                    Text(
                      _titleCtrl.text,
                      style: LifeOsTokens.heading3(
                        color: LifeOsTokens.textPrimary,
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                Center(
                  child: Text(
                    RunningMath.formatDuration(_elapsedSeconds),
                    style: const TextStyle(
                      fontSize: 72,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      letterSpacing: 2,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _ActiveStat(
                      label: 'TARGET DIST',
                      value: '${distKm.toStringAsFixed(1)} ${widget.useMiles ? 'mi' : 'km'}',
                    ),
                    _ActiveStat(
                      label: 'PACE (EST)',
                      value: RunningMath.formatPace(pace, useMiles: widget.useMiles),
                    ),
                    _ActiveStat(
                      label: 'SPEED',
                      value: '${speed.toStringAsFixed(1)} km/h',
                    ),
                    _ActiveStat(
                      label: 'LAPS',
                      value: '${_lapTimestamps.length}',
                    ),
                  ],
                ),
                const Spacer(),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 60,
                        child: SecondaryButton(
                          onPressed: () => setState(() => _paused = !_paused),
                          child: Text(
                            _paused ? 'RESUME' : 'PAUSE',
                            style: const TextStyle(fontSize: 16),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SizedBox(
                        height: 60,
                        child: SecondaryButton(
                          onPressed: _recordLap,
                          child: const Text('LAP', style: TextStyle(fontSize: 16)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SizedBox(
                        height: 60,
                        child: PrimaryButton(
                          onPressed: _confirmFinish,
                          child: const Text('FINISH', style: TextStyle(fontSize: 16)),
                        ),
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

    if (_stage == 2) {
      return AlertDialog(
        title: const Text('Post-Run Summary & Adaptive Check-In'),
        content: SizedBox(
          width: 540,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_adaptiveRec != null) ...[
                  ElevatedCard(
                    borderColor: LifeOsTokens.success.withValues(alpha: 0.45),
                    padding: const EdgeInsetsDirectional.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Run Saved!',
                          style: LifeOsTokens.heading3(
                            color: LifeOsTokens.success,
                          ),
                        ),
                        if (_achievedPrs.isNotEmpty)
                          Text(
                            'New Personal Records: ${_achievedPrs.join(', ')}',
                            style: LifeOsTokens.bodySmall(
                              color: LifeOsTokens.warning,
                            ),
                          ),
                        const SizedBox(height: 6),
                        Text(
                          _adaptiveRec!,
                          style: LifeOsTokens.bodySmall(
                            color: surfaces.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  Text(
                    'Duration: ${RunningMath.formatDuration(_elapsedSeconds)} · Laps: ${_lapTimestamps.length}',
                    style: LifeOsTokens.label(
                      color: LifeOsTokens.highlightCyan,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _distCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText:
                                'Actual Distance (${widget.useMiles ? 'mi' : 'km'})',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _eleCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Elevation Gain (m)',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Text('RPE (Effort): $_rpe / 10'),
                      ),
                      Expanded(
                        child: Slider(
                          value: _rpe.toDouble(),
                          min: 1,
                          max: 10,
                          divisions: 9,
                          onChanged: (v) => setState(() => _rpe = v.round()),
                        ),
                      ),
                    ],
                  ),
                  DropdownButtonFormField<String>(
                    initialValue: _perceivedDiff,
                    decoration: const InputDecoration(
                      labelText: 'How did the workout feel?',
                    ),
                    items: const [
                      DropdownMenuItem(value: 'easier', child: Text('Easier than planned')),
                      DropdownMenuItem(value: 'expected', child: Text('As expected')),
                      DropdownMenuItem(value: 'harder', child: Text('Harder than planned')),
                    ],
                    onChanged: (v) => setState(() => _perceivedDiff = v ?? 'expected'),
                  ),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: _painReported,
                    onChanged: (v) => setState(() => _painReported = v ?? false),
                    title: const Text('Pain or sharp discomfort reported'),
                  ),
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: _isOfficialRace,
                    onChanged: (v) => setState(() => _isOfficialRace = v ?? false),
                    title: const Text('Official Race performance'),
                  ),
                  TextField(
                    controller: _notesCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Journal Notes (optional)',
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          if (_adaptiveRec != null)
            PrimaryButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Done'),
            )
          else ...[
            GhostButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Discard'),
            ),
            PrimaryButton(
              onPressed: _saving ? null : _saveRun,
              child: const Text('Save Run'),
            ),
          ],
        ],
      );
    }

    // Stage 0: Pre-run Setup
    return AlertDialog(
      title: const Text('Start a Run'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _titleCtrl,
                decoration: const InputDecoration(labelText: 'Run Title'),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _runType,
                decoration: const InputDecoration(labelText: 'Running Type'),
                items: [
                  for (final (v, label) in kRunTypes)
                    DropdownMenuItem(value: v, child: Text(label)),
                ],
                onChanged: (v) => setState(() => _runType = v ?? 'easy'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _distCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText:
                      'Target Distance (${widget.useMiles ? 'mi' : 'km'})',
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _gpsMode,
                decoration: const InputDecoration(labelText: 'Tracking Mode'),
                items: const [
                  DropdownMenuItem(
                    value: 'manual',
                    child: Text('Live Timer + Manual Distance / Laps'),
                  ),
                  DropdownMenuItem(
                    value: 'gps',
                    child: Text('GPS (falls back to manual when hardware unavailable)'),
                  ),
                ],
                onChanged: (v) => setState(() => _gpsMode = v ?? 'manual'),
              ),
              const SizedBox(height: 8),
              Text(
                'Note: On desktop/web without GPS hardware, LifeOS uses reliable timestamp tracking and manual distance entry.',
                style: LifeOsTokens.caption(color: surfaces.textMuted),
              ),
            ],
          ),
        ),
      ),
      actions: [
        GhostButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        SecondaryButton(
          onPressed: () {
            _elapsedSeconds = 1800;
            setState(() => _stage = 2);
          },
          child: const Text('Log Manual Run'),
        ),
        PrimaryButton(
          onPressed: _startActiveRun,
          icon: LifeOsIcons.timer,
          child: const Text('Start Live Run'),
        ),
      ],
    );
  }
}

class _ActiveStat extends StatelessWidget {
  const _ActiveStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            letterSpacing: 1.1,
            color: Color(0xFF9AA0AE),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ],
    );
  }
}
