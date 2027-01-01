import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeos/core/database/app_database.dart';
import 'package:lifeos/features/health/data/fitness_running_repository.dart';
import 'package:lifeos/features/health/domain/running_math.dart';
import 'package:lifeos/features/health/domain/training_plan_generator.dart';

void main() {
  test('RunningMath Haversine, GPS filtering, splits, pace & unit conversion', () {
    final t0 = DateTime.utc(2027, 1, 1, 7, 0, 0);
    final raw = [
      TrackPoint(
        latitude: 36.7525,
        longitude: 3.0420,
        elevationMeters: 100,
        accuracyMeters: 5,
        recordedAt: t0,
      ),
      // Low accuracy point (should be filtered).
      TrackPoint(
        latitude: 36.7600,
        longitude: 3.0500,
        elevationMeters: 120,
        accuracyMeters: 80,
        recordedAt: t0.add(const Duration(seconds: 5)),
      ),
      // Impossible teleportation jump (should be filtered).
      TrackPoint(
        latitude: 37.5000,
        longitude: 4.0000,
        elevationMeters: 100,
        accuracyMeters: 4,
        recordedAt: t0.add(const Duration(seconds: 10)),
      ),
      // Valid ~1.1km point ~5m30s later.
      TrackPoint(
        latitude: 36.7625,
        longitude: 3.0420,
        elevationMeters: 112,
        accuracyMeters: 6,
        recordedAt: t0.add(const Duration(seconds: 330)),
      ),
    ];

    final filtered = RunningMath.filterGpsPoints(raw);
    expect(filtered.length, equals(2));

    final metrics = RunningMath.computeDistanceAndElevation(filtered);
    expect(metrics.distanceMeters, inInclusiveRange(1050, 1200));
    expect(metrics.elevationGainMeters, equals(12.0));

    final pace = RunningMath.paceSecPerKm(metrics.distanceMeters, 330);
    expect(pace, inInclusiveRange(270, 320));
    expect(RunningMath.formatPace(300, useMiles: false), equals('5:00 /km'));
    expect(RunningMath.formatPace(300, useMiles: true), contains('/mi'));
    expect(RunningMath.speedKmh(10000, 3600), closeTo(10.0, 0.01));

    final splits = RunningMath.generateSplitsFromPoints(filtered);
    expect(splits.length, equals(1));
  });

  test('GPX import/export and Riegel race prediction guards', () {
    const sampleGpx = '''<?xml version="1.0"?>
<gpx version="1.1">
  <trk><name>Tipaza Coast Loop</name><trkseg>
    <trkpt lat="36.5890" lon="2.4470"><ele>15</ele><time>2027-01-01T07:00:00Z</time></trkpt>
    <trkpt lat="36.5980" lon="2.4470"><ele>22</ele><time>2027-01-01T07:05:00Z</time></trkpt>
  </trkseg></trk>
</gpx>''';

    final parsed = GpxCodec.parseGpx(sampleGpx);
    expect(parsed.name, equals('Tipaza Coast Loop'));
    expect(parsed.points.length, equals(2));

    final exported = GpxCodec.exportGpx(name: parsed.name, points: parsed.points);
    expect(exported, contains('<trkpt lat="36.589000"'));

    expect(() => GpxCodec.parseGpx('<invalid/>'), throwsFormatException);

    // Insufficient distance (< 3km) returns null.
    expect(
      RunningMath.estimateRaceTimeSeconds(
        referenceDistanceMeters: 1500,
        referenceTimeSeconds: 360,
        targetDistanceMeters: 5000,
      ),
      isNull,
    );
    // Valid 5K -> 10K estimate.
    final est10k = RunningMath.estimateRaceTimeSeconds(
      referenceDistanceMeters: 5000,
      referenceTimeSeconds: 1500,
      targetDistanceMeters: 10000,
    );
    expect(est10k, greaterThan(3000));
  });

  test('TrainingPlanGenerator & AdaptiveTrainingAdvisor safety', () {
    final workouts = TrainingPlanGenerator.generate(
      goalType: RunningGoalType.run10k,
      baselineWeeklyKm: 3.0,
      baselineLongestRunKm: 2.0,
      weeklyDays: 3,
      maxSessionMinutes: 75,
      startDate: DateTime(2027, 1, 1),
      hasInjuryHistory: true,
    );
    expect(workouts, isNotEmpty);
    expect(workouts.first.phase, equals(TrainingPhaseType.initialAssessment));
    expect(workouts.any((w) => w.sessionType == 'rest'), isTrue);

    final painRec = AdaptiveTrainingAdvisor.evaluateFeedback(
      rpe: 7,
      fatigue: 3,
      soreness: 3,
      sleepQuality: 4,
      perceivedDifficulty: 'harder',
      painReported: true,
      illnessReported: false,
    );
    expect(painRec.toLowerCase(), contains('rest'));
  });

  test('FitnessRunningRepository run persistence, PRs, rescheduling, CSV', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = FitnessRunningRepository(db);
    final now = DateTime.utc(2027, 1, 1, 8, 0);

    final res = await repo.recordRun(
      title: '5K Time Trial',
      runType: 'race',
      startedAt: now.subtract(const Duration(minutes: 22)),
      endedAt: now,
      durationSeconds: 1320,
      distanceMeters: 5000,
      elevationGainMeters: 25,
      isOfficialRace: true,
      gpsMode: 'manual',
      rpe: 8,
      nowUtc: now,
    );
    expect(res.newPrs, contains('5 km'));

    final runs = await repo.watchRuns().first;
    expect(runs.length, equals(1));
    final csv = repo.exportRunsToCsv(runs);
    expect(csv, contains('5K Time Trial'));
    expect(csv, contains('5.000'));

    final planId = await repo.createGeneratedPlan(
      name: '10K Base',
      goalType: RunningGoalType.run10k,
      baselineWeeklyKm: 15,
      baselineLongestRunKm: 6,
      weeklyDays: 3,
      maxSessionMinutes: 75,
      startDate: DateTime(2027, 1, 4),
      nowUtc: now,
    );
    final planned = await repo.watchPlannedWorkouts(planId).first;
    expect(planned, isNotEmpty);

    await repo.rescheduleWorkout(
      workoutId: planned.first.id,
      newDate: '2027-01-05',
      nowUtc: now,
    );
    final updated = await repo.watchPlannedWorkouts(planId).first;
    expect(updated.any((w) => w.scheduledDate == '2027-01-05'), isTrue);
  });
}
