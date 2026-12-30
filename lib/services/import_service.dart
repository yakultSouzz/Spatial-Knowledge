import 'dart:convert';
import 'dart:io';

import 'package:ske/database/database_helper.dart';
import 'package:ske/models/custom_prefab.dart';
import 'package:ske/models/image_uv_adjustment.dart';
import 'package:ske/models/surface_layer.dart';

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
  final int structureCount;
  final int structureBlockCount;
  final int cutoutCount;
  final int roomObjectCount;
  final int objectMemoryCount;
  final int missingSceneImages;
  final int missingHotspotImages;
  final int worldCount;
  final int folderCount;
  final int noteCount;
  final int routeCount;
  final int routeStopCount;
  final int customPrefabCount;
  final int surfaceLayerCount;
  final List<String> warnings;

  const BackupPreview({
    required this.backupVersion,
    required this.exportedAt,
    required this.sceneCount,
    required this.hotspotCount,
    required this.memoryCount,
    required this.associationCount,
    required this.scenePartCount,
    this.structureCount = 0,
    this.structureBlockCount = 0,
    this.cutoutCount = 0,
    this.roomObjectCount = 0,
    this.objectMemoryCount = 0,
    required this.missingSceneImages,
    required this.missingHotspotImages,
    this.worldCount = 0,
    this.folderCount = 0,
    this.noteCount = 0,
    this.routeCount = 0,
    this.routeStopCount = 0,
    this.customPrefabCount = 0,
    this.surfaceLayerCount = 0,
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
  final List<Map<String, dynamic>> structures;
  final List<Map<String, dynamic>> structureBlocks;
  final List<Map<String, dynamic>> cutouts;
  final List<Map<String, dynamic>> roomObjects;
  final List<Map<String, dynamic>> objectMemories;
  final List<Map<String, dynamic>> worlds;
  final List<Map<String, dynamic>> folders;
  final List<Map<String, dynamic>> notes;
  final List<Map<String, dynamic>> routes;
  final List<Map<String, dynamic>> routeStops;
  final List<Map<String, dynamic>> customPrefabs;
  final List<Map<String, dynamic>> surfaceLayers;

  const ParsedBackup({
    required this.preview,
    required this.scenes,
    required this.hotspots,
    required this.memories,
    required this.associations,
    this.sceneParts = const [],
    this.structures = const [],
    this.structureBlocks = const [],
    this.cutouts = const [],
    this.roomObjects = const [],
    this.objectMemories = const [],
    this.worlds = const [],
    this.folders = const [],
    this.notes = const [],
    this.routes = const [],
    this.routeStops = const [],
    this.customPrefabs = const [],
    this.surfaceLayers = const [],
  });
}

class ImportResult {
  final int importedScenes;
  final int importedHotspots;
  final int importedMemories;
  final int importedAssociations;
  final int importedNotes;
  final int importedRoutes;
  final int importedRouteStops;

  const ImportResult({
    required this.importedScenes,
    required this.importedHotspots,
    required this.importedMemories,
    required this.importedAssociations,
    this.importedNotes = 0,
    this.importedRoutes = 0,
    this.importedRouteStops = 0,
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
    'world_id',
    'folder_id',
    'favorite',
    'last_opened_at',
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
    'offset_x',
    'offset_y',
    'scale',
    'rotation_deg',
    'fit_mode',
  };

  static const Set<String> _structureColumns = {
    'id',
    'name',
    'kind',
    'created_at',
    'updated_at',
    'world_id',
    'folder_id',
    'favorite',
    'last_opened_at',
  };

  static const Set<String> _worldColumns = {
    'id',
    'name',
    'created_at',
    'updated_at',
  };

  static const Set<String> _folderColumns = {
    'id',
    'world_id',
    'parent_id',
    'name',
    'sort_order',
    'created_at',
    'updated_at',
  };

  static const Set<String> _structureBlockColumns = {
    'id',
    'structure_id',
    'scene_id',
    'shape',
    'label',
    'pos_x',
    'pos_y',
    'pos_z',
    'rot_y',
    'size_w',
    'size_d',
    'size_h',
    'sort_order',
    'image_path',
    'color',
    'door_face',
    'link_kind',
    'linked_structure_id',
    'offset_x',
    'offset_y',
    'scale',
    'rotation_deg',
    'fit_mode',
  };

  static const Set<String> _customPrefabColumns = {
    'id',
    'name',
    'category',
    'blocks_json',
    'created_at',
    'updated_at',
  };

  static const Set<String> _surfaceLayerColumns = {
    'id',
    'target_type',
    'target_id',
    'image_path',
    'z_order',
    'offset_x',
    'offset_y',
    'scale',
    'rotation_deg',
    'opacity',
    'visible',
    'crop_rect_json',
    'created_at',
  };

  static const Set<String> _cutoutColumns = {
    'id',
    'name',
    'image_path',
    'category',
    'aspect',
    'created_at',
  };

  static const Set<String> _roomObjectColumns = {
    'id',
    'environment_id',
    'cutout_id',
    'image_path',
    'x',
    'z',
    'y',
    'height_m',
    'rotation_y_deg',
    'layer',
    'label',
    'billboard',
    'created_at',
  };

  static const Set<String> _objectMemoryColumns = {
    'id',
    'room_object_id',
    'title',
    'body',
    'tags',
    'image_path',
    'locus_number',
    'recall_ok',
    'recall_miss',
    'last_reviewed_at',
    'created_at',
    'updated_at',
  };

  static const Set<String> _cutoutCategories = {
    'surface',
    'architecture',
    'prop',
  };

  static const Set<String> _structureDoorFaces = {
    'north',
    'east',
    'south',
    'west',
  };

  static const Set<String> _structureBlockShapes = {
    'box',
    'cylinder',
    'cone',
    'sphere',
    'plane',
  };

  static const Set<String> _structureBlockLinkKinds = {
    'structure',
    'planet',
    'portal',
  };

  static const Set<String> _structureKinds = {
    'building',
    'city',
    'planet',
    'other',
  };

  static const Set<String> _noteColumns = {
    'id',
    'world_id',
    'folder_id',
    'title',
    'body',
    'tags',
    'favorite',
    'created_at',
    'updated_at',
  };

  static const Set<String> _routeColumns = {
    'id',
    'world_id',
    'name',
    'created_at',
    'updated_at',
  };

  static const Set<String> _routeStopColumns = {
    'id',
    'route_id',
    'position',
    'target_type',
    'target_id',
    'label',
    'created_at',
    'updated_at',
  };

  static const Set<String> _routeStopTargetTypes = {
    'scene',
    'structure',
    'object_memory',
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
    if (version < 1 || version > 16) {
      throw ImportException('Versão de backup incompatível: $version');
    }

    final worlds = version >= 12
        ? _readOptionalList(decoded, 'worlds', _worldColumns)
        : <Map<String, dynamic>>[];
    final folders = version >= 12
        ? _readOptionalList(decoded, 'folders', _folderColumns)
        : <Map<String, dynamic>>[];
    _validateWorlds(worlds);
    _validateFolders(folders);
    final rawNotes = version >= 13
        ? _readOptionalList(decoded, 'notes', _noteColumns)
        : <Map<String, dynamic>>[];
    final rawRoutes = version >= 13
        ? _readOptionalList(decoded, 'routes', _routeColumns)
        : <Map<String, dynamic>>[];
    final rawRouteStops = version >= 13
        ? _readOptionalList(decoded, 'routeStops', _routeStopColumns)
        : <Map<String, dynamic>>[];
    final rawCustomPrefabs = version >= 15
        ? _readOptionalList(decoded, 'customPrefabs', _customPrefabColumns)
        : <Map<String, dynamic>>[];
    final rawSurfaceLayers = version >= 16
        ? _readOptionalList(decoded, 'surfaceLayers', _surfaceLayerColumns)
        : <Map<String, dynamic>>[];

    final rawScenes = _readList(decoded, 'scenes', _sceneColumns);
    _validateSceneGuideTypes(rawScenes);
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
    final rawStructures = _readOptionalList(
      decoded,
      'structures',
      _structureColumns,
    );
    final structureBlocks = _readOptionalList(
      decoded,
      'structureBlocks',
      _structureBlockColumns,
    );
    final organization = _prepareOrganization(worlds: worlds, folders: folders);
    final versionIsLegacy = version < 12;
    var invalidItemWorlds = 0;
    var invalidItemFolders = 0;
    final preparedOrganizationScenes = _normalizeOrganizationRows(
      rawScenes,
      label: 'scenes',
      legacy: versionIsLegacy,
      defaultWorldId: organization.defaultWorldId,
      worldIds: organization.worldIds,
      foldersById: organization.foldersById,
      onInvalidWorld: () => invalidItemWorlds++,
      onInvalidFolder: () => invalidItemFolders++,
    );
    final preparedOrganizationStructures = _normalizeOrganizationRows(
      rawStructures,
      label: 'structures',
      legacy: versionIsLegacy,
      defaultWorldId: organization.defaultWorldId,
      worldIds: organization.worldIds,
      foldersById: organization.foldersById,
      onInvalidWorld: () => invalidItemWorlds++,
      onInvalidFolder: () => invalidItemFolders++,
    );
    final scenes = preparedOrganizationScenes;
    final structures = preparedOrganizationStructures;
    _validateStructures(structures);
    _validateStructureBlocks(structureBlocks);
    final cutouts = _readOptionalList(decoded, 'cutouts', _cutoutColumns);
    final roomObjects = _readOptionalList(
      decoded,
      'roomObjects',
      _roomObjectColumns,
    );
    _validateCutouts(cutouts);
    _validateRoomObjects(roomObjects);
    final objectMemories = _readOptionalList(
      decoded,
      'objectMemories',
      _objectMemoryColumns,
    );
    _validateObjectMemories(objectMemories);
    final customPrefabData = _prepareCustomPrefabs(
      rawCustomPrefabs,
      sceneIds: scenes.map((row) => row['id'] as int).toSet(),
    );
    final customPrefabs = customPrefabData.prefabs;

    _validatePkUniqueness(scenes, 'id', 'scenes');
    _validatePkUniqueness(hotspots, 'id', 'hotspots');
    _validatePkUniqueness(memories, 'id', 'memories');
    _validatePkUniqueness(structures, 'id', 'structures');
    _validatePkUniqueness(structureBlocks, 'id', 'structure_blocks');
    _validatePkUniqueness(cutouts, 'id', 'cutouts');
    _validatePkUniqueness(roomObjects, 'id', 'room_objects');
    _validatePkUniqueness(objectMemories, 'id', 'object_memories');
    final surfaceLayerData = _prepareSurfaceLayers(
      rawSurfaceLayers,
      scenePartIds: sceneParts.map((row) => row['id'] as int).toSet(),
      structureBlockIds: structureBlocks.map((row) => row['id'] as int).toSet(),
    );
    final surfaceLayers = surfaceLayerData.layers;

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
    var invalidScenePartImageAdjustments = 0;
    for (var i = 0; i < sceneParts.length; i++) {
      _normalizeImageAdjustment(
        sceneParts[i],
        label: 'sceneParts',
        index: i,
        onSanitized: () => invalidScenePartImageAdjustments++,
      );
    }

    final structureIds = structures.map((r) => r['id'] as int).toSet();
    var missingBlockScenes = 0;
    var unknownShapes = 0;
    var missingBlockImages = 0;
    var invalidBlockDoors = 0;
    var invalidBlockLinks = 0;
    var invalidBlockImageAdjustments = 0;
    for (var i = 0; i < structureBlocks.length; i++) {
      final block = structureBlocks[i];
      _normalizeImageAdjustment(
        block,
        label: 'structureBlocks',
        index: i,
        onSanitized: () => invalidBlockImageAdjustments++,
      );
      final structureId = block['structure_id'];
      if (structureId is! int || !structureIds.contains(structureId)) {
        throw ImportException(
          'StructureBlock id=${block['id']} referencia structure_id inválido: '
          '$structureId',
        );
      }
      final sceneId = block['scene_id'];
      if (sceneId != null) {
        if (sceneId is! int) {
          throw ImportException(
            'StructureBlock id=${block['id']} tem scene_id inválido: $sceneId',
          );
        }
        if (!sceneIds.contains(sceneId)) {
          block['scene_id'] = null;
          missingBlockScenes++;
        }
      }
      final shape = block['shape'];
      if (shape == null) {
        block['shape'] = 'box';
      } else if (shape is! String) {
        throw ImportException(
          'StructureBlock id=${block['id']} tem shape inválido: $shape',
        );
      } else if (shape != 'box' && !_structureBlockShapes.contains(shape)) {
        block['shape'] = 'box';
        unknownShapes++;
      }
      final imagePath = block['image_path'];
      if (imagePath is String && imagePath.isNotEmpty) {
        final path = imagePath.replaceAll('\\', '/');
        if (path.split('/').any((part) => part == '..') ||
            !_isAssetOrUri(imagePath) && !File(imagePath).existsSync()) {
          block['image_path'] = null;
          missingBlockImages++;
        }
      }
      if (!block.containsKey('door_face')) {
        block['door_face'] = null;
      } else {
        final doorFace = block['door_face'];
        if (doorFace != null &&
            (doorFace is! String || !_structureDoorFaces.contains(doorFace))) {
          block['door_face'] = null;
          invalidBlockDoors++;
        }
      }
      if (!block.containsKey('link_kind')) {
        block['link_kind'] = null;
      }
      if (!block.containsKey('linked_structure_id')) {
        block['linked_structure_id'] = null;
      }
      final linkKind = block['link_kind'];
      final linkedId = block['linked_structure_id'];
      if (linkKind != null || linkedId != null) {
        final validKind =
            linkKind is String && _structureBlockLinkKinds.contains(linkKind);
        final validTarget = linkedId is int && structureIds.contains(linkedId);
        if (!validKind || !validTarget) {
          block['link_kind'] = null;
          block['linked_structure_id'] = null;
          invalidBlockLinks++;
        }
      }
    }

    final roomObjectIds = roomObjects.map((r) => r['id'] as int).toSet();
    for (final object in roomObjects) {
      final environmentId = object['environment_id'];
      if (environmentId is! int || !sceneIds.contains(environmentId)) {
        throw ImportException(
          'RoomObject id=${object['id']} referencia environment_id inválido: '
          '$environmentId',
        );
      }
    }
    for (final memory in objectMemories) {
      final objectId = memory['room_object_id'];
      if (objectId is! int || !roomObjectIds.contains(objectId)) {
        throw ImportException(
          'ObjectMemory id=${memory['id']} referencia room_object_id inválido: '
          '$objectId',
        );
      }
    }

    final noteRouteData = _prepareNotesRoutes(
      rawNotes: rawNotes,
      rawRoutes: rawRoutes,
      rawRouteStops: rawRouteStops,
      organization: organization,
      sceneIds: sceneIds,
      structureIds: structureIds,
      objectMemoryIds: objectMemories.map((r) => r['id'] as int).toSet(),
    );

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
    if (missingBlockScenes > 0) {
      warnings.add(
        '$missingBlockScenes bloco(s) com ambiente ausente — vínculo limpo.',
      );
    }
    if (unknownShapes > 0) {
      warnings.add(
        '$unknownShapes bloco(s) com forma desconhecida — usando caixa.',
      );
    }
    if (missingBlockImages > 0) {
      warnings.add(
        '$missingBlockImages imagem(ns) de forma ausente(s) — campo limpo.',
      );
    }
    if (invalidBlockDoors > 0) {
      warnings.add(
        '$invalidBlockDoors bloco(s) com porta inválida — campo limpo.',
      );
    }
    if (invalidBlockLinks > 0) {
      warnings.add(
        '$invalidBlockLinks vínculo(s) de bloco inválido(s) — vínculo limpo.',
      );
    }
    if (invalidScenePartImageAdjustments > 0) {
      warnings.add(
        '$invalidScenePartImageAdjustments ajuste(s) de imagem de face '
        'inválido(s) — usando padrão.',
      );
    }
    if (invalidBlockImageAdjustments > 0) {
      warnings.add(
        '$invalidBlockImageAdjustments ajuste(s) de imagem de bloco '
        'inválido(s) — usando padrão.',
      );
    }
    if (customPrefabData.dropped > 0) {
      warnings.add(
        '${customPrefabData.dropped} prefab(s) customizado(s) inválido(s) — '
        'ignorado(s).',
      );
    }
    if (customPrefabData.invalidCategories > 0) {
      warnings.add(
        '${customPrefabData.invalidCategories} categoria(s) de prefab '
        'inválida(s) — usando médio.',
      );
    }
    if (customPrefabData.invalidBlocks > 0) {
      warnings.add(
        '${customPrefabData.invalidBlocks} bloco(s) de prefab customizado '
        'inválido(s) — ajustado(s).',
      );
    }
    if (customPrefabData.missingImages > 0) {
      warnings.add(
        '${customPrefabData.missingImages} imagem(ns) de prefab customizado '
        'ausente(s) — campo limpo.',
      );
    }
    if (customPrefabData.invalidAdjustments > 0) {
      warnings.add(
        '${customPrefabData.invalidAdjustments} ajuste(s) de imagem de prefab '
        'customizado inválido(s) — usando padrão.',
      );
    }
    if (surfaceLayerData.dropped > 0) {
      warnings.add(
        '${surfaceLayerData.dropped} camada(s) inválida(s) — ignorada(s).',
      );
    }
    if (surfaceLayerData.missingImages > 0) {
      warnings.add(
        '${surfaceLayerData.missingImages} imagem(ns) de camada ausente(s) — '
        'camada ignorada.',
      );
    }
    if (surfaceLayerData.invalidAdjustments > 0) {
      warnings.add(
        '${surfaceLayerData.invalidAdjustments} ajuste(s) de camada inválido(s) '
        '— usando padrão.',
      );
    }
    if (organization.invalidWorldFolders > 0) {
      warnings.add(
        '${organization.invalidWorldFolders} pasta(s) com mundo inexistente — '
        'ignorada(s).',
      );
    }
    if (organization.orphanFolderParents > 0) {
      warnings.add(
        '${organization.orphanFolderParents} pasta(s) com pai inválido — '
        'movida(s) para a raiz do mundo.',
      );
    }
    if (organization.folderCycles > 0) {
      warnings.add(
        '${organization.folderCycles} ciclo(s) de pastas — vínculo quebrado.',
      );
    }
    if (invalidItemWorlds > 0) {
      warnings.add(
        '$invalidItemWorlds item(ns) com mundo inválido — usando o mundo padrão.',
      );
    }
    if (invalidItemFolders > 0) {
      warnings.add(
        '$invalidItemFolders item(ns) com pasta inválida — movido(s) para a raiz.',
      );
    }
    if (noteRouteData.invalidNoteWorlds > 0) {
      warnings.add(
        '${noteRouteData.invalidNoteWorlds} nota(s) com mundo inválido — '
        'usando o mundo padrão.',
      );
    }
    if (noteRouteData.invalidNoteFolders > 0) {
      warnings.add(
        '${noteRouteData.invalidNoteFolders} nota(s) com pasta inválida — '
        'movida(s) para a raiz.',
      );
    }
    if (noteRouteData.invalidRouteWorlds > 0) {
      warnings.add(
        '${noteRouteData.invalidRouteWorlds} percurso(s) com mundo inválido — '
        'usando o mundo padrão.',
      );
    }
    if (noteRouteData.orphanRouteStops > 0) {
      warnings.add(
        '${noteRouteData.orphanRouteStops} parada(s) de percurso órfã(s) — '
        'removida(s).',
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
        structureCount: structures.length,
        structureBlockCount: structureBlocks.length,
        cutoutCount: cutouts.length,
        roomObjectCount: roomObjects.length,
        objectMemoryCount: objectMemories.length,
        missingSceneImages: missingSceneImages,
        missingHotspotImages: missingHotspotImages,
        worldCount: organization.worlds.length,
        folderCount: organization.folders.length,
        noteCount: noteRouteData.notes.length,
        routeCount: noteRouteData.routes.length,
        routeStopCount: noteRouteData.routeStops.length,
        customPrefabCount: customPrefabData.prefabs.length,
        surfaceLayerCount: surfaceLayers.length,
        warnings: warnings,
      ),
      scenes: preparedScenes,
      hotspots: preparedHotspots,
      memories: memories,
      associations: associations,
      sceneParts: sceneParts,
      structures: structures,
      structureBlocks: structureBlocks,
      cutouts: cutouts,
      roomObjects: roomObjects,
      objectMemories: objectMemories,
      worlds: organization.worlds,
      folders: organization.folders,
      notes: noteRouteData.notes,
      routes: noteRouteData.routes,
      routeStops: noteRouteData.routeStops,
      customPrefabs: customPrefabs,
      surfaceLayers: surfaceLayers,
    );
  }

  _SurfaceLayerData _prepareSurfaceLayers(
    List<Map<String, dynamic>> raw, {
    required Set<int> scenePartIds,
    required Set<int> structureBlockIds,
  }) {
    final layers = <Map<String, dynamic>>[];
    final seenIds = <int>{};
    var dropped = 0;
    var missingImages = 0;
    var invalidAdjustments = 0;
    final now = DateTime.now().toIso8601String();
    for (var i = 0; i < raw.length; i++) {
      final row = Map<String, dynamic>.from(raw[i]);
      final targetType = row['target_type'];
      final targetId = row['target_id'];
      final validType =
          targetType is String && surfaceLayerTargetTypes.contains(targetType);
      final validTarget =
          targetId is int &&
          (validType
              ? (targetType == 'scene_part'
                    ? scenePartIds.contains(targetId)
                    : structureBlockIds.contains(targetId))
              : false);
      if (!validType || !validTarget) {
        dropped++;
        continue;
      }
      final id = row['id'];
      if (id != null) {
        if (id is! int || !seenIds.add(id)) {
          dropped++;
          continue;
        }
      }
      final rawPath = row['image_path'];
      if (rawPath is! String || rawPath.trim().isEmpty) {
        missingImages++;
        dropped++;
        continue;
      }
      final imagePath = rawPath.trim();
      if (imagePath.split('/').any((part) => part == '..') ||
          (!_isAssetOrUri(imagePath) && !File(imagePath).existsSync())) {
        missingImages++;
        dropped++;
        continue;
      }
      row['image_path'] = imagePath;
      _normalizeImageAdjustment(
        row,
        label: 'surfaceLayers',
        index: i,
        onSanitized: () => invalidAdjustments++,
      );
      row.remove('fit_mode');
      final rawOpacity = row['opacity'];
      if (rawOpacity == null) {
        row['opacity'] = 1.0;
      } else if (rawOpacity is! num || !rawOpacity.toDouble().isFinite) {
        invalidAdjustments++;
        row['opacity'] = 1.0;
      } else {
        final clamped = rawOpacity.toDouble().clamp(0.0, 1.0).toDouble();
        if (clamped != rawOpacity.toDouble()) {
          invalidAdjustments++;
        }
        row['opacity'] = clamped;
      }
      final rawVisible = row['visible'];
      if (rawVisible == null) {
        row['visible'] = 1;
      } else if (rawVisible is bool) {
        row['visible'] = rawVisible ? 1 : 0;
      } else if (rawVisible is int && (rawVisible == 0 || rawVisible == 1)) {
        row['visible'] = rawVisible;
      } else {
        row['visible'] = 1;
        invalidAdjustments++;
      }
      final rawOrder = row['z_order'];
      if (rawOrder == null) {
        row['z_order'] = 0;
      } else if (rawOrder is! int) {
        row['z_order'] = 0;
        invalidAdjustments++;
      }
      final crop = row['crop_rect_json'];
      if (crop != null) {
        var validCrop = false;
        if (crop is String && crop.isNotEmpty) {
          try {
            final decoded = jsonDecode(crop);
            if (decoded is List && decoded.length == 4) {
              final values = decoded.whereType<num>().toList();
              validCrop =
                  values.length == 4 &&
                  values.every((v) => v.toDouble().isFinite) &&
                  values[0] >= 0 &&
                  values[1] >= 0 &&
                  values[2] <= 1 &&
                  values[3] <= 1 &&
                  values[2] > values[0] &&
                  values[3] > values[1];
            }
          } catch (_) {}
        }
        if (!validCrop) {
          row['crop_rect_json'] = null;
          invalidAdjustments++;
        }
      }
      final created = row['created_at'];
      if (created is! String || DateTime.tryParse(created) == null) {
        row['created_at'] = now;
        invalidAdjustments++;
      }
      if (!row.containsKey('offset_x')) row['offset_x'] = 0.0;
      if (!row.containsKey('offset_y')) row['offset_y'] = 0.0;
      if (!row.containsKey('scale')) row['scale'] = 1.0;
      if (!row.containsKey('rotation_deg')) row['rotation_deg'] = 0.0;
      if (!row.containsKey('z_order')) row['z_order'] = 0;
      if (!row.containsKey('visible')) row['visible'] = 1;
      if (!row.containsKey('opacity')) row['opacity'] = 1.0;
      if (!row.containsKey('crop_rect_json')) row['crop_rect_json'] = null;
      if (!row.containsKey('created_at')) row['created_at'] = now;
      if (!row.containsKey('id')) row['id'] = null;
      layers.add(row);
    }
    return _SurfaceLayerData(
      layers: layers,
      dropped: dropped,
      missingImages: missingImages,
      invalidAdjustments: invalidAdjustments,
    );
  }

  _NoteRouteData _prepareNotesRoutes({
    required List<Map<String, dynamic>> rawNotes,
    required List<Map<String, dynamic>> rawRoutes,
    required List<Map<String, dynamic>> rawRouteStops,
    required _OrganizationData organization,
    required Set<int> sceneIds,
    required Set<int> structureIds,
    required Set<int> objectMemoryIds,
  }) {
    final notes = <Map<String, dynamic>>[];
    var invalidNoteWorlds = 0;
    var invalidNoteFolders = 0;
    for (var i = 0; i < rawNotes.length; i++) {
      final row = Map<String, dynamic>.from(rawNotes[i]);
      final id = row['id'];
      if (id is! int) {
        throw ImportException('notes[$i].id inválido: $id');
      }
      final title = row['title'];
      if (title is! String || title.trim().isEmpty) {
        throw ImportException('notes[$i].title inválido: $title');
      }
      final body = row['body'];
      if (body == null) {
        row['body'] = '';
      } else if (body is! String) {
        throw ImportException('notes[$i].body inválido: $body');
      }
      final tags = row['tags'];
      if (tags == null) {
        row['tags'] = '';
      } else if (tags is! String) {
        throw ImportException('notes[$i].tags inválido: $tags');
      }
      final favorite = row['favorite'];
      if (favorite == null) {
        row['favorite'] = 0;
      } else if (favorite is! int || (favorite != 0 && favorite != 1)) {
        throw ImportException('notes[$i].favorite deve ser 0 ou 1: $favorite');
      }
      if (row['created_at'] is! String ||
          DateTime.tryParse(row['created_at'] as String) == null ||
          row['updated_at'] is! String ||
          DateTime.tryParse(row['updated_at'] as String) == null) {
        throw ImportException('notes[$i] tem datas inválidas');
      }
      final worldValue = row['world_id'];
      if (worldValue == null) {
        row['world_id'] = organization.defaultWorldId;
      } else if (worldValue is! int ||
          !organization.worldIds.contains(worldValue)) {
        row['world_id'] = organization.defaultWorldId;
        invalidNoteWorlds++;
      }
      final worldId = row['world_id'] as int;
      final folderValue = row['folder_id'];
      if (folderValue == null) {
        row['folder_id'] = null;
      } else if (folderValue is! int ||
          !organization.foldersById.containsKey(folderValue) ||
          organization.foldersById[folderValue]!['world_id'] != worldId) {
        row['folder_id'] = null;
        invalidNoteFolders++;
      }
      notes.add(row);
    }
    _validatePkUniqueness(notes, 'id', 'notes');

    final routes = <Map<String, dynamic>>[];
    var invalidRouteWorlds = 0;
    for (var i = 0; i < rawRoutes.length; i++) {
      final row = Map<String, dynamic>.from(rawRoutes[i]);
      final id = row['id'];
      if (id is! int) {
        throw ImportException('routes[$i].id inválido: $id');
      }
      final name = row['name'];
      if (name is! String || name.trim().isEmpty) {
        throw ImportException('routes[$i].name inválido: $name');
      }
      if (row['created_at'] is! String ||
          DateTime.tryParse(row['created_at'] as String) == null ||
          row['updated_at'] is! String ||
          DateTime.tryParse(row['updated_at'] as String) == null) {
        throw ImportException('routes[$i] tem datas inválidas');
      }
      final worldValue = row['world_id'];
      if (worldValue == null) {
        row['world_id'] = organization.defaultWorldId;
      } else if (worldValue is! int ||
          !organization.worldIds.contains(worldValue)) {
        row['world_id'] = organization.defaultWorldId;
        invalidRouteWorlds++;
      }
      routes.add(row);
    }
    _validatePkUniqueness(routes, 'id', 'routes');
    final routeIds = routes.map((r) => r['id'] as int).toSet();

    final seenPositions = <String>{};
    for (var i = 0; i < rawRouteStops.length; i++) {
      final row = rawRouteStops[i];
      final id = row['id'];
      if (id is! int) {
        throw ImportException('routeStops[$i].id inválido: $id');
      }
      final routeId = row['route_id'];
      if (routeId is! int) {
        throw ImportException('routeStops[$i].route_id inválido: $routeId');
      }
      final position = row['position'];
      if (position is! int || position < 0) {
        throw ImportException('routeStops[$i].position inválido: $position');
      }
      if (!seenPositions.add('$routeId:$position')) {
        throw ImportException(
          'routeStops tem position duplicada na rota $routeId: $position',
        );
      }
      final targetType = row['target_type'];
      if (targetType is! String ||
          !_routeStopTargetTypes.contains(targetType)) {
        throw ImportException(
          'routeStops[$i].target_type inválido: $targetType',
        );
      }
      final targetId = row['target_id'];
      if (targetId is! int) {
        throw ImportException('routeStops[$i].target_id inválido: $targetId');
      }
      final label = row['label'];
      if (label != null && label is! String) {
        throw ImportException(
          'routeStops[$i].label deve ser texto ou nulo: $label',
        );
      }
      if (row['created_at'] is! String ||
          DateTime.tryParse(row['created_at'] as String) == null ||
          row['updated_at'] is! String ||
          DateTime.tryParse(row['updated_at'] as String) == null) {
        throw ImportException('routeStops[$i] tem datas inválidas');
      }
    }
    _validatePkUniqueness(rawRouteStops, 'id', 'route_stops');

    final grouped = <int, List<Map<String, dynamic>>>{};
    var orphanRouteStops = 0;
    for (final raw in rawRouteStops) {
      final row = Map<String, dynamic>.from(raw);
      final routeId = row['route_id'] as int;
      if (!routeIds.contains(routeId)) {
        orphanRouteStops++;
        continue;
      }
      final targetType = row['target_type'] as String;
      final targetId = row['target_id'] as int;
      final targetExists = switch (targetType) {
        'scene' => sceneIds.contains(targetId),
        'structure' => structureIds.contains(targetId),
        'object_memory' => objectMemoryIds.contains(targetId),
        _ => false,
      };
      if (!targetExists) {
        orphanRouteStops++;
        continue;
      }
      grouped.putIfAbsent(routeId, () => []).add(row);
    }
    final routeStops = <Map<String, dynamic>>[];
    for (final entry in grouped.entries) {
      entry.value.sort((a, b) {
        final pos = (a['position'] as int).compareTo(b['position'] as int);
        if (pos != 0) return pos;
        return (a['id'] as int).compareTo(b['id'] as int);
      });
      for (var i = 0; i < entry.value.length; i++) {
        entry.value[i]['position'] = i;
        routeStops.add(entry.value[i]);
      }
    }
    routeStops.sort((a, b) {
      final route = (a['route_id'] as int).compareTo(b['route_id'] as int);
      if (route != 0) return route;
      return (a['position'] as int).compareTo(b['position'] as int);
    });

    return _NoteRouteData(
      notes: notes,
      routes: routes,
      routeStops: routeStops,
      invalidNoteWorlds: invalidNoteWorlds,
      invalidNoteFolders: invalidNoteFolders,
      invalidRouteWorlds: invalidRouteWorlds,
      orphanRouteStops: orphanRouteStops,
    );
  }

  _OrganizationData _prepareOrganization({
    required List<Map<String, dynamic>> worlds,
    required List<Map<String, dynamic>> folders,
  }) {
    final now = DateTime.now().toIso8601String();
    final preparedWorlds = worlds
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
    if (preparedWorlds.isEmpty) {
      preparedWorlds.add({
        'id': 1,
        'name': 'Meu mundo',
        'created_at': now,
        'updated_at': now,
      });
    }
    final worldIds = preparedWorlds.map((row) => row['id'] as int).toSet();
    final defaultWorldId = preparedWorlds.first['id'] as int;
    var invalidWorldFolders = 0;
    final keptFolders = <Map<String, dynamic>>[];
    for (final raw in folders) {
      final row = Map<String, dynamic>.from(raw);
      if (!worldIds.contains(row['world_id'])) {
        invalidWorldFolders++;
        continue;
      }
      keptFolders.add(row);
    }
    final foldersById = <int, Map<String, dynamic>>{
      for (final folder in keptFolders) folder['id'] as int: folder,
    };
    var orphanFolderParents = 0;
    for (final folder in keptFolders) {
      final parentId = folder['parent_id'] as int?;
      if (parentId == null) continue;
      final parent = foldersById[parentId];
      if (parent == null || parent['world_id'] != folder['world_id']) {
        folder['parent_id'] = null;
        orphanFolderParents++;
      }
    }
    var folderCycles = 0;
    for (final folder in keptFolders) {
      var current = folder;
      final visited = <int>{};
      while (true) {
        final currentId = current['id'] as int;
        if (!visited.add(currentId)) {
          if (current['parent_id'] != null) {
            current['parent_id'] = null;
            folderCycles++;
          }
          break;
        }
        final parentId = current['parent_id'] as int?;
        if (parentId == null) break;
        final parent = foldersById[parentId];
        if (parent == null) break;
        current = parent;
      }
    }
    return _OrganizationData(
      worlds: preparedWorlds,
      folders: keptFolders,
      worldIds: worldIds,
      foldersById: foldersById,
      defaultWorldId: defaultWorldId,
      invalidWorldFolders: invalidWorldFolders,
      orphanFolderParents: orphanFolderParents,
      folderCycles: folderCycles,
    );
  }

  List<Map<String, dynamic>> _normalizeOrganizationRows(
    List<Map<String, dynamic>> rows, {
    required String label,
    required bool legacy,
    required int defaultWorldId,
    required Set<int> worldIds,
    required Map<int, Map<String, dynamic>> foldersById,
    required void Function() onInvalidWorld,
    required void Function() onInvalidFolder,
  }) {
    final result = <Map<String, dynamic>>[];
    for (var i = 0; i < rows.length; i++) {
      final row = Map<String, dynamic>.from(rows[i]);
      if (legacy) {
        row.remove('world_id');
        row.remove('folder_id');
        row.remove('favorite');
        row.remove('last_opened_at');
        result.add(row);
        continue;
      }
      final worldValue = row['world_id'];
      if (worldValue is! int || !worldIds.contains(worldValue)) {
        if (worldValue != null) onInvalidWorld();
        row['world_id'] = defaultWorldId;
      }
      final worldId = row['world_id'] as int;
      final folderValue = row['folder_id'];
      if (folderValue == null) {
        row['folder_id'] = null;
      } else if (folderValue is! int ||
          !foldersById.containsKey(folderValue) ||
          foldersById[folderValue]!['world_id'] != worldId) {
        onInvalidFolder();
        row['folder_id'] = null;
      }
      final favorite = row['favorite'];
      if (favorite == null) {
        row['favorite'] = 0;
      } else if (favorite is! int || (favorite != 0 && favorite != 1)) {
        throw ImportException('$label[$i].favorite deve ser 0 ou 1: $favorite');
      }
      if (!row.containsKey('last_opened_at')) {
        row['last_opened_at'] = null;
      }
      final lastOpened = row['last_opened_at'];
      if (lastOpened != null &&
          (lastOpened is! String || DateTime.tryParse(lastOpened) == null)) {
        throw ImportException(
          '$label[$i].last_opened_at inválido: $lastOpened',
        );
      }
      result.add(row);
    }
    return result;
  }

  void _validateWorlds(List<Map<String, dynamic>> worlds) {
    for (var i = 0; i < worlds.length; i++) {
      final row = worlds[i];
      if (row['id'] is! int) {
        throw ImportException('worlds[$i].id inválido: ${row['id']}');
      }
      final name = row['name'];
      if (name is! String || name.trim().isEmpty) {
        throw ImportException('worlds[$i].name inválido: $name');
      }
      final created = row['created_at'];
      final updated = row['updated_at'];
      if (created is! String ||
          DateTime.tryParse(created) == null ||
          updated is! String ||
          DateTime.tryParse(updated) == null) {
        throw ImportException('worlds[$i] tem datas inválidas');
      }
    }
    _validatePkUniqueness(worlds, 'id', 'worlds');
  }

  void _validateFolders(List<Map<String, dynamic>> folders) {
    for (var i = 0; i < folders.length; i++) {
      final row = folders[i];
      if (row['id'] is! int) {
        throw ImportException('folders[$i].id inválido: ${row['id']}');
      }
      if (row['world_id'] is! int) {
        throw ImportException(
          'folders[$i].world_id inválido: ${row['world_id']}',
        );
      }
      final parentId = row['parent_id'];
      if (parentId != null && parentId is! int) {
        throw ImportException('folders[$i].parent_id inválido: $parentId');
      }
      final name = row['name'];
      if (name is! String || name.trim().isEmpty) {
        throw ImportException('folders[$i].name inválido: $name');
      }
      final sortOrder = row['sort_order'];
      if (sortOrder == null) {
        row['sort_order'] = 0;
      } else if (sortOrder is! int) {
        throw ImportException('folders[$i].sort_order inválido: $sortOrder');
      }
      final created = row['created_at'];
      final updated = row['updated_at'];
      if (created is! String ||
          DateTime.tryParse(created) == null ||
          updated is! String ||
          DateTime.tryParse(updated) == null) {
        throw ImportException('folders[$i] tem datas inválidas');
      }
    }
    _validatePkUniqueness(folders, 'id', 'folders');
  }

  Future<ImportResult> execute(ParsedBackup backup) async {
    await DatabaseHelper.instance.replaceAllData(
      scenes: backup.scenes,
      hotspots: backup.hotspots,
      memories: backup.memories,
      associations: backup.associations,
      sceneParts: backup.sceneParts,
      structures: backup.structures,
      structureBlocks: backup.structureBlocks,
      cutouts: backup.cutouts,
      roomObjects: backup.roomObjects,
      objectMemories: backup.objectMemories,
      worlds: backup.worlds,
      folders: backup.folders,
      notes: backup.notes,
      routes: backup.routes,
      routeStops: backup.routeStops,
      customPrefabs: backup.customPrefabs,
      surfaceLayers: backup.surfaceLayers,
    );
    return ImportResult(
      importedScenes: backup.scenes.length,
      importedHotspots: backup.hotspots.length,
      importedMemories: backup.memories.length,
      importedAssociations: backup.associations.length,
      importedNotes: backup.notes.length,
      importedRoutes: backup.routes.length,
      importedRouteStops: backup.routeStops.length,
    );
  }

  _CustomPrefabData _prepareCustomPrefabs(
    List<Map<String, dynamic>> raw, {
    required Set<int> sceneIds,
  }) {
    final prepared = <Map<String, dynamic>>[];
    var dropped = 0;
    var invalidCategories = 0;
    var invalidBlocks = 0;
    var missingImages = 0;
    var invalidAdjustments = 0;
    for (var i = 0; i < raw.length; i++) {
      final row = Map<String, dynamic>.from(raw[i]);
      final id = row['id'];
      if (id is! int) {
        throw ImportException('customPrefabs[$i].id inválido: $id');
      }
      final name = row['name'];
      if (name is! String || name.trim().isEmpty) {
        throw ImportException('customPrefabs[$i].name inválido: $name');
      }
      final created = row['created_at'];
      final updated = row['updated_at'];
      if (created is! String ||
          DateTime.tryParse(created) == null ||
          updated is! String ||
          DateTime.tryParse(updated) == null) {
        throw ImportException('customPrefabs[$i] tem datas inválidas');
      }
      final rawCategory = row['category'];
      if (rawCategory is String &&
          customPrefabCategories.contains(rawCategory.trim().toLowerCase())) {
        row['category'] = rawCategory.trim().toLowerCase();
      } else {
        row['category'] = defaultCustomPrefabCategory;
        if (rawCategory != null) invalidCategories++;
      }
      final rawBlocks = row['blocks_json'];
      Object? decoded;
      if (rawBlocks is String) {
        try {
          decoded = jsonDecode(rawBlocks);
        } catch (_) {
          decoded = null;
        }
      }
      if (decoded is! List || decoded.isEmpty) {
        dropped++;
        continue;
      }
      final blocks = <Map<String, dynamic>>[];
      for (var j = 0; j < decoded.length; j++) {
        final entry = decoded[j];
        if (entry is! Map) {
          invalidBlocks++;
          continue;
        }
        final block = _sanitizeCustomPrefabBlock(
          Map<String, dynamic>.from(entry),
          label: 'customPrefabs[$i].blocks[$j]',
          sceneIds: sceneIds,
          onInvalidBlock: () => invalidBlocks++,
          onMissingImage: () => missingImages++,
          onInvalidAdjustment: () => invalidAdjustments++,
        );
        if (block != null) blocks.add(block);
      }
      if (blocks.isEmpty) {
        dropped++;
        continue;
      }
      row['name'] = name.trim();
      row['blocks_json'] = jsonEncode(blocks);
      prepared.add(row);
    }
    _validatePkUniqueness(prepared, 'id', 'custom_prefabs');
    return _CustomPrefabData(
      prefabs: prepared,
      dropped: dropped,
      invalidCategories: invalidCategories,
      invalidBlocks: invalidBlocks,
      missingImages: missingImages,
      invalidAdjustments: invalidAdjustments,
    );
  }

  Map<String, dynamic>? _sanitizeCustomPrefabBlock(
    Map<String, dynamic> source, {
    required String label,
    required Set<int> sceneIds,
    required void Function() onInvalidBlock,
    required void Function() onMissingImage,
    required void Function() onInvalidAdjustment,
  }) {
    void number(
      String key,
      double fallback, {
      double min = double.negativeInfinity,
      double max = double.infinity,
    }) {
      final value = source[key];
      if (value == null) {
        source[key] = fallback;
        return;
      }
      if (value is! num || !value.toDouble().isFinite) {
        source[key] = fallback;
        onInvalidBlock();
        return;
      }
      final clamped = value.toDouble().clamp(min, max).toDouble();
      if (clamped != value.toDouble()) onInvalidBlock();
      source[key] = clamped;
    }

    number('pos_x', 0);
    number('pos_y', 0);
    number('pos_z', 0);
    number('rot_y', 0, min: -180, max: 180);
    number('size_w', 1, min: 0.01, max: 1000);
    number('size_d', 1, min: 0.01, max: 1000);
    number('size_h', 1, min: 0.01, max: 1000);
    final rawShape = source['shape'];
    if (rawShape is String &&
        (rawShape == 'box' || _structureBlockShapes.contains(rawShape))) {
      source['shape'] = rawShape;
    } else {
      source['shape'] = 'box';
      if (rawShape != null) onInvalidBlock();
    }
    if (source['label'] != null && source['label'] is! String) {
      source['label'] = null;
      onInvalidBlock();
    }
    if (source['color'] != null && source['color'] is! int) {
      source['color'] = null;
      onInvalidBlock();
    }
    final imagePath = source['image_path'];
    if (imagePath is String && imagePath.isNotEmpty) {
      final path = imagePath.replaceAll('\\', '/');
      if (path.split('/').any((part) => part == '..') ||
          !_isAssetOrUri(imagePath) && !File(imagePath).existsSync()) {
        source['image_path'] = null;
        onMissingImage();
      }
    } else if (imagePath != null && imagePath is! String) {
      source['image_path'] = null;
      onInvalidBlock();
    }
    // Non-numeric UV fields become defaults instead of rejecting the prefab.
    for (final key in const ['offset_x', 'offset_y', 'scale', 'rotation_deg']) {
      final value = source[key];
      if (value != null && (value is! num || !value.toDouble().isFinite)) {
        source[key] = null;
        onInvalidAdjustment();
      }
    }
    final rawFit = source['fit_mode'];
    if (rawFit != null && rawFit is! String) {
      source['fit_mode'] = null;
      onInvalidAdjustment();
    }
    _normalizeImageAdjustment(
      source,
      label: label,
      index: 0,
      onSanitized: onInvalidAdjustment,
    );
    return {
      'shape': source['shape'],
      'label': source['label'],
      'pos_x': source['pos_x'],
      'pos_y': source['pos_y'],
      'pos_z': source['pos_z'],
      'rot_y': source['rot_y'],
      'size_w': source['size_w'],
      'size_d': source['size_d'],
      'size_h': source['size_h'],
      'image_path': source['image_path'],
      'color': source['color'],
      'offset_x': source['offset_x'],
      'offset_y': source['offset_y'],
      'scale': source['scale'],
      'rotation_deg': source['rotation_deg'],
      'fit_mode': source['fit_mode'],
    };
  }

  List<Map<String, dynamic>> _readOptionalList(
    Map<String, dynamic> root,
    String key,
    Set<String> allowedColumns,
  ) {
    if (!root.containsKey(key) || root[key] == null) {
      return <Map<String, dynamic>>[];
    }
    if (root[key] is! List) {
      throw ImportException('Campo "$key" não é uma lista');
    }
    return _readList(root, key, allowedColumns);
  }

  void _validateCutouts(List<Map<String, dynamic>> cutouts) {
    for (var i = 0; i < cutouts.length; i++) {
      final row = cutouts[i];
      final name = row['name'];
      if (name is! String || name.trim().isEmpty) {
        throw ImportException('cutouts[$i].name inválido: $name');
      }
      final imagePath = row['image_path'];
      if (imagePath is! String || imagePath.isEmpty) {
        throw ImportException('cutouts[$i].image_path inválido: $imagePath');
      }
      var category = row['category'];
      if (category == null) {
        category = 'prop';
        row['category'] = category;
      }
      if (category is! String || !_cutoutCategories.contains(category)) {
        throw ImportException('cutouts[$i].category inválido: $category');
      }
      var aspect = row['aspect'];
      if (aspect == null) {
        aspect = 1.0;
        row['aspect'] = aspect;
      }
      if (aspect is! num || aspect <= 0) {
        throw ImportException('cutouts[$i].aspect inválido: $aspect');
      }
      if (row['created_at'] is! String) {
        throw ImportException('cutouts[$i] tem data inválida');
      }
    }
  }

  void _validateRoomObjects(List<Map<String, dynamic>> objects) {
    const numberColumns = {'x', 'z', 'y', 'height_m', 'rotation_y_deg'};
    for (var i = 0; i < objects.length; i++) {
      final row = objects[i];
      final environmentId = row['environment_id'];
      if (environmentId is! int) {
        throw ImportException(
          'roomObjects[$i].environment_id inválido: $environmentId',
        );
      }
      final cutoutId = row['cutout_id'];
      if (cutoutId is! int) {
        throw ImportException('roomObjects[$i].cutout_id inválido: $cutoutId');
      }
      final imagePath = row['image_path'];
      if (imagePath is! String || imagePath.isEmpty) {
        throw ImportException(
          'roomObjects[$i].image_path inválido: $imagePath',
        );
      }
      for (final column in numberColumns) {
        final value = row[column];
        if (value != null && value is! num) {
          throw ImportException(
            'roomObjects[$i].$column deve ser número ou nulo: $value',
          );
        }
      }
      final height = row['height_m'];
      if (height is num && height <= 0) {
        throw ImportException(
          'roomObjects[$i].height_m deve ser positivo: $height',
        );
      }
      final layer = row['layer'];
      if (layer != null) {
        if (layer is! int || layer < 0 || layer > 3) {
          throw ImportException('roomObjects[$i].layer inválido: $layer');
        }
      } else {
        row['layer'] = 2;
      }
      final label = row['label'];
      if (label != null && label is! String) {
        throw ImportException(
          'roomObjects[$i].label deve ser texto ou nulo: $label',
        );
      }
      final billboard = row['billboard'];
      if (billboard == null) {
        row['billboard'] = 0;
      } else if (billboard is! int || (billboard != 0 && billboard != 1)) {
        throw ImportException(
          'roomObjects[$i].billboard deve ser 0 ou 1: $billboard',
        );
      }
      if (row['created_at'] is! String) {
        throw ImportException('roomObjects[$i] tem data inválida');
      }
    }
  }

  void _validateObjectMemories(List<Map<String, dynamic>> memories) {
    for (var i = 0; i < memories.length; i++) {
      final row = memories[i];
      final objectId = row['room_object_id'];
      if (objectId is! int) {
        throw ImportException(
          'objectMemories[$i].room_object_id inválido: $objectId',
        );
      }
      final title = row['title'];
      if (title is! String || title.trim().isEmpty) {
        throw ImportException('objectMemories[$i].title inválido: $title');
      }
      final body = row['body'];
      if (body == null) {
        row['body'] = '';
      } else if (body is! String) {
        throw ImportException('objectMemories[$i].body inválido: $body');
      }
      final tags = row['tags'];
      if (tags == null) {
        row['tags'] = '';
      } else if (tags is! String) {
        throw ImportException('objectMemories[$i].tags inválido: $tags');
      }
      final imagePath = row['image_path'];
      if (imagePath != null && imagePath is! String) {
        throw ImportException(
          'objectMemories[$i].image_path deve ser texto ou nulo: $imagePath',
        );
      }
      final locus = row['locus_number'];
      if (locus is! int || locus < 1) {
        throw ImportException(
          'objectMemories[$i].locus_number inválido: $locus',
        );
      }
      for (final column in const ['recall_ok', 'recall_miss']) {
        final value = row[column];
        if (value == null) {
          row[column] = 0;
        } else if (value is! int || value < 0) {
          throw ImportException('objectMemories[$i].$column inválido: $value');
        }
      }
      final reviewed = row['last_reviewed_at'];
      if (reviewed != null &&
          (reviewed is! String || DateTime.tryParse(reviewed) == null)) {
        throw ImportException(
          'objectMemories[$i].last_reviewed_at inválido: $reviewed',
        );
      }
      if (row['created_at'] is! String ||
          DateTime.tryParse(row['created_at'] as String) == null ||
          row['updated_at'] is! String ||
          DateTime.tryParse(row['updated_at'] as String) == null) {
        throw ImportException('objectMemories[$i] tem datas inválidas');
      }
    }
  }

  void _validateStructures(List<Map<String, dynamic>> structures) {
    for (var i = 0; i < structures.length; i++) {
      final row = structures[i];
      final name = row['name'];
      if (name is! String || name.trim().isEmpty) {
        throw ImportException('structures[$i].name inválido: $name');
      }
      var kind = row['kind'];
      if (kind == null) {
        kind = 'building';
        row['kind'] = kind;
      }
      if (kind is! String || !_structureKinds.contains(kind)) {
        throw ImportException('structures[$i].kind inválido: $kind');
      }
      if (row['created_at'] is! String || row['updated_at'] is! String) {
        throw ImportException('structures[$i] tem datas inválidas');
      }
    }
  }

  void _normalizeImageAdjustment(
    Map<String, dynamic> row, {
    required String label,
    required int index,
    required void Function() onSanitized,
  }) {
    var sanitized = false;
    double readNumber(String key, double fallback, double min, double max) {
      final value = row[key];
      if (value == null) {
        row[key] = fallback;
        return fallback;
      }
      if (value is! num || !value.toDouble().isFinite) {
        throw ImportException('$label[$index].$key deve ser número: $value');
      }
      final number = value.toDouble();
      final clamped = number.clamp(min, max).toDouble();
      if (clamped != number) sanitized = true;
      row[key] = clamped;
      return clamped;
    }

    readNumber('offset_x', 0.0, -2.0, 2.0);
    readNumber('offset_y', 0.0, -2.0, 2.0);
    final rawScale = row['scale'];
    if (rawScale == null) {
      row['scale'] = 1.0;
    } else if (rawScale is! num || !rawScale.toDouble().isFinite) {
      throw ImportException('$label[$index].scale deve ser número: $rawScale');
    } else if (rawScale <= 0) {
      row['scale'] = 1.0;
      sanitized = true;
    } else {
      final clamped = rawScale.toDouble().clamp(0.1, 4.0).toDouble();
      if (clamped != rawScale.toDouble()) sanitized = true;
      row['scale'] = clamped;
    }
    readNumber('rotation_deg', 0.0, -180.0, 180.0);
    final rawFit = row['fit_mode'];
    if (rawFit == null) {
      row['fit_mode'] = defaultImageFitMode;
    } else if (rawFit is! String) {
      row['fit_mode'] = defaultImageFitMode;
      sanitized = true;
    } else {
      final normalized = normalizeImageFitMode(rawFit);
      if (!imageFitModes.contains(rawFit.trim().toLowerCase())) {
        sanitized = true;
      }
      row['fit_mode'] = normalized;
    }
    if (sanitized) onSanitized();
  }

  void _validateStructureBlocks(List<Map<String, dynamic>> blocks) {
    const numberColumns = {
      'pos_x',
      'pos_y',
      'pos_z',
      'rot_y',
      'size_w',
      'size_d',
      'size_h',
    };
    const requiredSizeColumns = {'size_w', 'size_d', 'size_h'};
    for (var i = 0; i < blocks.length; i++) {
      final row = blocks[i];
      for (final column in numberColumns) {
        final value = row[column];
        if (requiredSizeColumns.contains(column)) {
          if (value is! num) {
            throw ImportException(
              'structureBlocks[$i].$column deve ser número: $value',
            );
          }
        } else if (value != null && value is! num) {
          throw ImportException(
            'structureBlocks[$i].$column deve ser número ou nulo: $value',
          );
        }
      }
      final label = row['label'];
      if (label != null && label is! String) {
        throw ImportException(
          'structureBlocks[$i].label deve ser texto ou nulo: $label',
        );
      }
      final sortOrder = row['sort_order'];
      if (sortOrder != null && sortOrder is! int) {
        throw ImportException(
          'structureBlocks[$i].sort_order deve ser inteiro ou nulo: '
          '$sortOrder',
        );
      }
      final color = row['color'];
      if (color != null && color is! int) {
        throw ImportException(
          'structureBlocks[$i].color deve ser inteiro ou nulo: $color',
        );
      }
      final imagePath = row['image_path'];
      if (imagePath != null && imagePath is! String) {
        throw ImportException(
          'structureBlocks[$i].image_path deve ser texto ou nulo: $imagePath',
        );
      }
    }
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

class _OrganizationData {
  final List<Map<String, dynamic>> worlds;
  final List<Map<String, dynamic>> folders;
  final Set<int> worldIds;
  final Map<int, Map<String, dynamic>> foldersById;
  final int defaultWorldId;
  final int invalidWorldFolders;
  final int orphanFolderParents;
  final int folderCycles;

  const _OrganizationData({
    required this.worlds,
    required this.folders,
    required this.worldIds,
    required this.foldersById,
    required this.defaultWorldId,
    required this.invalidWorldFolders,
    required this.orphanFolderParents,
    required this.folderCycles,
  });
}

class _SurfaceLayerData {
  const _SurfaceLayerData({
    required this.layers,
    required this.dropped,
    required this.missingImages,
    required this.invalidAdjustments,
  });

  final List<Map<String, dynamic>> layers;
  final int dropped;
  final int missingImages;
  final int invalidAdjustments;
}

class _NoteRouteData {
  final List<Map<String, dynamic>> notes;
  final List<Map<String, dynamic>> routes;
  final List<Map<String, dynamic>> routeStops;
  final int invalidNoteWorlds;
  final int invalidNoteFolders;
  final int invalidRouteWorlds;
  final int orphanRouteStops;

  const _NoteRouteData({
    required this.notes,
    required this.routes,
    required this.routeStops,
    required this.invalidNoteWorlds,
    required this.invalidNoteFolders,
    required this.invalidRouteWorlds,
    required this.orphanRouteStops,
  });
}

class _CustomPrefabData {
  final List<Map<String, dynamic>> prefabs;
  final int dropped;
  final int invalidCategories;
  final int invalidBlocks;
  final int missingImages;
  final int invalidAdjustments;

  const _CustomPrefabData({
    required this.prefabs,
    required this.dropped,
    required this.invalidCategories,
    required this.invalidBlocks,
    required this.missingImages,
    required this.invalidAdjustments,
  });
}
