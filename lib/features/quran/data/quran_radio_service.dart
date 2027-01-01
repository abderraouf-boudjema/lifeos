import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../ambient_audio/domain/audio_models.dart';

class QuranRadioTrackMeta {
  const QuranRadioTrackMeta({
    required this.track,
    required this.fileSizeBytes,
    required this.modifiedAt,
  });

  final AudioTrack track;
  final int fileSizeBytes;
  final DateTime modifiedAt;
}

/// Discovers locally downloaded Quran audio files in `~/Downloads`
/// (and `~/Documents/lifeos_audio/quran`) without copying or moving user files.
class QuranRadioService {
  const QuranRadioService();

  static const Set<String> _audioExts = {
    '.mp3',
    '.m4a',
    '.ogg',
    '.opus',
    '.flac',
    '.wav',
  };

  static const List<String> _quranKeywords = [
    'quran',
    'surah',
    'sura',
    'recitation',
    'tilawah',
    'تلاوة',
    'سورة',
    'قرآن',
    'القرآن',
    'القارئ',
    'al-baqarah',
    'furqan',
    'النساء',
    'omar bin',
    'slidinskiy',
    'al-dosari',
    'dosari',
  ];

  bool _isAudioFile(String path) {
    final lower = path.toLowerCase();
    return _audioExts.any(lower.endsWith);
  }

  bool _looksLikeQuran(String fileName) {
    final lower = fileName.toLowerCase();
    return _quranKeywords.any(lower.contains);
  }

  ({String title, String reciter, int? surahNumber, String? surahName})
      _parseMetadata(String fileName) {
    final lower = fileName.toLowerCase();
    if (lower.contains('furqan') && lower.contains('slidinskiy')) {
      return (
        title: 'Surah Al-Furqan (with English Translation)',
        reciter: 'Umar Slidinskiy',
        surahNumber: 25,
        surahName: 'Al-Furqan',
      );
    }
    if (lower.contains('baqarah') && lower.contains('omar bin')) {
      return (
        title: 'Surah Al-Baqarah (No Vocal Effects)',
        reciter: 'Omar Bin Diaa Aldeen',
        surahNumber: 2,
        surahName: 'Al-Baqarah',
      );
    }
    if (fileName.contains('النساء') && fileName.contains('عبدالرحمن')) {
      return (
        title: 'Surah An-Nisa (تلاوة آسرة وعطرة)',
        reciter: 'Abdulrahman Al-Majid · عبدالرحمن الماجد',
        surahNumber: 4,
        surahName: 'An-Nisa',
      );
    }
    if (lower.contains('calm mind') && lower.contains('omar bin')) {
      return (
        title: 'Quran Recitation for a Calm Mind',
        reciter: 'Omar Bin Diaa Aldeen',
        surahNumber: null,
        surahName: null,
      );
    }

    final dotIdx = fileName.lastIndexOf('.');
    final base = dotIdx > 0 ? fileName.substring(0, dotIdx) : fileName;
    return (
      title: base.replaceAll('_', ' ').trim(),
      reciter: 'Local Downloads',
      surahNumber: null,
      surahName: null,
    );
  }

  Future<List<QuranRadioTrackMeta>> scanDownloadedQuranTracks() async {
    if (kIsWeb) return const [];
    final home = Platform.environment['HOME'];
    if (home == null || home.isEmpty) return const [];

    final dirs = [
      Directory('$home/Downloads'),
      Directory('$home/Documents/lifeos_audio/quran'),
    ];

    final found = <QuranRadioTrackMeta>[];
    final seenPaths = <String>{};

    for (final dir in dirs) {
      if (!await dir.exists()) continue;
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is! File) continue;
        if (!_isAudioFile(entity.path)) continue;
        final fileName = entity.uri.pathSegments.last;
        if (!_looksLikeQuran(fileName)) continue;
        if (!seenPaths.add(entity.path)) continue;

        final stat = await entity.stat();
        final meta = _parseMetadata(fileName);
        final track = AudioTrack(
          id: 'quran-radio-${entity.path.hashCode.abs()}',
          title: meta.title,
          artistOrReciter: meta.reciter,
          category: AudioCategory.quran,
          durationSeconds: 0,
          licenseLabel: 'Local Downloaded Audio',
          sourceAttribution: entity.path,
          availability: AudioAvailability.localUserFile,
          filePath: entity.path,
          surahNumber: meta.surahNumber,
          surahName: meta.surahName,
          collection: 'Quran Radio (Downloads)',
          subtitle: 'Local MP3 · ~/Downloads',
          tags: const ['quran', 'radio', 'downloads'],
        );

        found.add(
          QuranRadioTrackMeta(
            track: track,
            fileSizeBytes: stat.size,
            modifiedAt: stat.modified,
          ),
        );
      }
    }

    // Most recently downloaded first.
    found.sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
    return found;
  }
}

final quranRadioServiceProvider = Provider<QuranRadioService>((ref) {
  return const QuranRadioService();
});

final quranRadioDownloadedProvider =
    FutureProvider<List<QuranRadioTrackMeta>>((ref) {
  return ref.watch(quranRadioServiceProvider).scanDownloadedQuranTracks();
});
