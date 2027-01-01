import 'dart:math' as math;

class TrackPoint {
  const TrackPoint({
    required this.latitude,
    required this.longitude,
    this.elevationMeters,
    this.accuracyMeters,
    required this.recordedAt,
  });

  final double latitude;
  final double longitude;
  final double? elevationMeters;
  final double? accuracyMeters;
  final DateTime recordedAt;

  Map<String, Object?> toJson() => {
        'lat': latitude,
        'lon': longitude,
        if (elevationMeters != null) 'ele': elevationMeters,
        if (accuracyMeters != null) 'acc': accuracyMeters,
        'ts': recordedAt.toUtc().toIso8601String(),
      };

  static TrackPoint? fromJson(Map<String, Object?> json) {
    final lat = (json['lat'] as num?)?.toDouble();
    final lon = (json['lon'] as num?)?.toDouble();
    final ts = json['ts'] as String?;
    if (lat == null || lon == null || ts == null) return null;
    if (lat < -90 || lat > 90 || lon < -180 || lon > 180) return null;
    return TrackPoint(
      latitude: lat,
      longitude: lon,
      elevationMeters: (json['ele'] as num?)?.toDouble(),
      accuracyMeters: (json['acc'] as num?)?.toDouble(),
      recordedAt: DateTime.tryParse(ts) ?? DateTime.utc(2027),
    );
  }
}

class ComputedSplit {
  const ComputedSplit({
    required this.splitIndex,
    required this.distanceMeters,
    required this.durationSeconds,
    required this.paceSecPerKm,
    required this.elevationChangeMeters,
  });

  final int splitIndex;
  final double distanceMeters;
  final int durationSeconds;
  final double paceSecPerKm;
  final double elevationChangeMeters;
}

class PrDistanceTarget {
  const PrDistanceTarget({
    required this.key,
    required this.label,
    required this.meters,
  });

  final String key;
  final String label;
  final double meters;
}

abstract final class RunningMath {
  static const double earthRadiusMeters = 6371000.0;
  static const double metersPerMile = 1609.344;

  static const List<PrDistanceTarget> prDistances = [
    PrDistanceTarget(key: '400m', label: '400 m', meters: 400),
    PrDistanceTarget(key: '800m', label: '800 m', meters: 800),
    PrDistanceTarget(key: '1k', label: '1 km', meters: 1000),
    PrDistanceTarget(key: '1mi', label: '1 mile', meters: 1609.344),
    PrDistanceTarget(key: '3k', label: '3 km', meters: 3000),
    PrDistanceTarget(key: '5k', label: '5 km', meters: 5000),
    PrDistanceTarget(key: '10k', label: '10 km', meters: 10000),
    PrDistanceTarget(key: '15k', label: '15 km', meters: 15000),
    PrDistanceTarget(key: '20k', label: '20 km', meters: 20000),
    PrDistanceTarget(
      key: 'half_marathon',
      label: 'Half Marathon',
      meters: 21097.5,
    ),
    PrDistanceTarget(key: 'marathon', label: 'Marathon', meters: 42195.0),
  ];

  static double _degToRad(double deg) => deg * (math.pi / 180.0);

  /// Great-circle Haversine distance in meters.
  static double haversineMeters(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    final dLat = _degToRad(lat2 - lat1);
    final dLon = _degToRad(lon2 - lon1);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_degToRad(lat1)) *
            math.cos(_degToRad(lat2)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusMeters * c;
  }

  /// Filters low-accuracy GPS readings and impossible teleportation jumps.
  static List<TrackPoint> filterGpsPoints(
    List<TrackPoint> raw, {
    double maxAccuracyMeters = 35.0,
    double maxSpeedMps = 12.0,
  }) {
    final filtered = <TrackPoint>[];
    for (final pt in raw) {
      if (pt.latitude < -90 ||
          pt.latitude > 90 ||
          pt.longitude < -180 ||
          pt.longitude > 180) {
        continue;
      }
      if (pt.accuracyMeters != null && pt.accuracyMeters! > maxAccuracyMeters) {
        continue;
      }
      if (filtered.isNotEmpty) {
        final prev = filtered.last;
        final dist = haversineMeters(
          prev.latitude,
          prev.longitude,
          pt.latitude,
          pt.longitude,
        );
        final dt = pt.recordedAt.difference(prev.recordedAt).inMilliseconds /
            1000.0;
        if (dt > 0 && (dist / dt) > maxSpeedMps) {
          continue; // Impossible jump for running.
        }
      }
      filtered.add(pt);
    }
    return filtered;
  }

