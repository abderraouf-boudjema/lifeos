# LifeOS — Features & Technical Details

## Modules

### Study Center
- **Free & Pomodoro Timer Engine**: timestamp-accurate tracking that survives backgrounding and app restarts, separating active study time from breaks.
- **Study Journal**: searchable, filterable session history with pause intervals, editing, confirmed soft-delete, and **CSV / JSON export**.
- **Subjects Management**: custom colors, Lucide icons, target hours, and archiving that preserves historical records.
- **Statistics**: daily, weekly, monthly, and total study duration, averages, and subject distribution calculated directly from SQLite records.
- **Focus Forest**: deterministic growing tree beside the timer and an interactive floating meadow island visualizing completed sessions.

### Academic Knowledge Workspace
- **Read-identical Live Preview**: default `Live` mode renders inactive blocks verbatim with the same renderer as `Read` mode (tables, LaTeX math cards with Symbols / Raw TeX toggle, code blocks with copy button, callouts, interactive checkboxes, clickable `[[wikilinks]]`, `#tag` badges, nested lists). Clicking any block edits that block inline; `Escape` or clicking outside returns straight back to rendered view.
- **`Source` & `Read` modes**, document-level **Undo / Redo**, multi-tab editing, and `Ctrl+O` Quick Switcher.
- **Collapsible Navigation Sidebar**: All Notes, Recent, Favorites, expandable Subject Folders, Tags, Subjects, Graph View, 7 Study Templates (Lecture Note, Math Derivation / Proof, Research Paper, Atomic Concept, MOC, Daily Study Log, Quick Capture), and **Trash** (restore with automatic backlink reconnection or delete permanently).
- **Resizable Context Panel**: heading Outline, Backlinks with snippets, Related Notes, Outgoing Links, Unlinked Mentions conversion, Tags, Subject & Project links, and Metadata.
- **Interactive Knowledge Graph**: force-directed graph with search, type/subject filters, orphan toggle, local-graph focus, hover highlighting, color-by-type/subject, and mouse-wheel zoom.
- **Study Plans & Learning Resources** with one-click linked Literature note creation.

### Prayer Times & Reminders
- **Offline Astronomical Calculation**: backed by `adhan` using a locally stored latitude/longitude (defaulting to Fajr 18° / Isha 17°).
- **Adjustments & Overrides**: per-prayer minute adjustments plus manual time overrides. Existing pre-v8 saved prayer times are preserved as manual overrides during migration.
- **Scheduled Reminders**: real Android notifications via `zonedSchedule` respecting `reminderOffsetMinutes`, with `POST_NOTIFICATIONS`, `SCHEDULE_EXACT_ALARM`, and `RECEIVE_BOOT_COMPLETED` reboot rescheduling across 7 days. Linux desktop and Web clearly state that OS background scheduling is not supported on those platforms.

### Ambient Audio (Offline-first)
- **Shared global playback engine** synced across the Dashboard, Study Center, global mini-player, full player screen, and `/ambient-audio` library.
- Independent of the Study Timer.
- **Bundled CC0 audio (26 tracks):** 19 Lo-fi instrumental tracks (`btahir/open-lofi`, `uncle-sheepsky/duru-ai-cc0-bgm`) and 7 seamless Nature loops (`jaimebg/Ambio`). See [`AUDIO_LICENSES.md`](AUDIO_LICENSES.md).
- **Quran audio slots (offline-pending):** no copyrighted recitations are bundled in this MIT repository. Place authorized files locally under `~/Documents/lifeos_audio/quran/` to play offline on Linux without rebuilding.
- Linux playback runs via `mpv` IPC (no heavy GStreamer dev headers required).

### Quran Intelligence & Dynamic Memorization
- **Dynamic Quran Map**: all 114 Surahs, 30 Juz, 60 Hizb, and 604 Madinah Mushaf pages with hover/touch detail, search, filters, zoom, and verse-level drill-down backed by verified public-domain structural metadata (`assets/data/madinah_mushaf_metadata.json`, no Quran text or audio blobs).
- **Command Center**: real database coverage stats, current focus, next revision due, today's activity, recent timeline, and interactive Juz/page coverage strip.
- **Five Activities**: memorization, revision, recitation, reading, and listening via unified UUID sessions with interruption-safe persistence, manual overrides, and chronological analytics.
- **Mastery & Adaptive Revision**: distinguishes started, memorized, revision-demonstrated, and reinforcement-needed states; per-passage dates, notes, split/merge with preserved revision history, and transparent configurable intervals.

### Personal Management & Reliability
- **Dashboard**: live overview, today's prayers, Ambient Audio card, and database status.
- **Goals Locking Engine**: SQLite trigger-enforced immutable goal snapshots, version history, monthly review change-request workflow, and documented emergency exceptions.
- **Hourly Time-Block Calendar**: Google Calendar-style Day & Week hour grid with tap/drag-to-create blocks, side-by-side overlap packing, all-day row, current-time indicator, category colors, and event chips in Month view.
- **Tasks, Habits, Calendar, Projects, Quran Progress, Health Records, and Monthly Reviews**.
- **Full JSON Backup & Restore** across all 39 Drift/SQLite tables (Schema v9).
- **Offline Fonts**: Inter v4.1 static TTF weights (400/500/600/700) bundled in `assets/fonts/` under SIL OFL 1.1; runtime font fetching is disabled.

---

## Tech Stack

- **UI:** Flutter (Material 3, custom dark charcoal / indigo / cyan theme, `lucide_icons_flutter`, bundled Inter font)
- **State Management:** Riverpod (`flutter_riverpod`)
- **Routing:** GoRouter (`go_router`)
- **Database:** Drift / SQLite (`drift`, `drift_flutter`) — local-first, schema v9 (39 tables)
- **Prayer Calculation:** `adhan` + `timezone`
- **Platforms:** Linux Desktop, Android, Web

---

## Development

### Prerequisites
- Flutter SDK (`^3.44.0` / Dart `^3.12.0`)
- On Linux desktop for offline Ambient Audio playback: `mpv` (`which mpv`)

### Run & Test

```bash
git clone https://github.com/abderraouf-boudjema/lifeos.git
cd lifeos
flutter pub get
flutter analyze
flutter test --concurrency=1
```

### Build

```bash
# Linux desktop
flutter build linux --release

# Android APK
flutter build apk --release

# Web
flutter build web --release
```

### Code Generation

If you change Drift tables or localization ARB files:

```bash
dart run build_runner build --delete-conflicting-outputs
flutter gen-l10n
```
