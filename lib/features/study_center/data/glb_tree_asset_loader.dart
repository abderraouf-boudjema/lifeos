import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/glb_tree_model.dart';

/// Loads and caches the real exported `.glb` tree models from
/// `assets/models/trees/` (including decoding each model's embedded PNG leaf
/// spray atlas into a GPU-ready `ui.Image`).
///
/// Never falls back to procedural geometry — errors propagate explicitly so
/// missing or corrupted assets are always surfaced cleanly.
class GlbTreeAssetLoader {
  GlbTreeAssetLoader({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;
  final Map<String, Future<GlbTreeAsset>> _cache = {};

  Future<GlbTreeAsset> loadById(String treeAssetId) {
    final descriptor = TreeAssetCatalog.byId(treeAssetId);
    return _cache.putIfAbsent(descriptor.id, () => _load(descriptor));
  }

  Future<GlbTreeAsset> _load(TreeAssetDescriptor descriptor) async {
    final byteData = await _bundle.load(descriptor.assetPath);
    final bytes = byteData.buffer.asUint8List(
      byteData.offsetInBytes,
      byteData.lengthInBytes,
    );
    final parsed = GlbBinaryParser.parse(descriptor: descriptor, bytes: bytes);
    ui.Image? atlas;
    if (parsed.rawPngBytes != null && parsed.rawPngBytes!.isNotEmpty) {
      final completer = Completer<ui.Image>();
      ui.decodeImageFromList(parsed.rawPngBytes!, completer.complete);
      atlas = await completer.future;
    }
    return GlbTreeAsset(
      descriptor: parsed.descriptor,
      primitives: parsed.primitives,
      minY: parsed.minY,
      maxY: parsed.maxY,
      radiusXZ: parsed.radiusXZ,
      rawPngBytes: parsed.rawPngBytes,
      leafAtlasImage: atlas,
    );
  }
}

final glbTreeAssetLoaderProvider = Provider<GlbTreeAssetLoader>(
  (ref) => GlbTreeAssetLoader(),
);
