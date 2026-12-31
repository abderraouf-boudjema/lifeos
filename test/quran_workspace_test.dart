import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeos/core/database/app_database.dart';
import 'package:lifeos/core/database/database_provider.dart';
import 'package:lifeos/features/quran/data/quran_repository.dart';
import 'package:lifeos/features/quran/domain/quran_models.dart';
import 'package:lifeos/features/quran/domain/quran_reference.dart';
import 'package:lifeos/features/quran/presentation/quran_screen.dart';

void main() {
  late AppDatabase db;
  late MadinahMushafReference mushaf;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    mushaf = MadinahMushafReference.parseJson(
      File('assets/data/madinah_mushaf_metadata.json').readAsStringSync(),
    );
    final now = DateTime.now().toUtc();
    await DriftQuranRepository(db).addProgress(
      id: 'test-passage-1',
      surahNumber: 28,
      surahName: 'Al-Qasas',
      ayahFrom: 1,
      ayahTo: 5,
      totalAyahs: 88,
      status: MemorizationStatus.memorized,
      masteryLevel: MasteryLevel.memorized,
      nextRevisionAt: now.add(const Duration(days: 1)),
      now: now,
    );
  });

  tearDown(() async {
    await db.close();
  });

  /// Bounded pumping avoids waiting on the app's repeating shimmer skeleton.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
  }

  /// Unmount providers and drain Drift's zero-duration stream-close timers.
  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  }

  Widget buildScreen() {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        quranReferenceProvider.overrideWith(
          (ref) async => mushaf,
        ),
      ],
      child: const MaterialApp(
        home: Scaffold(body: QuranScreen()),
      ),
    );
  }

  testWidgets('Command Center shows real stats, focus and next revision', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(buildScreen());
    await settle(tester);

    expect(find.text('MADINAH MUSHAF · HAFS \'AN \'ASIM'), findsOneWidget);
    expect(find.text('5 / 6,236 verses memorized · 1/604 pages · 1/30 Juz'),
        findsOneWidget);
    expect(find.text('CURRENT FOCUS'), findsWidgets);
    expect(find.text('NEXT REVISION'), findsOneWidget);
    expect(find.textContaining('Al-Qasas 1–5'), findsWidgets);
    expect(find.text('LIVE MUSHAF COVERAGE · JUZ & PAGES'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('Map exposes 114 Surahs, 30 Juz, 60 Hizb, 604 pages', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(buildScreen());
    await settle(tester);

    await tester.tap(find.text('Map'));
    await settle(tester);

    expect(find.text('Surah (114)'), findsOneWidget);
    expect(find.text('Juz (30)'), findsOneWidget);
    expect(find.text('Hizb (60)'), findsOneWidget);
    expect(find.text('Page (604)'), findsOneWidget);

    // Open Juz 20 detail directly from the overview progress strip.
    await tester.tap(find.text('Overview'));
    await settle(tester);
    await tester.tap(find.text('20').first);
    await settle(tester);
    expect(find.text('Juz 20'), findsWidgets);
    expect(find.textContaining('Al-Qasas 1–5'), findsWidgets);
    await finish(tester);
  });
}
