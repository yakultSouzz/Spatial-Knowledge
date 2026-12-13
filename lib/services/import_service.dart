import 'dart:convert';
import 'dart:io';

import 'package:ske/database/database_helper.dart';

class ImportException implements Exception {
  final String message;
  const ImportException(this.message);

  @override
  String toString() => 'ImportException: $message';
}

class BackupPreview {
  final int backupVersion;
  final DateTime? exportedAt;
  final int sceneCount;
  final int hotspotCount;
  final int memoryCount;
  final int associationCount;
  final int scenePartCount;
  final int missingSceneImages;
  final int missingHotspotImages;
  final List<String> warnings;

  const BackupPreview({
    required this.backupVersion,
    required this.exportedAt,
    required this.sceneCount,
    required this.hotspotCount,
    required this.memoryCount,
    required this.associationCount,
    required this.scenePartCount,
    required this.missingSceneImages,
    required this.missingHotspotImages,
    required this.warnings,
  });
}

class ParsedBackup {
  final BackupPreview preview;
  final List<Map<String, dynamic>> scenes;
  final List<Map<String, dynamic>> hotspots;
  final List<Map<String, dynamic>> memories;
  final List<Map<String, dynamic>> associations;
  final List<Map<String, dynamic>> sceneParts;

  const ParsedBackup({
    required this.preview,
    required this.scenes,
    required this.hotspots,
    required this.memories,
    required this.associations,
    this.sceneParts = const [],
  });
}

class ImportResult {
  final int importedScenes;
  final int importedHotspots;
  final int importedMemories;
  final int importedAssociations;

  const ImportResult({
    required this.importedScenes,
    required this.importedHotspots,
    required this.importedMemories,
    required this.importedAssociations,
  });
}

class ImportService {
  static const String _placeholderSceneImage = 'assets/salar.jpg';

  static const Set<String> _sceneColumns = {
    'id',
    'name',
    'image_path',
    'created_at',
    'is360',
    'type',
    'width',
    'depth',
    'height',
    'vp_mode',
    'vp1_x',
    'vp1_y',
    'vp2_x',
    'vp2_y',
    'vp3_x',
    'vp3_y',
    'horizon_y',
    'floor_y',
  };

  static const Set<String> _hotspotColumns = {
    'id',
    'scene_id',
    'x_coord',
    'y_coord',
    'type',
    'label',
    'targetSceneId',
    'customIconPath',
    'scale',
    'rotation',
    'zIndex',
    'on_ground',
  };

  static const Set<String> _memoryColumns = {
    'id',
    'title',
    'content_markdown',
    'created_at',
    'updated_at',
  };

  static const Set<String> _associationColumns = {
    'hotspot_id',
    'memory_id',
    'relation_type',
  };

  static const Set<String> _scenePartColumns = {
    'id',
    'scene_id',
    'part_type',
    'x',
    'y',
    'z',
    'width',
    'height',
    'depth',
    'rotation',
    'color',
    'image_path',
    'memory_id',
    'target_scene_id',
    'z_order',
  };

