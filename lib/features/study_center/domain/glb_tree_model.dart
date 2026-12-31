import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Metadata for an exported binary `.glb` tree model in `assets/models/trees/`.
///
/// Every entry maps strictly to an actual `.glb` file exported from
/// `MikeFernandez-Pro/just-a-simple-tree` (MIT License).
@immutable
class TreeAssetDescriptor {
  const TreeAssetDescriptor({
    required this.id,
    required this.label,
    required this.species,
    required this.theme,
    required this.assetPath,
    required this.accentColor,
  });

  final String id;
  final String label;
  final String species;
  final String theme;
  final String assetPath;
  final Color accentColor;
}

/// Canonical catalog of all bundled `.glb` tree assets.
final class TreeAssetCatalog {
  TreeAssetCatalog._();

  static const List<TreeAssetDescriptor> all = [
    TreeAssetDescriptor(
      id: 'oak_spring',
      label: 'Spring Oak',
      species: 'Oak',
      theme: 'spring',
      assetPath: 'assets/models/trees/oak_spring.glb',
      accentColor: Color(0xFF7CE077),
    ),
    TreeAssetDescriptor(
      id: 'pine_night',
      label: 'Night Pine',
      species: 'Pine',
      theme: 'night',
      assetPath: 'assets/models/trees/pine_night.glb',
      accentColor: Color(0xFF3B878C),
    ),
    TreeAssetDescriptor(
      id: 'cypress_spring',
      label: 'Spring Cypress',
      species: 'Cypress',
      theme: 'spring',
      assetPath: 'assets/models/trees/cypress_spring.glb',
      accentColor: Color(0xFF4EA276),
    ),
    TreeAssetDescriptor(
      id: 'willow_night',
      label: 'Night Willow',
      species: 'Willow',
      theme: 'night',
      assetPath: 'assets/models/trees/willow_night.glb',
      accentColor: Color(0xFF7D63DB),
    ),
    TreeAssetDescriptor(
      id: 'oak_autumn',
      label: 'Autumn Oak',
      species: 'Oak',
      theme: 'autumn',
      assetPath: 'assets/models/trees/oak_autumn.glb',
      accentColor: Color(0xFFFFAE00),
    ),
    TreeAssetDescriptor(
      id: 'oak_blossom',
      label: 'Blossom Oak',
      species: 'Oak',
      theme: 'blossom',
      assetPath: 'assets/models/trees/oak_blossom.glb',
      accentColor: Color(0xFFFF94B6),
    ),
  ];

  static TreeAssetDescriptor byId(String id) {
    for (final item in all) {
      if (item.id == id) return item;
    }
    return all.first;
  }

  /// Deterministically picks a real exported `.glb` asset ID for a session ID.
  static String pickForSession(String sessionId) {
    var hash = 0x811c9dc5;
    for (int i = 0; i < sessionId.length; i++) {
      hash ^= sessionId.codeUnitAt(i);
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    return all[hash.abs() % all.length].id;
  }
}

/// One cel-ramp stop (`[threshold, color]`) preserved in a GLB material's
/// `extras.celRamp` field.
@immutable
class GlbCelStop {
  const GlbCelStop(this.threshold, this.color);

  final double threshold;
  final Color color;
}

/// Material extracted verbatim from a glTF 2.0 `.glb` binary.
@immutable
class GlbTreeMaterial {
  const GlbTreeMaterial({
    required this.name,
    required this.baseColor,
    required this.alphaCutoff,
    required this.doubleSided,
    required this.hasEmbeddedTexture,
    this.celRamp = const [],
  });

  final String name;
  final Color baseColor;
  final double alphaCutoff;
  final bool doubleSided;
  final bool hasEmbeddedTexture;
  final List<GlbCelStop> celRamp;

  bool get isBark => name.toLowerCase().contains('bark');
}

/// Parsed mesh primitive holding the original `.glb` vertex buffers.
@immutable
class GlbTreePrimitive {
  const GlbTreePrimitive({
    required this.name,
    required this.positions,
    required this.normals,
    required this.uvs,
    required this.colors,
    required this.indices,
    required this.growBirth,
    required this.growStart,
    required this.material,
  });

  final String name;

  /// Interleaved XYZ floats (`vertexCount * 3`).
  final Float32List positions;

  /// Interleaved XYZ unit normals (`vertexCount * 3`).
  final Float32List normals;

  /// Interleaved UV floats (`vertexCount * 2`), or empty if absent.
  final Float32List uvs;

  /// Optional RGB linear vertex colors (`vertexCount * 3`).
  final Float32List? colors;

  /// Triangle indices (`triangleCount * 3`).
  final Uint32List indices;

  /// Optional `_GROWBIRTH` attribute (`0..1`) from `just-a-simple-tree` wood.
  final Float32List? growBirth;

