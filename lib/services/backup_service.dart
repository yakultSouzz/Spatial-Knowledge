import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/services/import_service.dart';

class BackupService {
  static const int _maxEntries = 1000;
  static const int _maxEntryBytes = 50 * 1024 * 1024;
  static const int _maxTotalBytes = 300 * 1024 * 1024;

  Future<String> exportZip({Directory? directory}) async {
    final directory_ = directory ?? await getTemporaryDirectory();
    final jsonPath = await DatabaseHelper.instance.exportDatabaseToJson(
      directory: directory_,
    );
    final backup =
        jsonDecode(await File(jsonPath).readAsString()) as Map<String, dynamic>;

    final imageNames = <String, String>{};
    var imageIndex = 0;
    final encoder = ZipFileEncoder();
    final zipPath = p.join(directory_.path, 'ske_backup.zip');

    try {
      encoder.create(zipPath);
      String? prepareImageValue(String? value) {
        if (value == null || value.isEmpty || _isAssetOrUri(value)) {
          return null;
        }
        final file = File(value);
        if (!file.existsSync()) return null;
        var archiveName = imageNames[value];
        if (archiveName == null) {
          imageIndex++;
          archiveName =
              'images/${imageIndex}_${_safeFileName(p.basename(value))}';
          imageNames[value] = archiveName;
        }
        return archiveName;
      }

      void prepareList(String key, String field) {
        final rows = backup[key];
        if (rows is! List) {
          return;
        }
        for (final row in rows) {
          if (row is! Map) {
            continue;
          }
          final value = row[field];
          if (value is! String) continue;
          final archiveName = prepareImageValue(value);
          if (archiveName != null) row[field] = archiveName;
        }
      }

      prepareList('scenes', 'image_path');
      prepareList('hotspots', 'customIconPath');
      prepareList('sceneParts', 'image_path');
      prepareList('structureBlocks', 'image_path');
      prepareList('cutouts', 'image_path');
      prepareList('roomObjects', 'image_path');
      prepareList('objectMemories', 'image_path');
      prepareList('surfaceLayers', 'image_path');
      final customPrefabs = backup['customPrefabs'];
      if (customPrefabs is List) {
        for (final row in customPrefabs) {
          if (row is! Map) continue;
          final raw = row['blocks_json'];
          if (raw is! String || raw.isEmpty) continue;
          try {
            final decoded = jsonDecode(raw);
            if (decoded is! List) continue;
            var changed = false;
            for (final entry in decoded) {
              if (entry is! Map) continue;
              final value = entry['image_path'];
              if (value is! String) continue;
              final archiveName = prepareImageValue(value);
              if (archiveName != null) {
                entry['image_path'] = archiveName;
                changed = true;
              }
            }
            if (changed) row['blocks_json'] = jsonEncode(decoded);
          } catch (_) {}
        }
      }

      for (final entry in imageNames.entries) {
        await encoder.addFile(File(entry.key), entry.value);
      }

      final jsonBytes = utf8.encode(jsonEncode(backup));
      encoder.addArchiveFile(
        ArchiveFile('backup.json', jsonBytes.length, jsonBytes),
      );
      await encoder.close();
    } catch (_) {
      try {
        await encoder.close();
      } catch (_) {}
      try {
        await File(zipPath).delete();
      } catch (_) {}
      rethrow;
    }

    return zipPath;
  }

  Future<PreparedBackup> prepare(String path) async {
    if (path.toLowerCase().endsWith('.json')) {
      final parsed = await ImportService().parse(
        await File(path).readAsString(),
      );
      return PreparedBackup(parsed: parsed);
    }
    if (!path.toLowerCase().endsWith('.zip')) {
      throw const ImportException('Escolha um backup .json ou .zip');
    }
    return _prepareZip(path);
  }

