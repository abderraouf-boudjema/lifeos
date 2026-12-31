# Adding Verified Quran Recitations

LifeOS intentionally ships without pre-bundled Quran MP3 files until recordings with explicit redistribution licenses are verified and added by the user.

To add local Quran recitations offline:
1. Place licensed audio files (`.mp3`, `.ogg`, `.m4a`, `.wav`, or `.flac`) in this directory (`assets/audio/quran/`) or inside your local app data folder `~/Documents/lifeos_audio/quran/`.
2. Add track metadata entries in `lib/features/ambient_audio/domain/audio_catalog.dart` (or a future `audio_pack.json` manifest) with:
   - `reciter` (e.g., Mishary Rashid Alafasy)
   - `surahNumber` (1–114)
   - `surahName` (e.g., Al-Mulk)
   - `collection` (e.g., Hafs 'an 'Asim — Murattal)
   - `licenseLabel` & `sourceAttribution`
3. Record license verification in `assets/audio/licenses/AUDIO_LICENSES.md`.

All UI views (browsing by Reciter, Surah, Collection, queue, favorites, playback history, Dashboard widget, Mini Player, and Full Player) are already wired and ready.