  Future<ParsedBackup> parse(String jsonContent) async {
    dynamic decoded;
    try {
      decoded = jsonDecode(jsonContent);
    } on FormatException catch (e) {
      throw ImportException('JSON inválido: ${e.message}');
    }
    if (decoded is! Map<String, dynamic>) {
      throw const ImportException('Backup deve ser um objeto JSON');
    }
    final version = decoded['version'];
    if (version is! int) {
      throw const ImportException('Campo "version" ausente ou inválido');
    }
    if (version != 1 &&
        version != 2 &&
        version != 3 &&
        version != 4 &&
        version != 5) {
      throw ImportException('Versão de backup incompatível: $version');
    }

    final scenes = _readList(decoded, 'scenes', _sceneColumns);
    _validateSceneGuideTypes(scenes);
    final hotspots = _readList(decoded, 'hotspots', _hotspotColumns);
    _validateHotspotOnGround(hotspots);
    final memories = _readList(decoded, 'memories', _memoryColumns);
    final associations = _readList(
      decoded,
      'associations',
      _associationColumns,
    );
    final rawSceneParts = decoded['sceneParts'];
    final sceneParts = rawSceneParts is List
        ? _readList(decoded, 'sceneParts', _scenePartColumns)
        : <Map<String, dynamic>>[];

    _validatePkUniqueness(scenes, 'id', 'scenes');
    _validatePkUniqueness(hotspots, 'id', 'hotspots');
    _validatePkUniqueness(memories, 'id', 'memories');

    final sceneIds = scenes.map((r) => r['id'] as int).toSet();
    final hotspotIds = hotspots.map((r) => r['id'] as int).toSet();
    final memoryIds = memories.map((r) => r['id'] as int).toSet();

    for (final h in hotspots) {
      final sid = h['scene_id'];
      if (sid is! int || !sceneIds.contains(sid)) {
        throw ImportException(
          'Hotspot id=${h['id']} referencia scene_id inválido: $sid',
        );
      }
      final tid = h['targetSceneId'];
      if (tid != null && (tid is! int || !sceneIds.contains(tid))) {
        throw ImportException(
          'Hotspot id=${h['id']} referencia targetSceneId inexistente: $tid',
        );
      }
    }
    for (final a in associations) {
      final hid = a['hotspot_id'];
      final mid = a['memory_id'];
      if (hid is! int || !hotspotIds.contains(hid)) {
        throw ImportException(
          'Association referencia hotspot_id inexistente: $hid',
        );
      }
      if (mid is! int || !memoryIds.contains(mid)) {
        throw ImportException(
          'Association referencia memory_id inexistente: $mid',
        );
      }
    }

    var missingScenePartTargets = 0;
    for (final p in sceneParts) {
      final sid = p['scene_id'];
      if (sid is! int || !sceneIds.contains(sid)) {
        throw ImportException(
          'ScenePart id=${p['id']} referencia scene_id inválido: $sid',
        );
      }
      final mid = p['memory_id'];
      if (mid != null && (mid is! int || !memoryIds.contains(mid))) {
        throw ImportException(
          'ScenePart id=${p['id']} referencia memory_id inexistente: $mid',
        );
      }
      final tid = p['target_scene_id'];
      if (tid != null) {
        if (tid is! int) {
          throw ImportException(
            'ScenePart id=${p['id']} tem target_scene_id inválido: $tid',
          );
        }
        if (!sceneIds.contains(tid)) {
          p['target_scene_id'] = null;
          missingScenePartTargets++;
        }
      }
    }
    _validatePkUniqueness(sceneParts, 'id', 'scene_parts');

    var missingSceneImages = 0;
    var missingHotspotImages = 0;
    final warnings = <String>[];

    final preparedScenes = scenes.map((row) {
      if (row['type'] == 'environment') {
        return row;
      }
      final path = (row['image_path'] as String?) ?? '';
      if (!_isAssetOrUri(path) && !File(path).existsSync()) {
        missingSceneImages++;
        return <String, dynamic>{...row, 'image_path': _placeholderSceneImage};
      }
      return row;
    }).toList();

    final preparedHotspots = hotspots.map((row) {
      final path = row['customIconPath'] as String?;
      if (path != null &&
          path.isNotEmpty &&
          !_isAssetOrUri(path) &&
          !File(path).existsSync()) {
        missingHotspotImages++;
        return <String, dynamic>{...row, 'customIconPath': null};
      }
      return row;
    }).toList();

    if (missingSceneImages > 0) {
      warnings.add(
        '$missingSceneImages imagem(ns) de cena ausente(s) — usando placeholder.',
      );
    }
    if (missingHotspotImages > 0) {
      warnings.add(
        '$missingHotspotImages ícone(s) de objeto ausente(s) — usando placeholder.',
      );
    }
    if (missingScenePartTargets > 0) {
      warnings.add(
        '$missingScenePartTargets portal(is) de face com destino ausente — '
        'destino limpo.',
      );
    }

    DateTime? exportedAt;
    final rawExp = decoded['exportedAt'];
    if (rawExp is String) {
      try {
        exportedAt = DateTime.parse(rawExp);
      } catch (_) {
        // campo opcional — ignora se inválido
      }
    }

    return ParsedBackup(
      preview: BackupPreview(
        backupVersion: version,
        exportedAt: exportedAt,
        sceneCount: scenes.length,
        hotspotCount: hotspots.length,
        memoryCount: memories.length,
        associationCount: associations.length,
        scenePartCount: sceneParts.length,
        missingSceneImages: missingSceneImages,
        missingHotspotImages: missingHotspotImages,
        warnings: warnings,
      ),
      scenes: preparedScenes,
      hotspots: preparedHotspots,
      memories: memories,
      associations: associations,
      sceneParts: sceneParts,
    );
  }

