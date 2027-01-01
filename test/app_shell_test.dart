import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeos/app/lifeos_app.dart';
import 'package:lifeos/core/database/app_database.dart';
import 'package:lifeos/core/database/database_provider.dart';

void main() {
  late AppDatabase testDb;

  setUp(() {
    testDb = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await testDb.close();
  });

  Widget buildApp() {
    return ProviderScope(
      overrides: [appDatabaseProvider.overrideWithValue(testDb)],
      child: const LifeOsApp(),
    );
  }

  testWidgets('wide layout renders sidebar and live database status', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    expect(find.text('LifeOS'), findsOneWidget);
    expect(find.text('Tasks completed'), findsOneWidget);
    expect(find.text('Active goals'), findsOneWidget);
    expect(find.text('Goals'), findsWidgets);

    // Scroll down to verify Today's prayers and the live local database status.
    final listScrollable = find.byType(Scrollable).last;
    await tester.scrollUntilVisible(
      find.text("Today's prayers"),
      250,
      scrollable: listScrollable,
    );
    expect(find.text("Today's prayers"), findsOneWidget);

    await tester.scrollUntilVisible(
      find.textContaining('Schema version 11'),
      250,
      scrollable: listScrollable,
    );
    expect(find.textContaining('Schema version 11'), findsOneWidget);

    // Navigate to Study Center (Phase 1 live module).
    await tester.tap(find.text('Study Center'));
    await tester.pumpAndSettle();
    expect(find.text('READY TO FOCUS'), findsOneWidget);
    expect(find.text('Start Study'), findsWidgets);

    // Navigate to Academic (Obsidian/Zettelkasten Vault, no duplicate timer).
    await tester.tap(find.text('Academic'));
    await tester.pumpAndSettle();
    expect(find.text('Vault'), findsOneWidget);
    expect(find.text('Graph'), findsOneWidget);
    expect(find.text('Focus in Study Center'), findsOneWidget);

    // Navigate to Ambient Audio library (shared offline engine).
    await tester.tap(find.text('Ambient Audio').first);
    await tester.pumpAndSettle();
    expect(find.text('OFFLINE AUDIO LIBRARY'), findsOneWidget);
    expect(find.text('Lo-Fi Radio Room'), findsOneWidget);

    // Navigate to Monthly Review (live Phase 5 module).
    await tester.tap(find.text('Monthly Review'));
    await tester.pumpAndSettle();
    expect(find.text("Start this month's review"), findsOneWidget);

    // Navigate to live Phase 4 modules.
    await tester.tap(find.text('Projects'));
    await tester.pumpAndSettle();
    expect(find.text('New project'), findsOneWidget);

    await tester.tap(find.text('Health'));
    await tester.pumpAndSettle();
    expect(find.text('Appointments'), findsOneWidget);

    // Navigate to Prayer (live Phase 3 module).
    await tester.tap(find.text('Prayer'));
    await tester.pumpAndSettle();
    expect(find.text('Daily & history'), findsOneWidget);
    expect(find.text('Fajr'), findsOneWidget);

    // Navigate to Tasks (live Phase 3 module).
    await tester.tap(find.text('Tasks'));
    await tester.pumpAndSettle();
    expect(find.text('New task'), findsOneWidget);

    // Navigate to Goals (Phase 2 live module), create a goal, inspect lock UI.
    await tester.tap(find.text('Goals').first);
    await tester.pumpAndSettle();
    expect(find.text('New goal'), findsOneWidget);

    await tester.tap(find.text('New goal'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Title'),
      'Finish cybersecurity fundamentals',
    );
    await tester.tap(find.text('Create & lock'));
    await tester.pumpAndSettle();

    expect(find.text('Finish cybersecurity fundamentals'), findsOneWidget);
    expect(find.text('v1'), findsOneWidget);

    // Open goal detail and verify no direct Edit Goal button exists.
    await tester.tap(find.text('Finish cybersecurity fundamentals'));
    await tester.pumpAndSettle();
    expect(find.text('Locked · v1'), findsOneWidget);
    expect(find.text('Request change'), findsOneWidget);
    expect(find.text('Emergency exception'), findsOneWidget);
    expect(find.text('Edit goal'), findsNothing);

    // Navigate to Settings and switch theme mode to Dark.
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Theme mode'), findsOneWidget);

    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();

    final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(materialApp.themeMode, ThemeMode.dark);

    // Flush Drift's zero-duration StreamQueryStore cleanup timer on unmount.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
  });

  testWidgets('compact layout renders bottom navigation bar', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('More'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
  });
}
