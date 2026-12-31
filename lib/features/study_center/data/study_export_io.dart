import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

Future<String?> saveAndShareExport({
  required String content,
  required String filename,
  required String mimeType,
  required String label,
}) async {
  final dir = await getApplicationDocumentsDirectory();
  final exportDir = Directory('${dir.path}/lifeos_exports');
  if (!await exportDir.exists()) {
    await exportDir.create(recursive: true);
  }
  final file = File('${exportDir.path}/$filename');
  await file.writeAsString(content, flush: true);

  try {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: mimeType)],
        subject: 'LifeOS Study Journal ($label)',
      ),
    );
  } catch (_) {
    // Desktop Linux may not expose a share target; saved path is returned.
  }

  return file.path;
}
