import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Pure structural reference metadata for a single Surah (Hafs 'an 'Asim).
@immutable
class SurahMeta {
  const SurahMeta({
    required this.number,
    required this.arabicName,
    required this.transliteration,
    required this.englishName,
    required this.verseCount,
    required this.revelationPlace,
    required this.startPage,
    required this.endPage,
  });

  final int number;
  final String arabicName;
  final String transliteration;
  final String englishName;
  final int verseCount;
  final String revelationPlace;
  final int startPage;
  final int endPage;
}

/// Contiguous verse range within a single Surah (`[ayahFrom, ayahTo]` inclusive).
@immutable
class VerseSpan {
  const VerseSpan({
    required this.surahNumber,
    required this.ayahFrom,
    required this.ayahTo,
  });

  final int surahNumber;
  final int ayahFrom;
  final int ayahTo;

  int get verseCount => (ayahTo - ayahFrom + 1).clamp(0, 6236);

  bool contains(int surah, int ayah) =>
      surah == surahNumber && ayah >= ayahFrom && ayah <= ayahTo;
}

/// Resolved Mushaf location (page, Juz, Hizb) for any verse or verse range.
@immutable
class MushafLocationRange {
  const MushafLocationRange({
    required this.startPage,
    required this.endPage,
    required this.startJuz,
    required this.endJuz,
    required this.startHizb,
    required this.endHizb,
  });

  final int startPage;
  final int endPage;
  final int startJuz;
  final int endJuz;
  final int startHizb;
  final int endHizb;

  String get pageLabel =>
      startPage == endPage ? 'p. $startPage' : 'p. $startPage–$endPage';
  String get juzLabel =>
      startJuz == endJuz ? 'Juz $startJuz' : 'Juz $startJuz–$endJuz';
  String get hizbLabel =>
      startHizb == endHizb ? 'Hizb $startHizb' : 'Hizb $startHizb–$endHizb';
}

/// Offline verified **Madinah Mushaf (Hafs 'an 'Asim)** reference engine.
///
/// Loaded once from `assets/data/madinah_mushaf_metadata.json` (23.3 KB,
/// public domain metadata cross-verified with 0 mismatches against
/// `api.quran.com/api/v4`). Strictly separated from user memorization records.
class MadinahMushafReference {
  MadinahMushafReference._({
    required this.edition,
    required this.editionLabel,
    required this.surahs,
    required this.pageSpans,
    required this.juzSpans,
    required this.hizbSpans,
    required this._surahStartIdx,
    required this._versePage,
    required this._verseJuz,
    required this._verseHizb,
  });

  static const int totalSurahs = 114;
  static const int totalVerses = 6236;
  static const int totalJuz = 30;
  static const int totalHizb = 60;
  static const int totalPages = 604;

  final String edition;
  final String editionLabel;
  final List<SurahMeta> surahs;

  /// 0-indexed: `pageSpans[pageNumber - 1]`.
  final List<List<VerseSpan>> pageSpans;

  /// 0-indexed: `juzSpans[juzNumber - 1]`.
  final List<List<VerseSpan>> juzSpans;

  /// 0-indexed: `hizbSpans[hizbNumber - 1]`.
  final List<List<VerseSpan>> hizbSpans;

  final List<int> _surahStartIdx;
  final Uint16List _versePage;
  final Uint8List _verseJuz;
  final Uint8List _verseHizb;

  static MadinahMushafReference? _cached;

  static Future<MadinahMushafReference> loadFromAssets() async {
    if (_cached != null) return _cached!;
    final raw = await rootBundle.loadString(
      'assets/data/madinah_mushaf_metadata.json',
    );
    _cached = parseJson(raw);
    return _cached!;
  }

