# LifeOS

Personal life-management application built with Flutter and Dart, focused on **stability over constant reinvention**.

## Philosophy

- **Strategic Goals:** Long-term commitments that stay locked until reviewed monthly. Changes require formal change requests and are recorded in version history.
- **Operational Activities:** Tasks, schedules, and habits remain flexible and editable at any time.
- **Emergency Exceptions:** Health, safety, and serious unexpected life circumstances always have a documented immediate path.

## Architecture

Offline-first, local SQLite (Drift), Riverpod, GoRouter, Clean Architecture with a feature-first layout:

```text
lib/
  app/
  core/
    database/
    localization/
    routing/
    services/
    theme/
    utils/
  features/
    dashboard/
    goals/
    tasks/
    calendar/
    habits/
    projects/
    academic/
    quran/
    health/
    reviews/
    settings/
```

## Development Roadmap

- [x] **Phase 1 — Foundation:** Flutter project (Android, Linux, Web), Git, Riverpod, GoRouter, Drift schema v1 (14 normalized tables with UUID PKs, soft delete, sync metadata), responsive sidebar/bottom-nav shell, light/dark themes, English localization ready for future Arabic RTL.
- [x] **Phase 2 — Goals Engine:** Life areas, strategic goals, Goal Locking Engine domain service, SQLite v2 locking & append-only triggers, formal change requests, emergency exception path, version history, and audit logs.
- [x] **Phase 3 — Daily Management (+ Prayer):** Tasks (priorities, deadlines, goal links, postponement, recurrence), Calendar (day/week/month with task integration), Habits (daily check-ins & 30-day consistency), respectful offline-first Prayer module (5 daily prayers, 4 statuses, history, weekly/monthly stats, local prayer times & reminder preferences), and live Dashboard.
- [x] **Phase 4 — Specialized Modules:** Projects (goal-linked), Academic (subjects, sessions, plans, resources), Quran (memorization, revisions, daily targets, reading history), and strictly private local-only Health (appointments, medications, health tasks, records). Drift schema v4 (27 tables).
- [x] **Phase 5 — Reliability:** Monthly reviews (evaluating goals, deciding pending change requests inside a session with `monthlyReviewId`, archiving completed goals via the locking engine, next-month priorities), versioned 27-table JSON backup & restore (`share_plus` export, schema validation, atomic trigger-safe restore), opt-in gentle notification service (`flutter_local_notifications`), and reliability tests.
- [ ] **Phase 6 — Future Expansion:** Optional accounts, cloud sync (consuming `sync_outbox`), multi-user (`owner_id`), Arabic localization & RTL.

## Platform Notes

- **Linux desktop build dependencies:** `clang`, `cmake`, `ninja-build`, `libgtk-3-dev`.
- **Web SQLite:** `DriftWebOptions` expects `sqlite3.wasm` and `drift_worker.js` in `web/` for browser runtime execution.
- **Android / Notifications & Backup:** `flutter_local_notifications` and `share_plus` are configured in Phase 5 for opt-in gentle reminders and JSON backup export.

## Verification

```bash
flutter gen-l10n
dart run build_runner build --delete-conflicting-outputs
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```