  /// Computes total distance and elevation gain (with 2m hysteresis to filter noise).
  static ({double distanceMeters, double elevationGainMeters})
      computeDistanceAndElevation(List<TrackPoint> points) {
    if (points.length < 2) {
      return (distanceMeters: 0.0, elevationGainMeters: 0.0);
    }
    var totalDist = 0.0;
    var totalGain = 0.0;
    double? lastSignificantEle = points.first.elevationMeters;

    for (var i = 1; i < points.length; i++) {
      final a = points[i - 1];
      final b = points[i];
      totalDist += haversineMeters(
        a.latitude,
        a.longitude,
        b.latitude,
        b.longitude,
      );
      if (b.elevationMeters != null) {
        if (lastSignificantEle == null) {
          lastSignificantEle = b.elevationMeters;
        } else {
          final diff = b.elevationMeters! - lastSignificantEle;
          if (diff >= 2.0) {
            totalGain += diff;
            lastSignificantEle = b.elevationMeters;
          } else if (diff <= -2.0) {
            lastSignificantEle = b.elevationMeters;
          }
        }
      }
    }
    return (distanceMeters: totalDist, elevationGainMeters: totalGain);
  }

  static double paceSecPerKm(double distanceMeters, int durationSeconds) {
    if (distanceMeters <= 10 || durationSeconds <= 0) return 0.0;
    return durationSeconds / (distanceMeters / 1000.0);
  }

  static double speedKmh(double distanceMeters, int durationSeconds) {
    if (distanceMeters <= 0 || durationSeconds <= 0) return 0.0;
    return (distanceMeters / 1000.0) / (durationSeconds / 3600.0);
  }

  static String formatPace(double secPerKm, {bool useMiles = false}) {
    if (secPerKm <= 0 || secPerKm.isNaN || secPerKm.isInfinite) return '--:--';
    final effectiveSec =
        useMiles ? (secPerKm * (metersPerMile / 1000.0)) : secPerKm;
    final mins = effectiveSec ~/ 60;
    final secs = (effectiveSec % 60).round().clamp(0, 59);
    final unit = useMiles ? '/mi' : '/km';
    return '$mins:${secs.toString().padLeft(2, '0')} $unit';
  }

  static String formatDuration(int totalSeconds) {
    final h = totalSeconds ~/ 3600;
    final m = (totalSeconds % 3600) ~/ 60;
    final s = totalSeconds % 60;
    if (h > 0) {
      return '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  static String formatDistance(double meters, {bool useMiles = false}) {
    if (useMiles) {
      return '${(meters / metersPerMile).toStringAsFixed(2)} mi';
    }
    return '${(meters / 1000.0).toStringAsFixed(2)} km';
  }

  /// Generates splits from filtered GPS points.
  static List<ComputedSplit> generateSplitsFromPoints(
    List<TrackPoint> points, {
    double splitLengthMeters = 1000.0,
  }) {
    if (points.length < 2 || splitLengthMeters <= 0) return const [];
    final splits = <ComputedSplit>[];
    var accumDist = 0.0;
    var splitStartTime = points.first.recordedAt;
    var splitStartEle = points.first.elevationMeters ?? 0.0;
    var splitIdx = 1;

    for (var i = 1; i < points.length; i++) {
      final a = points[i - 1];
      final b = points[i];
      accumDist += haversineMeters(
        a.latitude,
        a.longitude,
        b.latitude,
        b.longitude,
      );
      if (accumDist >= splitLengthMeters) {
        final dur = b.recordedAt.difference(splitStartTime).inSeconds.clamp(1, 86400);
        final eleChange = (b.elevationMeters ?? splitStartEle) - splitStartEle;
        splits.add(
          ComputedSplit(
            splitIndex: splitIdx++,
            distanceMeters: accumDist,
            durationSeconds: dur,
            paceSecPerKm: paceSecPerKm(accumDist, dur),
            elevationChangeMeters: eleChange,
          ),
        );
        accumDist = 0.0;
        splitStartTime = b.recordedAt;
        splitStartEle = b.elevationMeters ?? splitStartEle;
      }
    }

    if (accumDist >= 50.0) {
      final last = points.last;
      final dur = last.recordedAt.difference(splitStartTime).inSeconds.clamp(1, 86400);
      final eleChange = (last.elevationMeters ?? splitStartEle) - splitStartEle;
      splits.add(
        ComputedSplit(
          splitIndex: splitIdx,
          distanceMeters: accumDist,
          durationSeconds: dur,
          paceSecPerKm: paceSecPerKm(accumDist, dur),
          elevationChangeMeters: eleChange,
        ),
      );
    }
    return splits;
  }

  /// Riegel race-time estimate. Returns null when input data is insufficient
  /// (< 3000 m or <= 0 s). Clearly an estimate, never a guarantee.
  static int? estimateRaceTimeSeconds({
    required double referenceDistanceMeters,
    required int referenceTimeSeconds,
    required double targetDistanceMeters,
  }) {
    if (referenceDistanceMeters < 3000 ||
        referenceTimeSeconds <= 0 ||
        targetDistanceMeters <= 0) {
      return null;
    }
    final ratio = targetDistanceMeters / referenceDistanceMeters;
    return (referenceTimeSeconds * math.pow(ratio, 1.06)).round();
  }
}

/// Validates and parses/exports GPX 1.1 tracks cleanly without external deps.
abstract final class GpxCodec {
  static final _trkptRegex = RegExp(
    r'<trkpt\s+[^>]*lat="([^"]+)"[^>]*lon="([^"]+)"[^>]*>(.*?)</trkpt>',
    dotAll: true,
  );
  static final _eleRegex = RegExp(r'<ele>([^<]+)</ele>');
  static final _timeRegex = RegExp(r'<time>([^<]+)</time>');
  static final _nameRegex = RegExp(r'<name>([^<]+)</name>');