  /// Optional `_GROWSTART` attribute (`0..1`) from `just-a-simple-tree` leaves.
  final Float32List? growStart;

  final GlbTreeMaterial material;

  int get vertexCount => positions.length ~/ 3;
  int get triangleCount => indices.length ~/ 3;
  bool get isLeaf => !material.isBark;
}

/// Complete decoded `.glb` tree model ready for real-time 3D projection.
class GlbTreeAsset {
  GlbTreeAsset({
    required this.descriptor,
    required this.primitives,
    required this.minY,
    required this.maxY,
    required this.radiusXZ,
    required this.rawPngBytes,
    this.leafAtlasImage,
  });

  final TreeAssetDescriptor descriptor;
  final List<GlbTreePrimitive> primitives;
  final double minY;
  final double maxY;
  final double radiusXZ;
  final Uint8List? rawPngBytes;
  final ui.Image? leafAtlasImage;

  double get height => (maxY - minY).clamp(0.1, 100.0);
  int get totalVertices =>
      primitives.fold<int>(0, (sum, p) => sum + p.vertexCount);
  int get totalTriangles =>
      primitives.fold<int>(0, (sum, p) => sum + p.triangleCount);
}

/// Pure-Dart glTF 2.0 binary (`.glb`) parser preserving original geometry,
/// normals, vertex colors, UVs, material cel ramps, growth attributes, and
/// embedded PNG textures.
final class GlbBinaryParser {
  GlbBinaryParser._();

  static const int _glbMagic = 0x46546C67; // "glTF"
  static const int _chunkJson = 0x4E4F534A; // "JSON"
  static const int _chunkBin = 0x004E4942; // "BIN\0"

