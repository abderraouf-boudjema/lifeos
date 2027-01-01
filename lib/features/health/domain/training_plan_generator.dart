enum RunningGoalType {
  returnToRunning('return_to_running', 'Return to Running', 4, 5.0),
  generalEndurance('general_endurance', 'Build General Endurance', 6, 10.0),
  run5k('run_5k', 'Run 5K', 6, 5.0),
  improve5k('improve_5k', 'Improve 5K Performance', 8, 5.0),
  run10k('run_10k', 'Run 10K', 8, 10.0),
  improve10k('improve_10k', 'Improve 10K Performance', 10, 10.0),
  halfMarathon('half_marathon', 'Half Marathon', 12, 21.1),
  marathon('marathon', 'Marathon', 16, 42.2),
  improveSpeed('improve_speed', 'Improve Speed', 6, 5.0),
  aerobicBase('aerobic_base', 'Improve Aerobic Base', 8, 12.0),
  conditioning('conditioning', 'General Athletic Conditioning', 6, 8.0);

  const RunningGoalType(
    this.dbValue,
    this.label,
    this.defaultWeeks,
    this.targetDistanceKm,
  );

  final String dbValue;
  final String label;
  final int defaultWeeks;
  final double targetDistanceKm;

  static RunningGoalType fromDb(String v) => RunningGoalType.values.firstWhere(
        (e) => e.dbValue == v,
        orElse: () => RunningGoalType.generalEndurance,
      );
}

enum TrainingPhaseType {
  initialAssessment('initial_assessment', 'Initial Assessment'),
  foundation('foundation', 'Foundation'),
  aerobicDevelopment('aerobic_development', 'Aerobic Development'),
  enduranceDevelopment('endurance_development', 'Endurance Development'),
  specificPreparation('specific_preparation', 'Specific Preparation'),
  peak('peak', 'Peak'),
  taper('taper', 'Taper'),
  recoveryTransition('recovery_transition', 'Recovery / Transition');

  const TrainingPhaseType(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static TrainingPhaseType fromDb(String v) =>
      TrainingPhaseType.values.firstWhere(
        (e) => e.dbValue == v,
        orElse: () => TrainingPhaseType.foundation,
      );
}

class GeneratedWorkout {
  const GeneratedWorkout({
    required this.scheduledDate,
    required this.weekNumber,
    required this.phase,
    required this.sessionType,
    required this.title,
    required this.objective,
    required this.warmup,
    required this.mainSet,
    required this.cooldown,
    required this.targetIntensity,
    required this.estimatedDurationMinutes,
    required this.estimatedDistanceKm,
    required this.instructions,
    required this.recoveryGuidance,
  });