  Future<PreparedBackup> _prepareZip(String path) async {
    final bytes = await File(path).readAsBytes();
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes);
    } catch (_) {
      throw const ImportException('Arquivo .zip inválido ou corrompido');
    }

    if (archive.length > _maxEntries) {
      throw const ImportException('Zip com arquivos demais');
    }

    final entries = <String, ArchiveFile>{};
    var totalBytes = 0;
    for (final file in archive) {
      if (file.isSymbolicLink) {
        throw ImportException('Zip contém link simbólico: ${file.name}');
      }
      if (file.isDirectory) {
        continue;
      }
      final name = _safeArchiveName(file.name);
      if (entries.containsKey(name)) {
        throw ImportException('Zip tem entrada duplicada: $name');
      }
      if (file.size > _maxEntryBytes) {
        throw ImportException('Arquivo grande demais no zip: $name');
      }
      totalBytes += file.size;
      if (totalBytes > _maxTotalBytes) {
        throw const ImportException('Zip grande demais');
      }
      entries[name] = file;
    }

    final backupFile = entries['backup.json'];
    if (backupFile == null) {
      throw const ImportException('Zip não contém backup.json');
    }

    final tempDir = await Directory.systemTemp.createTemp('ske_backup_');
    try {
      final imageMap = <String, String>{};
      for (final entry in entries.entries) {
        if (entry.key != 'backup.json' && !entry.key.startsWith('images/')) {
          throw ImportException(
            'Entrada inesperada no zip: ${entry.key}. Esperado apenas backup.json e images/.',
          );
        }
      }
      var index = 0;
      final referenced = _collectImagePaths(backupFile);
      for (final name in entries.keys.where((name) => name != 'backup.json')) {
        final file = entries[name]!;
        if (!referenced.contains(name)) {
          continue;
        }
        index++;
        final target = p.join(tempDir.path, '${index}_${p.basename(name)}');
        await File(target).writeAsBytes(file.content as List<int>);
        imageMap[name] = target;
      }

      final backup = jsonDecode(
        utf8.decode(backupFile.content as List<int>),
      ) as Map<String, dynamic>;
      _rewriteImagePaths(backup, imageMap);
      final parsed = await ImportService().parse(jsonEncode(backup));
      return PreparedBackup(
        parsed: parsed,
        tempDirectory: tempDir,
        extractedImagePaths: imageMap,
      );
    } catch (_) {
      await tempDir.delete(recursive: true);
      rethrow;
    }
  }

  Set<String> _collectImagePaths(ArchiveFile backupFile) {
    try {
      final decoded = jsonDecode(
        utf8.decode(backupFile.content as List<int>),
      ) as Map<String, dynamic>;
      final result = <String>{};
      void collect(String key, String field) {
        final rows = decoded[key];
        if (rows is! List) {
          return;
        }
        for (final row in rows) {
          if (row is Map && row[field] is String) {
            result.add(row[field] as String);
          }
        }
      }

      collect('scenes', 'image_path');
      collect('hotspots', 'customIconPath');
      collect('sceneParts', 'image_path');
      collect('structureBlocks', 'image_path');
      collect('cutouts', 'image_path');
      collect('roomObjects', 'image_path');
      collect('objectMemories', 'image_path');
      collect('surfaceLayers', 'image_path');
      final customPrefabs = decoded['customPrefabs'];
      if (customPrefabs is List) {
        for (final row in customPrefabs) {
          if (row is! Map) continue;
          final raw = row['blocks_json'];
          if (raw is! String || raw.isEmpty) continue;
          try {
            final blocks = jsonDecode(raw);
            if (blocks is! List) continue;
            for (final block in blocks) {
              if (block is Map && block['image_path'] is String) {
                result.add(block['image_path'] as String);
              }
            }
          } catch (_) {}
        }
      }
      return result;
    } catch (_) {
      throw const ImportException('backup.json inválido');
    }
  }

  void _rewriteImagePaths(
    Map<String, dynamic> backup,
    Map<String, String> imageMap,
  ) {
    void rewrite(String key, String field) {
      final rows = backup[key];
      if (rows is! List) {
        return;
      }
      for (final row in rows) {
        if (row is! Map) {
          continue;
        }
        final value = row[field];
        if (value is String && imageMap.containsKey(value)) {
          row[field] = imageMap[value];
        }
      }
    }

    rewrite('scenes', 'image_path');
    rewrite('hotspots', 'customIconPath');
    rewrite('sceneParts', 'image_path');
    rewrite('structureBlocks', 'image_path');
    rewrite('cutouts', 'image_path');
    rewrite('roomObjects', 'image_path');
    rewrite('objectMemories', 'image_path');
    rewrite('surfaceLayers', 'image_path');
    final customPrefabs = backup['customPrefabs'];
    if (customPrefabs is List) {
      for (final row in customPrefabs) {
        if (row is! Map) continue;
        final raw = row['blocks_json'];
        if (raw is! String || raw.isEmpty) continue;
        try {
          final decoded = jsonDecode(raw);
          if (decoded is! List) continue;
          var changed = false;
          for (final entry in decoded) {
            if (entry is! Map) continue;
            final value = entry['image_path'];
            if (value is String && imageMap.containsKey(value)) {
              entry['image_path'] = imageMap[value];
              changed = true;
            }
          }
          if (changed) row['blocks_json'] = jsonEncode(decoded);
        } catch (_) {}
      }
    }
  }

  String _safeArchiveName(String name) {
    final normalized = name.replaceAll('\\', '/');
    if (normalized.startsWith('/') || normalized.contains(':')) {
      throw ImportException('Caminho inválido no zip: $name');
    }
    final parts = normalized.split('/');
    if (parts.any((part) => part == '..' || part.isEmpty)) {
      throw ImportException('Caminho inseguro no zip: $name');
    }
    return normalized;
  }

  String _safeFileName(String name) {
    final safe = name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    return safe.isEmpty ? 'imagem' : safe;
  }

  bool _isAssetOrUri(String path) {
    return path.startsWith('assets/') ||
        path.startsWith('http://') ||
        path.startsWith('https://');
  }
}