  /// Parses raw JSON string (usable in pure Dart tests without Flutter bindings).
  static MadinahMushafReference parseJson(String rawJson) {
    final map = jsonDecode(rawJson) as Map<String, Object?>;
    final rawSurahs = (map['surahs'] as List).cast<Map<String, Object?>>();
    final surahs = <SurahMeta>[
      for (final s in rawSurahs)
        SurahMeta(
          number: s['n']! as int,
          arabicName: s['ar']! as String,
          transliteration: s['tr']! as String,
          englishName: s['en']! as String,
          verseCount: s['v']! as int,
          revelationPlace: s['rev']! as String,
          startPage: s['p1']! as int,
          endPage: s['p2']! as int,
        ),
    ];

    final surahStartIdx = List<int>.filled(115, 0);
    var acc = 0;
    for (int i = 0; i < surahs.length; i++) {
      surahStartIdx[i + 1] = acc;
      acc += surahs[i].verseCount;
    }

    int idxOf(int surah, int ayah) => surahStartIdx[surah] + (ayah - 1);

    List<List<VerseSpan>> parseSpanList(String key) {
      final outer = (map[key] as List).cast<List<Object?>>();
      return outer.map((entry) {
        return entry
            .cast<List<Object?>>()
            .map(
              (r) => VerseSpan(
                surahNumber: r[0]! as int,
                ayahFrom: r[1]! as int,
                ayahTo: r[2]! as int,
              ),
            )
            .toList(growable: false);
      }).toList(growable: false);
    }

    final pageSpans = parseSpanList('pages');
    final juzSpans = parseSpanList('juzs');
    final hizbSpans = parseSpanList('hizbs');

    final versePage = Uint16List(acc);
    for (int p = 0; p < pageSpans.length; p++) {
      for (final sp in pageSpans[p]) {
        for (int a = sp.ayahFrom; a <= sp.ayahTo; a++) {
          versePage[idxOf(sp.surahNumber, a)] = p + 1;
        }
      }
    }

    final verseJuz = Uint8List(acc);
    for (int j = 0; j < juzSpans.length; j++) {
      for (final sp in juzSpans[j]) {
        for (int a = sp.ayahFrom; a <= sp.ayahTo; a++) {
          verseJuz[idxOf(sp.surahNumber, a)] = j + 1;
        }
      }
    }

    final verseHizb = Uint8List(acc);
    for (int h = 0; h < hizbSpans.length; h++) {
      for (final sp in hizbSpans[h]) {
        for (int a = sp.ayahFrom; a <= sp.ayahTo; a++) {
          verseHizb[idxOf(sp.surahNumber, a)] = h + 1;
        }
      }
    }

    return MadinahMushafReference._(
      edition: map['edition'] as String? ?? 'madinah_hafs_asim',
      editionLabel:
          map['editionLabel'] as String? ?? "Madinah Mushaf (Hafs 'an 'Asim)",
      surahs: surahs,
      pageSpans: pageSpans,
      juzSpans: juzSpans,
      hizbSpans: hizbSpans,
      surahStartIdx: surahStartIdx,
      versePage: versePage,
      verseJuz: verseJuz,
      verseHizb: verseHizb,
    );
  }

  SurahMeta surahByNumber(int n) => surahs[(n - 1).clamp(0, surahs.length - 1)];

  /// 0-based global verse index (0..6235).
  int globalIndex(int surah, int ayah) => _surahStartIdx[surah] + (ayah - 1);

  int pageOf(int surah, int ayah) => _versePage[globalIndex(surah, ayah)];
  int juzOf(int surah, int ayah) => _verseJuz[globalIndex(surah, ayah)];
  int hizbOf(int surah, int ayah) => _verseHizb[globalIndex(surah, ayah)];

  /// Returns exact page/Juz/Hizb span for any verse range inside [surahNumber].
  MushafLocationRange locateRange(int surahNumber, int ayahFrom, int ayahTo) {
    final s = surahByNumber(surahNumber);
    final lo = ayahFrom.clamp(1, s.verseCount);
    final hi = ayahTo.clamp(lo, s.verseCount);
    return MushafLocationRange(
      startPage: pageOf(surahNumber, lo),
      endPage: pageOf(surahNumber, hi),
      startJuz: juzOf(surahNumber, lo),
      endJuz: juzOf(surahNumber, hi),
      startHizb: hizbOf(surahNumber, lo),
      endHizb: hizbOf(surahNumber, hi),
    );
  }

  List<VerseSpan> spansForPage(int pageNumber) =>
      pageSpans[(pageNumber - 1).clamp(0, pageSpans.length - 1)];

  List<VerseSpan> spansForJuz(int juzNumber) =>
      juzSpans[(juzNumber - 1).clamp(0, juzSpans.length - 1)];

  List<VerseSpan> spansForHizb(int hizbNumber) =>
      hizbSpans[(hizbNumber - 1).clamp(0, hizbSpans.length - 1)];

  int verseCountInSpans(List<VerseSpan> spans) =>
      spans.fold<int>(0, (sum, s) => sum + s.verseCount);

  String describeSpans(List<VerseSpan> spans) {
    return spans.map((sp) {
      final name = surahByNumber(sp.surahNumber).transliteration;
      return sp.ayahFrom == sp.ayahTo
          ? '$name ${sp.ayahFrom}'
          : '$name ${sp.ayahFrom}–${sp.ayahTo}';
    }).join(' · ');
  }
}
