# Quran Reference Metadata (`madinah_mushaf_metadata.json`)

Compact structural metadata (23.3 KB) for the **Madinah Mushaf (Hafs 'an 'Asim)** — pure Surah names, verse counts, and exact verse-range boundaries. Contains **no** copyrighted audio or full Quran text blobs.

## Contents Verified
- **114** Surahs (Arabic name, simple transliteration, English name, verse count, revelation place, start/end page)
- **6,236** total verses
- **30** Juz (exact contiguous verse spans, 0 gaps, 0 overlaps)
- **60** Hizb (derived from exact 240 *rub' al-hizb* / *maqra* spans, 0 gaps, 0 overlaps)
- **604** Madinah Mushaf pages (exact contiguous verse spans, handling multi-Surah pages like Page 604 and mid-page Surah starts like Page 385)

## Source & License
- Primary boundary metadata: [`fawazahmed0/quran-api`](https://github.com/fawazahmed0/quran-api) (`info.json`, Tanzil-derived) — **Unlicense (Public Domain)**.
- Cross-verified with **0 mismatches** across all 114 Surah page boundaries and sample pages (`1`, `2`, `262`, `342`, `385`, `604`) against the public [`api.quran.com/api/v4`](https://api.quran.com/api/v4/chapters) API.