  final String scheduledDate;
  final int weekNumber;
  final TrainingPhaseType phase;
  final String sessionType;
  final String title;
  final String objective;
  final String warmup;
  final String mainSet;
  final String cooldown;
  final String targetIntensity;
  final int estimatedDurationMinutes;
  final double estimatedDistanceKm;
  final String instructions;
  final String recoveryGuidance;
}

abstract final class TrainingPlanGenerator {
  static String _fmtDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  /// Generates a progressive, conservative, multi-week training plan
  /// grounded in the athlete's actual baseline and available training days.
  static List<GeneratedWorkout> generate({
    required RunningGoalType goalType,
    required double baselineWeeklyKm,
    required double baselineLongestRunKm,
    required int weeklyDays,
    required int maxSessionMinutes,
    required DateTime startDate,
    DateTime? targetDate,
    bool hasInjuryHistory = false,
  }) {
    final daysPerWeek = weeklyDays.clamp(2, 6);
    var weeks = goalType.defaultWeeks;
    if (targetDate != null) {
      final diffWeeks = targetDate.difference(startDate).inDays ~/ 7;
      if (diffWeeks >= 3 && diffWeeks <= 24) {
        weeks = diffWeeks;
      }
    }

    final needsAssessment = baselineWeeklyKm < 5.0 || hasInjuryHistory;
    final startWeeklyKm = baselineWeeklyKm > 0
        ? baselineWeeklyKm.clamp(4.0, 70.0)
        : (needsAssessment ? 6.0 : 10.0);
    final workouts = <GeneratedWorkout>[];

    for (var w = 1; w <= weeks; w++) {
      final isCutbackWeek = w > 1 && w % 4 == 0 && w < weeks;
      final isTaperWeek =
          w == weeks && (goalType == RunningGoalType.halfMarathon || goalType == RunningGoalType.marathon || goalType == RunningGoalType.run10k);

      final TrainingPhaseType phase;
      if (w == 1 && needsAssessment) {
        phase = TrainingPhaseType.initialAssessment;
      } else if (isTaperWeek) {
        phase = TrainingPhaseType.taper;
      } else if (w <= (weeks * 0.3).ceil()) {
        phase = TrainingPhaseType.foundation;
      } else if (w <= (weeks * 0.6).ceil()) {
        phase = TrainingPhaseType.aerobicDevelopment;
      } else if (w <= (weeks * 0.85).ceil()) {
        phase = TrainingPhaseType.specificPreparation;
      } else {
        phase = TrainingPhaseType.peak;
      }

      // Conservative progressive volume with cutback weeks.
      var weekKm = startWeeklyKm + (w - 1) * 1.8;
      if (isCutbackWeek) weekKm *= 0.78;
      if (isTaperWeek) weekKm *= 0.62;
      weekKm = weekKm.clamp(4.0, goalType.targetDistanceKm * 2.2 + 12.0);

      for (var d = 0; d < 7; d++) {
        final date = startDate.add(Duration(days: (w - 1) * 7 + d));
        final dateStr = _fmtDate(date);

        // Spread running/fitness sessions with explicit rest days.
        final isRunDay = _isScheduledDay(d, daysPerWeek);
        if (!isRunDay) {
          workouts.add(
            GeneratedWorkout(
              scheduledDate: dateStr,
              weekNumber: w,
              phase: phase,
              sessionType: d == 6 ? 'mobility' : 'rest',
              title: d == 6 ? 'Mobility & Light Recovery' : 'Rest Day',
              objective: 'Allow tissue adaptation and nervous system recovery.',
              warmup: '5 min gentle walking',
              mainSet: d == 6
                  ? '15 min hip, ankle, and thoracic mobility'
                  : 'Complete rest or light casual walk',
              cooldown: 'Hydrate and prioritize sleep',
              targetIntensity: 'Very Low',
              estimatedDurationMinutes: d == 6 ? 20 : 0,
              estimatedDistanceKm: 0.0,
              instructions: 'Respect recovery days; do not stack missed runs.',
              recoveryGuidance: 'Aim for 7.5+ hours of sleep.',
            ),
          );
          continue;
        }

        final isLongRunDay = d == 5 || (daysPerWeek <= 2 && d == 4);
        final isQualityDay =
            !needsAssessment && !isTaperWeek && !isCutbackWeek && d == 2 && daysPerWeek >= 3;

        final String sType;
        final String title;
        final String objective;
        final String mainSet;
        final String intensity;
        double estKm;

        if (isLongRunDay) {
          sType = 'long';
          title = 'Long Aerobic Run';
          objective = 'Build capillary density and aerobic endurance.';
          estKm = (weekKm * 0.36).clamp(2.5, goalType.targetDistanceKm * 0.9);
          mainSet = 'Steady conversational pace for ${estKm.toStringAsFixed(1)} km.';
          intensity = 'Zone 2 (Conversational)';
        } else if (isQualityDay) {
          sType = goalType == RunningGoalType.improveSpeed ? 'interval' : 'tempo';
          title = sType == 'interval' ? 'Controlled Intervals' : 'Tempo / Threshold';
          objective = 'Develop running economy and lactate clearance.';
          estKm = (weekKm * 0.25).clamp(2.5, 12.0);
          mainSet = sType == 'interval'
              ? '4–6 x 400m at brisk effort with 90s easy jog recovery.'
              : '15–20 min comfortably hard continuous effort.';
          intensity = 'Zone 3–4 (Controlled)';
        } else {
          sType = phase == TrainingPhaseType.initialAssessment ? 'recovery' : 'easy';
          title = phase == TrainingPhaseType.initialAssessment
              ? 'Baseline Easy Run / Walk-Run'
              : 'Easy Aerobic Run';
          objective = 'Accumulate low-stress aerobic volume.';
          estKm = (weekKm / daysPerWeek).clamp(2.0, 10.0);
          mainSet = 'Relaxed rhythmic running for ${estKm.toStringAsFixed(1)} km.';
          intensity = 'Zone 2 (Easy)';
        }

        final estMin = (estKm * 6.8).round().clamp(15, maxSessionMinutes);
        workouts.add(
          GeneratedWorkout(
            scheduledDate: dateStr,
            weekNumber: w,
            phase: phase,
            sessionType: sType,
            title: title,
            objective: objective,
            warmup: '8 min brisk walk + dynamic leg swings',
            mainSet: mainSet,
            cooldown: '5 min easy walk + calf/hamstring stretch',
            targetIntensity: intensity,
            estimatedDurationMinutes: estMin,
            estimatedDistanceKm: double.parse(estKm.toStringAsFixed(1)),
            instructions: 'Stop or slow down if sharp pain appears.',
            recoveryGuidance: 'Rehydrate and log RPE & soreness after session.',
          ),
        );
      }
    }
    return workouts;
  }

  static bool _isScheduledDay(int dayIndex, int daysPerWeek) {
    return switch (daysPerWeek) {
      2 => dayIndex == 1 || dayIndex == 5,
      3 => dayIndex == 0 || dayIndex == 2 || dayIndex == 5,
      4 => dayIndex == 0 || dayIndex == 2 || dayIndex == 4 || dayIndex == 5,
      5 => dayIndex != 3 && dayIndex != 6,
      _ => dayIndex != 6,
    };
  }
}

abstract final class AdaptiveTrainingAdvisor {
  /// Educational guidance only; never diagnoses injuries or automatically
  /// increases intensity just because a workout was completed.
  static String evaluateFeedback({
    required int rpe,
    required int fatigue,
    required int soreness,
    required int sleepQuality,
    required String perceivedDifficulty,
    required bool painReported,
    required bool illnessReported,
  }) {
    if (painReported || illnessReported) {
      return 'Pain or illness reported. Prioritize rest and reassessment before resuming structured training. Seek professional evaluation if symptoms persist.';
    }
    if (fatigue >= 4 || soreness >= 4 || sleepQuality <= 2) {
      return 'Elevated fatigue or poor sleep detected. Consider swapping your next hard session for an easy recovery run or rest day.';
    }
    if (perceivedDifficulty == 'harder' || rpe >= 8) {
      return 'Session felt demanding (RPE $rpe/10). Keep upcoming sessions at conversational effort to consolidate adaptation.';
    }
    if (perceivedDifficulty == 'easier' && rpe <= 4) {
      return 'Session felt comfortable. Maintain your planned progression without jumping volume prematurely.';
    }
    return 'Effort aligned with plan. Continue scheduled recovery and steady progression.';
  }
}
