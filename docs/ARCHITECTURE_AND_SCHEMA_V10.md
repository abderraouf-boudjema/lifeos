# LifeOS Architecture & Database Schema (v10)

## Overview
LifeOS is a local-first, offline-first personal digital environment built with Flutter, Riverpod, GoRouter, and Drift (SQLite).

## Schema History
- **v1**: Core `life_areas`, `goals`, `goal_metrics`, `goal_versions`, `goal_change_requests`, `projects`, `tasks`, `habits`, `habit_logs`, `calendar_events`, `study_sessions`, `monthly_reviews`, `audit_logs`, `sync_outbox`.
- **v2**: SQLite defense-in-depth triggers enforcing Goal Locking and append-only immutability on `goal_versions` and `audit_logs`.
- **v3**: `prayer_logs`, `prayer_settings`.
- **v4**: `academic_subjects`, `academic_resources`, `study_plans`, `quran_progress`, `quran_revision_logs`, `quran_targets`, `quran_reading_logs`, `health_*`.
- **v5**: `study_subjects`, `study_pauses`, `study_preferences`, additive timestamp-reliable `study_sessions` columns.
- **v6**: `academic_notes`, `academic_note_links` (Obsidian-style Zettelkasten vault).
- **v7**: `audio_favorites`, `audio_playback_history`, `audio_preferences`.
- **v8**: `quran_sessions`, `quran_revision_history`, `quran_preferences`, adaptive revision columns on `quran_progress`.
- **v9**: `study_forest_trees` linking exported `.glb` tree models to sessions.
- **v10 (Current)**:
  - Additive columns on `study_sessions` (`topic_id`, `resource_id`, `task_id`, `session_type`, `target_duration_minutes`, `exercises_solved`, `pages_read`, `concentration_rating`, `distraction_count`, `focus_environment`, `selected_tree_species`).
  - Additive Personal Library columns on `academic_resources` (`author`, `category`, `cover_color_hex`, `total_chapters`, `completed_chapters`, `total_pages`, `current_page`, `reading_progress`, `project_id`, `study_subject_id`, `linked_topic_ids`, `linked_note_ids`).
  - New tables: `quick_capture_items`, `dashboard_layouts`, `study_worlds`, `study_regions`, `study_topics`, `mastery_records`, `study_goals`, `study_events` (unique `idempotency_key`), `xp_ledger`, `user_achievements`, `tree_growth_events`, `knowledge_relations`, `study_space_items`, `project_milestones`, `backup_records`, `app_notifications`.

## Encrypted Backup & GitHub Backup Center
- **Encryption**: `AesGcm.with256bits()` with `Pbkdf2(Hmac.sha256(), iterations: 120000, bits: 256)` and GZip compression (`package:cryptography` + `package:archive`).
- **Included**: All normalized SQLite tables, Knowledge Notes, Library metadata, Study Garden, XP Ledger, Achievements, Projects, Quick Capture Inbox, Dashboard Layouts, and SQLite settings.
- **Excluded**: Temporary caches, rebuildable thumbnails, GitHub tokens, encryption passphrases, and OS state files.
- **Restore Safety**: Decrypts and verifies SHA-256 checksum first, creates a pre-restore safety backup, and restores atomically inside a transaction with Goal Locking triggers reinstalled.

## Learning Engine
- Event-driven, transactional, and idempotent (`StudyEvents.idempotencyKey`).
- Supports 6 Study Garden tree species (Sakura, Oak, Olive, Maple, Baobab, Bamboo) and 6 deterministic growth stages (Seed → Ancient Tree). Trees never die on missed days.
- Evidence-based mastery (`MasteryRecords`) drives `StudyTopics.masteryState`, `Constellation` star brightness, `UserAchievements`, and `StudySpaceItems` unlocks.
