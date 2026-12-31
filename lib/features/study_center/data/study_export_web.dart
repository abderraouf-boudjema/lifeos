import 'dart:convert';
import 'dart:typed_data';

import 'package:share_plus/share_plus.dart';

Future<String?> saveAndShareExport({
  required String content,
  required String filename,
  required String mimeType,
  required String label,
}) async {
  final bytes = Uint8List.fromList(utf8.encode(content));
  await SharePlus.instance.share(
    ShareParams(
      files: [
        XFile.fromData(bytes, mimeType: mimeType, name: filename),
      ],
      subject: 'LifeOS Study Journal ($label)',
    ),
  );
  return null;
}