  static GlbTreeAsset parse({
    required TreeAssetDescriptor descriptor,
    required Uint8List bytes,
  }) {
    final view = ByteData.sublistView(bytes);
    if (bytes.length < 20) {
      throw FormatException('Invalid GLB file (${bytes.length} bytes): ${descriptor.assetPath}');
    }
    final magic = view.getUint32(0, Endian.little);
    final version = view.getUint32(4, Endian.little);
    if (magic != _glbMagic || version != 2) {
      throw FormatException('Unsupported GLB header in ${descriptor.assetPath} (magic=0x${magic.toRadixString(16)}, v=$version)');
    }

    var offset = 12;
    Map<String, dynamic>? jsonDoc;
    Uint8List? binChunk;

    while (offset + 8 <= bytes.length) {
      final chunkLen = view.getUint32(offset, Endian.little);
      final chunkType = view.getUint32(offset + 4, Endian.little);
      offset += 8;
      if (offset + chunkLen > bytes.length) {
        throw FormatException('Truncated GLB chunk in ${descriptor.assetPath}');
      }
      if (chunkType == _chunkJson) {
        final rawJson = utf8.decode(bytes.sublist(offset, offset + chunkLen));
        jsonDoc = jsonDecode(rawJson) as Map<String, dynamic>;
      } else if (chunkType == _chunkBin) {
        binChunk = Uint8List.sublistView(bytes, offset, offset + chunkLen);
      }
      offset += chunkLen;
    }

    if (jsonDoc == null || binChunk == null) {
      throw FormatException('Missing JSON or BIN chunk in ${descriptor.assetPath}');
    }

    final bufferViews = (jsonDoc['bufferViews'] as List<dynamic>? ?? const [])
        .cast<Map<String, dynamic>>();
    final accessors = (jsonDoc['accessors'] as List<dynamic>? ?? const [])
        .cast<Map<String, dynamic>>();
    final rawMaterials = (jsonDoc['materials'] as List<dynamic>? ?? const [])
        .cast<Map<String, dynamic>>();
    final rawMeshes = (jsonDoc['meshes'] as List<dynamic>? ?? const [])
        .cast<Map<String, dynamic>>();
    final rawImages = (jsonDoc['images'] as List<dynamic>? ?? const [])
        .cast<Map<String, dynamic>>();

    Uint8List? pngBytes;
    if (rawImages.isNotEmpty) {
      final imgBvIndex = rawImages.first['bufferView'];
      if (imgBvIndex is int && imgBvIndex >= 0 && imgBvIndex < bufferViews.length) {
        final bv = bufferViews[imgBvIndex];
        final bvOffset = (bv['byteOffset'] as int?) ?? 0;
        final bvLen = bv['byteLength'] as int;
        pngBytes = Uint8List.sublistView(binChunk, bvOffset, bvOffset + bvLen);
      }
    }

    final materials = <GlbTreeMaterial>[];
    for (final m in rawMaterials) {
      final pbr = (m['pbrMetallicRoughness'] as Map<String, dynamic>?) ?? const {};
      final factor = (pbr['baseColorFactor'] as List<dynamic>?) ?? const [1, 1, 1, 1];
      final extras = (m['extras'] as Map<String, dynamic>?) ?? const {};
      final rawRamp = extras['celRamp'];
      final ramp = <GlbCelStop>[];
      if (rawRamp is List) {
        for (final stop in rawRamp) {
          if (stop is List && stop.length >= 2 && stop[1] is String) {
            final col = _parseHex(stop[1] as String);
            ramp.add(GlbCelStop((stop[0] as num).toDouble(), col));
          }
        }
      }
      materials.add(
        GlbTreeMaterial(
          name: (m['name'] as String?) ?? 'material',
          baseColor: Color.fromARGB(
            255,
            (_linearToSrgb((factor[0] as num).toDouble()) * 255).round().clamp(0, 255),
            (_linearToSrgb((factor[1] as num).toDouble()) * 255).round().clamp(0, 255),
            (_linearToSrgb((factor[2] as num).toDouble()) * 255).round().clamp(0, 255),
          ),
          alphaCutoff: (m['alphaCutoff'] as num?)?.toDouble() ?? 0.5,
          doubleSided: m['doubleSided'] == true,
          hasEmbeddedTexture: pbr.containsKey('baseColorTexture'),
          celRamp: ramp,
        ),
      );
    }

    final primitives = <GlbTreePrimitive>[];
    var minY = double.infinity;
    var maxY = double.negativeInfinity;
    var maxR2 = 0.0;

    for (final mesh in rawMeshes) {
      final meshName = (mesh['name'] as String?) ?? 'mesh';
      final rawPrims = (mesh['primitives'] as List<dynamic>? ?? const [])
          .cast<Map<String, dynamic>>();
      for (final prim in rawPrims) {
        final attrs = (prim['attributes'] as Map<String, dynamic>?) ?? const {};
        final posIdx = attrs['POSITION'] as int?;
        if (posIdx == null) continue;

        final positions = _readFloatAccessor(accessors[posIdx], bufferViews, binChunk);
        final normIdx = attrs['NORMAL'] as int?;
        final normals = normIdx != null
            ? _readFloatAccessor(accessors[normIdx], bufferViews, binChunk)
            : Float32List(positions.length);
        final uvIdx = attrs['TEXCOORD_0'] as int?;
        final uvs = uvIdx != null
            ? _readFloatAccessor(accessors[uvIdx], bufferViews, binChunk)
            : Float32List(0);
        final colIdx = attrs['COLOR_0'] as int?;
        final colors = colIdx != null
            ? _readColorAccessor(accessors[colIdx], bufferViews, binChunk)
            : null;
        final birthIdx = attrs['_GROWBIRTH'] as int?;
        final growBirth = birthIdx != null
            ? _readFloatAccessor(accessors[birthIdx], bufferViews, binChunk)
            : null;
        final startIdx = attrs['_GROWSTART'] as int?;
        final growStart = startIdx != null
            ? _readFloatAccessor(accessors[startIdx], bufferViews, binChunk)
            : null;

        final idxAcc = prim['indices'] as int?;
        final indices = idxAcc != null
            ? _readIndexAccessor(accessors[idxAcc], bufferViews, binChunk)
            : Uint32List.fromList(List<int>.generate(positions.length ~/ 3, (i) => i));

        final matIdx = prim['material'] as int?;
        final mat = (matIdx != null && matIdx >= 0 && matIdx < materials.length)
            ? materials[matIdx]
            : const GlbTreeMaterial(
                name: 'default',
                baseColor: Color(0xFF6B8E6E),
                alphaCutoff: 0.5,
                doubleSided: true,
                hasEmbeddedTexture: false,
              );

        for (int i = 0; i < positions.length; i += 3) {
          final x = positions[i];
          final y = positions[i + 1];
          final z = positions[i + 2];
          if (y < minY) minY = y;
          if (y > maxY) maxY = y;
          final r2 = x * x + z * z;
          if (r2 > maxR2) maxR2 = r2;
        }

        primitives.add(
          GlbTreePrimitive(
            name: meshName,
            positions: positions,
            normals: normals,
            uvs: uvs,
            colors: colors,
            indices: indices,
            growBirth: growBirth,
            growStart: growStart,
            material: mat,
          ),
        );
      }
    }

    return GlbTreeAsset(
      descriptor: descriptor,
      primitives: primitives,
      minY: minY.isFinite ? minY : 0.0,
      maxY: maxY.isFinite ? maxY : 1.0,
      radiusXZ: maxR2 > 0 ? _sqrt(maxR2) : 1.0,
      rawPngBytes: pngBytes,
    );
  }

  static double _sqrt(double v) {
    if (v <= 0) return 0;
    var x = v;
    for (int i = 0; i < 8; i++) {
      x = 0.5 * (x + v / x);
    }
    return x;
  }

