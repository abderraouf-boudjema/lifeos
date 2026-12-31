<p align="center">
  <img src="assets/images/lifeos_logo.png" width="84" alt="LifeOS logo" />
</p>

<h1 align="center">LifeOS</h1>

Most productivity apps scatter your goals, study notes, and habits across cloud subscriptions that lock you in and distract you.
LifeOS keeps everything local in one offline SQLite database — no account, no telemetry, no cloud dependency.

![LifeOS Dashboard](docs/screenshots/LifeOS.png)

## Features

- **Study Center** — Free & Pomodoro timer, journal with CSV/JSON export, subjects, stats, and Focus Forest.
- **Knowledge Vault** — Obsidian-style Read-identical Live Preview editor, LaTeX math, wikilinks, backlinks, templates, Trash, and Knowledge Graph.
- **Prayer** — Offline astronomical calculation (Fajr 18° / Isha 17°), minute adjustments, manual overrides, and Android scheduled reminders.
- **Goals & Monthly Review** — SQLite-locked goals with version history, change requests, and review logs.
- **Quran Intelligence** — Dynamic Madinah Mushaf Map (114 Surahs, 30 Juz, 60 Hizb, 604 pages), five-activity tracking, adaptive revision scheduling, and real-data analytics.
- **Daily Modules** — Tasks, habits, hourly time-block calendar, projects, and local health records.
- **Ambient Audio** — Offline shared player with 26 bundled CC0 Lo-fi & Nature tracks.
- **Backup & Offline Fonts** — JSON export/restore across all 39 SQLite tables (Schema v9) and bundled Inter fonts.

## Quick Start

```bash
git clone https://github.com/abderraouf-boudjema/lifeos.git
cd lifeos
flutter pub get
flutter analyze
flutter test --concurrency=1
```

## Documentation

- [Features, Tech Stack & Build Guide](docs/FEATURES.md)
- [Audio Licensing & Attribution](docs/AUDIO_LICENSES.md)
- [Contributing](CONTRIBUTING.md)
- [MIT License](LICENSE)
