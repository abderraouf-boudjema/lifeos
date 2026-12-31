# LifeOS

A local-first, offline-first personal operating system built with **Flutter**, **Drift (SQLite)**, **Riverpod**, and **GoRouter**.

Zero cloud dependencies. Your data stays in a local SQLite database with full JSON backup & restore.

[![License: MIT](https://img.shields.io/badge/License-MIT-6E72EE.svg)](LICENSE)
[![Flutter](https://img.shields.io/badge/Flutter-3.x-4CC2E0.svg)](https://flutter.dev)
[![Offline First](https://img.shields.io/badge/Data-100%25%20Local%20SQLite-34C78D.svg)](docs/AUDIO_LICENSES.md)

---

## Features

### Study Center
- **Free & Pomodoro Timer Engine**: timestamp-accurate tracking that survives backgrounding and app restarts, separating active study time from breaks.
- **Study Journal**: searchable, filterable session history with pause intervals, editing, confirmed soft-delete, and **CSV / JSON export**.
- **Subjects Management**: custom colors, Lucide icons, target hours, and archiving that preserves historical records.
- **Statistics**: daily, weekly, monthly, and total study duration, averages, and subject distribution calculated directly from SQLite records.
- **Focus Forest**: deterministic, Study-Forest-style growing tree beside the timer and an interactive floating meadow island visualizing completed sessions.

### Academic Knowledge Workspace (Obsidian-inspired)
- **Single-pane Read-identical Live Preview**: default `Live` mode renders inactive blocks verbatim using the same rich renderer as `Read` mode (tables, LaTeX math cards with Symbols / Raw TeX toggle, code blocks with copy button, callouts, interactive checkboxes, clickable `[[wikilinks]]`, `#tag` badges, nested lists). Clicking any block edits just that block inline; `Escape` or clicking outside returns straight back to rendered view.
- **`Source` & `Read` modes**, document-level **Undo / Redo**, multi-tab editing, and `Ctrl+O` Quick Switcher.
- **Collapsible Navigation Sidebar**: All Notes, Recent, Favorites, expandable Subject Folders, Tags, Subjects, Graph View, 7 Study Templates (Lecture Note, Math Derivation / Proof, Research Paper, Atomic Concept, MOC, Daily Study Log, Quick Capture), and **Trash** (restore with automatic backlink reconnection or delete permanently).
- **Resizable Context Panel**: live heading Outline, Backlinks with snippets, Related Notes, Outgoing Links, Unlinked Mentions conversion, Tags, Subject & Project links, and Metadata.
- **Interactive Knowledge Graph**: force-directed graph with search, type/subject filters, orphan toggle, local-graph focus, hover highlighting, color-by-type/subject, and mouse-wheel zoom.
- **Study Plans & Learning Resources** with one-click linked Literature note creation.

### Ambient Audio (Offline-first)
- **Shared global playback engine** synced across the main Dashboard, Study Center, global mini-player, full player screen, and `/ambient-audio` library.
- Independent of the Study Timer (starting/pausing a study session never interrupts audio).
- **Bundled CC0 audio (16 tracks):** 9 Lo-fi instrumental tracks and 7 seamless Nature soundscape loops. See [`docs/AUDIO_LICENSES.md`](docs/AUDIO_LICENSES.md) for exact licenses and attributions.
- **Quran audio slots (offline-pending):** no copyrighted recitations are bundled in this MIT repository. Place your own legally authorized recordings locally under `~/Documents/lifeos_audio/quran/` to enable offline playback on Linux with no rebuild required.
- Linux playback runs directly via `mpv` IPC (zero heavy GStreamer dev-header build dependencies).

### Personal Management Modules
- **Dashboard**: live overview, today's prayers, Ambient Audio card, and database status.
- **Goals Locking Engine**: SQLite trigger-enforced immutable goal snapshots, version history, monthly review change-request workflow, and documented emergency exceptions.
- **Tasks, Habits, Calendar, Projects, Quran Progress, Prayer Logs, Health Records, and Monthly Reviews**.
- **Full JSON Backup & Restore** across all 35 Drift/SQLite tables (Schema v7).

---

## Tech Stack

- **UI:** Flutter (Material 3, custom dark charcoal / indigo / cyan design system, `lucide_icons_flutter`, Inter via `google_fonts`)
- **State Management:** Riverpod (`flutter_riverpod`)
- **Routing:** GoRouter (`go_router`)
- **Database:** Drift / SQLite (`drift`, `drift_flutter`) — local-first, schema v7 (35 tables)
- **Platforms:** Linux Desktop, Android, Web

---

## Getting Started

### Prerequisites
- Flutter SDK (`^3.44.0` / Dart `^3.12.0`)
- On Linux desktop for offline Ambient Audio playback: `mpv` installed on the system (`which mpv`)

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

If you modify Drift tables, regenerate database code with:

```bash
dart run build_runner build --delete-conflicting-outputs
```

---

## Audio Licensing

All bundled audio files in `assets/audio/` carry explicit **CC0 1.0 Universal (Public Domain)** licenses:
- Lo-fi tracks from [`btahir/open-lofi`](https://github.com/btahir/open-lofi) and [`uncle-sheepsky/duru-ai-cc0-bgm`](https://github.com/uncle-sheepsky/duru-ai-cc0-bgm)
- Nature loops from [`jaimebg/Ambio`](https://github.com/jaimebg/Ambio)

No non-CC0 audio is distributed in this repository. Full table of sources, UUIDs, and permissions: [`docs/AUDIO_LICENSES.md`](docs/AUDIO_LICENSES.md).

---

## Contributing

Contributions, bug reports, and ideas are welcome. See [`CONTRIBUTING.md`](CONTRIBUTING.md).

## License

Code is released under the [MIT License](LICENSE). Bundled audio assets remain dedicated to the public domain under CC0 1.0 Universal.