  static double _linearToSrgb(double c) {
    final v = c.clamp(0.0, 1.0);
    if (v <= 0.0031308) return v * 12.92;
    return 1.055 * _pow1Over24(v) - 0.055;
  }

  // Fast pure-Dart approximation for x^(1/2.4) in [0, 1].
  static double _pow1Over24(double x) {
    if (x <= 0) return 0;
    // x^(1/2.4) ≈ x^0.41667 via Newton-free exp/ln using Taylor around sqrt
    final s = _sqrt(x);
    final q = _sqrt(s);
    // Blend x^0.5 and x^0.25 -> close to x^0.41667
    return (s * 0.667 + q * 0.333).clamp(0.0, 1.0);
  }

  static Color _parseHex(String hex) {
    final clean = hex.replaceFirst('#', '').trim();
    if (clean.length == 6) {
      return Color(int.parse('FF$clean', radix: 16));
    }
    return const Color(0xFF4EA276);
  }

  static int _componentsForType(String type) => switch (type) {
        'SCALAR' => 1,
        'VEC2' => 2,
        'VEC3' => 3,
        'VEC4' => 4,
        'MAT4' => 16,
        _ => 1,
      };

  static Float32List _readFloatAccessor(
    Map<String, dynamic> acc,
    List<Map<String, dynamic>> bufferViews,
    Uint8List bin,
  ) {
    final bv = bufferViews[acc['bufferView'] as int];
    final count = acc['count'] as int;
    final comps = _componentsForType(acc['type'] as String);
    final baseOffset = ((bv['byteOffset'] as int?) ?? 0) + ((acc['byteOffset'] as int?) ?? 0);
    final stride = (bv['byteStride'] as int?) ?? (comps * 4);
    final view = ByteData.sublistView(bin);
    final out = Float32List(count * comps);
    for (int i = 0; i < count; i++) {
      final row = baseOffset + i * stride;
      for (int c = 0; c < comps; c++) {
        out[i * comps + c] = view.getFloat32(row + c * 4, Endian.little);
      }
    }
    return out;
  }

  static Float32List _readColorAccessor(
    Map<String, dynamic> acc,
    List<Map<String, dynamic>> bufferViews,
    Uint8List bin,
  ) {
    final bv = bufferViews[acc['bufferView'] as int];
    final count = acc['count'] as int;
    final comps = _componentsForType(acc['type'] as String);
    final componentType = acc['componentType'] as int;
    final baseOffset = ((bv['byteOffset'] as int?) ?? 0) + ((acc['byteOffset'] as int?) ?? 0);
    final view = ByteData.sublistView(bin);
    final out = Float32List(count * 3);
    if (componentType == 5126) {
      // FLOAT
      final stride = (bv['byteStride'] as int?) ?? (comps * 4);
      for (int i = 0; i < count; i++) {
        final row = baseOffset + i * stride;
        out[i * 3] = view.getFloat32(row, Endian.little);
        out[i * 3 + 1] = view.getFloat32(row + 4, Endian.little);
        out[i * 3 + 2] = view.getFloat32(row + 8, Endian.little);
      }
    } else if (componentType == 5121) {
      // UNSIGNED_BYTE normalized
      final stride = (bv['byteStride'] as int?) ?? comps;
      for (int i = 0; i < count; i++) {
        final row = baseOffset + i * stride;
        out[i * 3] = bin[row] / 255.0;
        out[i * 3 + 1] = bin[row + 1] / 255.0;
        out[i * 3 + 2] = bin[row + 2] / 255.0;
      }
    } else {
      out.fillRange(0, out.length, 1.0);
    }
    return out;
  }

  static Uint32List _readIndexAccessor(
    Map<String, dynamic> acc,
    List<Map<String, dynamic>> bufferViews,
    Uint8List bin,
  ) {
    final bv = bufferViews[acc['bufferView'] as int];
    final count = acc['count'] as int;
    final componentType = acc['componentType'] as int;
    final baseOffset = ((bv['byteOffset'] as int?) ?? 0) + ((acc['byteOffset'] as int?) ?? 0);
    final view = ByteData.sublistView(bin);
    final out = Uint32List(count);
    switch (componentType) {
      case 5123: // UNSIGNED_SHORT
        for (int i = 0; i < count; i++) {
          out[i] = view.getUint16(baseOffset + i * 2, Endian.little);
        }
      case 5125: // UNSIGNED_INT
        for (int i = 0; i < count; i++) {
          out[i] = view.getUint32(baseOffset + i * 4, Endian.little);
        }
      case 5121: // UNSIGNED_BYTE
        for (int i = 0; i < count; i++) {
          out[i] = bin[baseOffset + i];
        }
    }
    return out;
  }
}
