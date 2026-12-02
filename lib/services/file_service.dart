import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class FileService {
  Future<String> saveImagePermanently(String sourcePath) async {
    final documentsDirectory = await getApplicationDocumentsDirectory();
    final extension = p.extension(sourcePath);
    final fileName =
        'scene_${DateTime.now().millisecondsSinceEpoch}${extension.isEmpty ? '.jpg' : extension}';
    final newPath = p.join(documentsDirectory.path, fileName);
    await File(sourcePath).copy(newPath);
    return newPath;
  }
}