  static ({String name, List<TrackPoint> points}) parseGpx(String xml) {
    if (!xml.contains('<gpx') || (!xml.contains('<trkpt') && !xml.contains('<rtept'))) {
      throw const FormatException('Invalid GPX file: missing <gpx> or track points.');
    }
    final nameMatch = _nameRegex.firstMatch(xml);
    final name = nameMatch?.group(1)?.trim() ?? 'Imported GPX Route';
    final points = <TrackPoint>[];
    var fallbackTime = DateTime.utc(2027, 1, 1);

    for (final m in _trkptRegex.allMatches(xml)) {
      final lat = double.tryParse(m.group(1) ?? '');
      final lon = double.tryParse(m.group(2) ?? '');
      if (lat == null || lon == null) continue;
      if (lat < -90 || lat > 90 || lon < -180 || lon > 180) continue;

      final body = m.group(3) ?? '';
      final ele = double.tryParse(_eleRegex.firstMatch(body)?.group(1) ?? '');
      final timeStr = _timeRegex.firstMatch(body)?.group(1);
      final ts = timeStr != null ? DateTime.tryParse(timeStr) : null;

      points.add(
        TrackPoint(
          latitude: lat,
          longitude: lon,
          elevationMeters: ele,
          recordedAt: ts ?? fallbackTime,
        ),
      );
      fallbackTime = fallbackTime.add(const Duration(seconds: 5));
    }

    if (points.isEmpty) {
      throw const FormatException('GPX file contains no valid coordinates.');
    }
    return (name: name, points: points);
  }

  static String exportGpx({
    required String name,
    required List<TrackPoint> points,
  }) {
    final buf = StringBuffer()
      ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
      ..writeln('<gpx version="1.1" creator="LifeOS">')
      ..writeln('  <trk>')
      ..writeln('    <name>${_escapeXml(name)}</name>')
      ..writeln('    <trkseg>');
    for (final pt in points) {
      buf.writeln(
        '      <trkpt lat="${pt.latitude.toStringAsFixed(6)}" lon="${pt.longitude.toStringAsFixed(6)}">',
      );
      if (pt.elevationMeters != null) {
        buf.writeln('        <ele>${pt.elevationMeters!.toStringAsFixed(1)}</ele>');
      }
      buf.writeln('        <time>${pt.recordedAt.toUtc().toIso8601String()}</time>');
      buf.writeln('      </trkpt>');
    }
    buf
      ..writeln('    </trkseg>')
      ..writeln('  </trk>')
      ..writeln('</gpx>');
    return buf.toString();
  }

  static String _escapeXml(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;');
}