class PreparedBackup {
  final ParsedBackup parsed;
  final Directory? tempDirectory;
  final Map<String, String> extractedImagePaths;

  const PreparedBackup({
    required this.parsed,
    this.tempDirectory,
    this.extractedImagePaths = const {},
  });

  Future<ImportResult> execute({Directory? mediaDirectory}) async {
    if (extractedImagePaths.isEmpty) {
      return ImportService().execute(parsed);
    }
    final directory =
        mediaDirectory ?? await getApplicationDocumentsDirectory();
    final finalPaths = <String, String>{};
    var index = 0;
    for (final entry in extractedImagePaths.entries) {
      index++;
      final ext = p.extension(entry.key);
      final target = p.join(
        directory.path,
        'backup_${DateTime.now().millisecondsSinceEpoch}_$index$ext',
      );
      await File(entry.value).copy(target);
      finalPaths[entry.value] = target;
    }
    _rewritePaths(finalPaths);
    return ImportService().execute(parsed);
  }

  void _rewritePaths(Map<String, String> replacements) {
    void rewrite(List<Map<String, dynamic>> rows, String field) {
      for (final row in rows) {
        final value = row[field];
        if (value is String && replacements.containsKey(value)) {
          row[field] = replacements[value];
        }
      }
    }

    rewrite(parsed.scenes, 'image_path');
    rewrite(parsed.hotspots, 'customIconPath');
    rewrite(parsed.sceneParts, 'image_path');
    rewrite(parsed.structureBlocks, 'image_path');
    rewrite(parsed.cutouts, 'image_path');
    rewrite(parsed.roomObjects, 'image_path');
    rewrite(parsed.objectMemories, 'image_path');
  }

  Future<void> dispose() async {
    if (tempDirectory != null) {
      try {
        await tempDirectory!.delete(recursive: true);
      } catch (_) {}
    }
  }
}