  Future<ImportResult> execute(ParsedBackup backup) async {
    await DatabaseHelper.instance.replaceAllData(
      scenes: backup.scenes,
      hotspots: backup.hotspots,
      memories: backup.memories,
      associations: backup.associations,
      sceneParts: backup.sceneParts,
    );
    return ImportResult(
      importedScenes: backup.scenes.length,
      importedHotspots: backup.hotspots.length,
      importedMemories: backup.memories.length,
      importedAssociations: backup.associations.length,
    );
  }

  List<Map<String, dynamic>> _readList(
    Map<String, dynamic> root,
    String key,
    Set<String> allowedColumns,
  ) {
    final value = root[key];
    if (value is! List) {
      throw ImportException('Campo "$key" ausente ou não é uma lista');
    }
    final result = <Map<String, dynamic>>[];
    for (var i = 0; i < value.length; i++) {
      final row = value[i];
      if (row is! Map) {
        throw ImportException('$key[$i] não é um objeto');
      }
      final map = Map<String, dynamic>.from(row);
      for (final col in map.keys) {
        if (!allowedColumns.contains(col)) {
          throw ImportException('$key[$i] tem coluna desconhecida: $col');
        }
      }
      result.add(map);
    }
    return result;
  }

  static const Set<String> _guideNumberColumns = {
    'vp1_x',
    'vp1_y',
    'vp2_x',
    'vp2_y',
    'vp3_x',
    'vp3_y',
    'horizon_y',
    'floor_y',
  };

  void _validateSceneGuideTypes(List<Map<String, dynamic>> scenes) {
    for (var i = 0; i < scenes.length; i++) {
      final row = scenes[i];
      final mode = row['vp_mode'];
      if (mode != null && mode is! int) {
        throw ImportException(
          'scenes[$i].vp_mode deve ser inteiro ou nulo: $mode',
        );
      }
      for (final column in _guideNumberColumns) {
        final value = row[column];
        if (value != null && value is! num) {
          throw ImportException(
            'scenes[$i].$column deve ser número ou nulo: $value',
          );
        }
      }
    }
  }

  void _validateHotspotOnGround(List<Map<String, dynamic>> hotspots) {
    for (var i = 0; i < hotspots.length; i++) {
      final row = hotspots[i];
      final value = row['on_ground'];
      if (value == null) {
        row['on_ground'] = 0;
        continue;
      }
      if (value is! int || (value != 0 && value != 1)) {
        throw ImportException(
          'hotspots[$i].on_ground deve ser inteiro 0/1 ou nulo: $value',
        );
      }
    }
  }

  void _validatePkUniqueness(
    List<Map<String, dynamic>> rows,
    String pkColumn,
    String table,
  ) {
    final seen = <int>{};
    for (final r in rows) {
      final id = r[pkColumn];
      if (id is! int) {
        throw ImportException('$table com PK inválido: $id');
      }
      if (!seen.add(id)) {
        throw ImportException('$table tem PK duplicada: $id');
      }
    }
  }

  bool _isAssetOrUri(String path) {
    return path.startsWith('assets/') ||
        path.startsWith('http://') ||
        path.startsWith('https://');
  }
}
