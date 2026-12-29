import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/cutout.dart';
import 'package:ske/models/folder.dart';
import 'package:ske/models/note.dart';
import 'package:ske/models/object_memory.dart';
import 'package:ske/models/room_object.dart';
import 'package:ske/models/route_plan.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/models/structure.dart';
import 'package:ske/models/world.dart';
import 'package:ske/services/import_service.dart';
import 'package:ske/utils/note_links.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Note _note({
  int? id,
  int? worldId,
  int? folderId,
  required String title,
  String body = '',
  String tags = '',
  bool favorite = false,
  DateTime? at,
}) {
  final when = at ?? DateTime.utc(2026, 1, 2);
  return Note(
    id: id,
    worldId: worldId,
    folderId: folderId,
    title: title,
    body: body,
    tags: tags,
    favorite: favorite,
    createdAt: when,
    updatedAt: when,
  );
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    await DatabaseHelper.instance.initDb(databasePath: inMemoryDatabasePath);
    await DatabaseHelper.instance.replaceAllData(
      scenes: const [],
      hotspots: const [],
      memories: const [],
      associations: const [],
    );
  });

  test('links [[Título]] resolvem por mundo e pendentes/backlinks derivam', () {
    final notes = [
      _note(
        id: 1,
        worldId: 1,
        title: 'Mapa  Mental',
        body:
            '[[  Destino Final | apelido ]] [[Fantasma]] [[mapa mental]] [[]]',
      ),
      _note(id: 2, worldId: 1, title: 'destino final', body: '[[Mapa Mental]]'),
      _note(id: 3, worldId: 2, title: 'Destino Final'),
      _note(
        id: 4,
        worldId: 1,
        title: 'Outro',
        body: '[[Fantasma]] [[FANTASMA]]',
      ),
    ];

    expect(normalizeNoteLinkTitle('  Mapa   MENTAL '), 'mapa mental');
    expect(extractNoteLinks('[[ A | alias ]] [[a]] [[]] [[  ]]'), ['A']);

    final graph = NoteLinkGraph.fromNotes(notes);
    expect(graph.links, hasLength(5));
    expect(graph.outgoingByNoteId[1], hasLength(3));
    expect(graph.outgoingByNoteId[4], hasLength(1));
    expect(graph.backlinksByNoteId[1], hasLength(2));
    expect(graph.backlinksByNoteId[2], hasLength(1));
    expect(graph.backlinksByNoteId[3], isNull);
    expect(graph.pendingLinks, hasLength(2));
    expect(graph.pendingLinks.map((link) => link.targetTitle).toSet(), {
      'Fantasma',
    });
    final linkToDestination = graph.outgoingByNoteId[1]!.first;
    expect(linkToDestination.targetNoteId, 2);
    expect(linkToDestination.isPending, isFalse);
  });

  test(
    'notas: CRUD, favorito, pasta/mundo e reparent ao excluir pasta',
    () async {
      final world1 = await DatabaseHelper.instance.getOrCreateDefaultWorld();
      final world2 = await DatabaseHelper.instance.insertWorld(
        World(
          name: 'Outro mundo',
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ),
      );
      final parentFolder = await DatabaseHelper.instance.insertFolder(
        Folder(
          worldId: world1,
          name: 'Pai',
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ),
      );
      final childFolder = await DatabaseHelper.instance.insertFolder(
        Folder(
          worldId: world1,
          parentId: parentFolder,
          name: 'Filho',
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ),
      );
      final otherFolder = await DatabaseHelper.instance.insertFolder(
        Folder(
          worldId: world2,
          name: 'Pasta externa',
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ),
      );

      final noteId = await DatabaseHelper.instance.insertNote(
        _note(
          worldId: world1,
          folderId: childFolder,
          title: 'Primeira',
          body: 'Corpo [[Segunda]]',
          tags: 'estudo, plano',
          favorite: true,
        ),
      );
      var saved = (await DatabaseHelper.instance.getNoteById(noteId))!;
      expect(saved.worldId, world1);
      expect(saved.folderId, childFolder);
      expect(saved.favorite, isTrue);
      expect(saved.tagList, ['estudo', 'plano']);
      expect(
        await DatabaseHelper.instance.getNotesForWorld(world1),
        hasLength(1),
      );
      expect(await DatabaseHelper.instance.getNotesForWorld(world2), isEmpty);

      await DatabaseHelper.instance.updateNote(
        saved.copyWith(
          title: 'Primeira renomeada',
          body: 'Novo corpo [[Segunda]]',
          tags: 'revisão',
          favorite: false,
        ),
      );
      saved = (await DatabaseHelper.instance.getNoteById(noteId))!;
      expect(saved.title, 'Primeira renomeada');
      expect(saved.body, 'Novo corpo [[Segunda]]');
      expect(saved.tags, 'revisão');
      expect(saved.favorite, isFalse);

      await DatabaseHelper.instance.setNoteFavorite(noteId, true);
      expect(
        (await DatabaseHelper.instance.getNoteById(noteId))!.favorite,
        true,
      );

      await expectLater(
        DatabaseHelper.instance.insertNote(
          _note(
            worldId: world2,
            folderId: childFolder,
            title: 'Pasta de outro mundo',
          ),
        ),
        throwsA(isA<ArgumentError>()),
      );
      await expectLater(
        DatabaseHelper.instance.insertNote(
          _note(worldId: world1, folderId: 999, title: 'Pasta inexistente'),
        ),
        throwsA(isA<ArgumentError>()),
      );
      expect(otherFolder, greaterThan(0));

      await DatabaseHelper.instance.deleteFolder(childFolder);
      saved = (await DatabaseHelper.instance.getNoteById(noteId))!;
      expect(saved.folderId, parentFolder);

      expect(await DatabaseHelper.instance.deleteNote(noteId), 1);
      expect(await DatabaseHelper.instance.getNoteById(noteId), isNull);
    },
  );

  test('percursos: paradas, reordenação, remoção, órfãos e limpeza', () async {
    final now = DateTime.utc(2026, 2, 3);
    final worldId = await DatabaseHelper.instance.getOrCreateDefaultWorld();
    final envId = await DatabaseHelper.instance.insertScene(
      Scene(
        name: 'Salão',
        imagePath: '',
        type: 'environment',
        width: 4,
        depth: 5,
        height: 3,
        createdAt: now,
      ),
    );
    final photoId = await DatabaseHelper.instance.insertScene(
      Scene(name: 'Foto', imagePath: 'assets/salar.jpg', createdAt: now),
    );
    final structureId = await DatabaseHelper.instance.insertStructure(
      Structure(name: 'Torre', createdAt: now, updatedAt: now),
    );
    final cutoutId = await DatabaseHelper.instance.insertCutout(
      Cutout(
        name: 'Vaso',
        imagePath: 'assets/salar.jpg',
        aspect: 1,
        createdAt: now,
      ),
    );
    final roomObjectId = await DatabaseHelper.instance.insertRoomObject(
      RoomObject(
        environmentId: envId,
        cutoutId: cutoutId,
        imagePath: 'assets/salar.jpg',
        createdAt: now,
      ),
    );
    final objectMemoryId = await DatabaseHelper.instance.insertObjectMemory(
      ObjectMemory(
        roomObjectId: roomObjectId,
        title: 'Memória do vaso',
        locusNumber: 1,
        createdAt: now,
        updatedAt: now,
      ),
    );

    final routeId = await DatabaseHelper.instance.insertRoute(
      RoutePlan(
        worldId: worldId,
        name: 'Rota antiga',
        createdAt: now,
        updatedAt: now,
      ),
    );
    final stopPhoto = await DatabaseHelper.instance.addRouteStop(
      routeId: routeId,
      targetType: RouteStop.typeScene,
      targetId: photoId,
    );
    final stopStructure = await DatabaseHelper.instance.addRouteStop(
      routeId: routeId,
      targetType: RouteStop.typeStructure,
      targetId: structureId,
    );
    final stopMemory = await DatabaseHelper.instance.addRouteStop(
      routeId: routeId,
      targetType: RouteStop.typeObjectMemory,
      targetId: objectMemoryId,
    );
    var stops = await DatabaseHelper.instance.getRouteStops(routeId);
    expect(stops.map((s) => s.position), [0, 1, 2]);
    expect(stops.map((s) => s.targetId), [
      photoId,
      structureId,
      objectMemoryId,
    ]);
    expect(stops.map((s) => s.label), ['Foto', 'Torre', 'Memória do vaso']);

    await expectLater(
      DatabaseHelper.instance.addRouteStop(
        routeId: routeId,
        targetType: 'note',
        targetId: 1,
      ),
      throwsA(isA<ArgumentError>()),
    );
    await expectLater(
      DatabaseHelper.instance.addRouteStop(
        routeId: routeId,
        targetType: RouteStop.typeScene,
        targetId: 999,
      ),
      throwsA(isA<ArgumentError>()),
    );
    await expectLater(
      DatabaseHelper.instance.addRouteStop(
        routeId: 999,
        targetType: RouteStop.typeScene,
        targetId: photoId,
      ),
      throwsA(isA<ArgumentError>()),
    );

    await DatabaseHelper.instance.reorderRouteStops(routeId, [
      stopMemory,
      stopPhoto,
      stopStructure,
    ]);
    stops = await DatabaseHelper.instance.getRouteStops(routeId);
    expect(stops.map((s) => s.id), [stopMemory, stopPhoto, stopStructure]);
    expect(stops.map((s) => s.position), [0, 1, 2]);
    await expectLater(
      DatabaseHelper.instance.reorderRouteStops(routeId, [stopPhoto]),
      throwsA(isA<ArgumentError>()),
    );

    await DatabaseHelper.instance.updateRoute(
      RoutePlan(
        id: routeId,
        worldId: worldId,
        name: 'Rota renomeada',
        createdAt: now,
        updatedAt: now,
      ),
    );
    expect(
      (await DatabaseHelper.instance.getRouteById(routeId))!.name,
      'Rota renomeada',
    );

    await DatabaseHelper.instance.deleteRouteStop(stopPhoto);
    stops = await DatabaseHelper.instance.getRouteStops(routeId);
    expect(stops.map((s) => s.id), [stopMemory, stopStructure]);
    expect(stops.map((s) => s.position), [0, 1]);

    await DatabaseHelper.instance.deleteRoute(routeId);
    expect(await DatabaseHelper.instance.getRouteById(routeId), isNull);
    expect(await DatabaseHelper.instance.getRouteStops(routeId), isEmpty);

    final routeA = await DatabaseHelper.instance.insertRoute(
      RoutePlan(name: 'A', createdAt: now, updatedAt: now),
    );
    await DatabaseHelper.instance.addRouteStop(
      routeId: routeA,
      targetType: RouteStop.typeStructure,
      targetId: structureId,
    );
    await DatabaseHelper.instance.addRouteStop(
      routeId: routeA,
      targetType: RouteStop.typeScene,
      targetId: photoId,
    );
    await DatabaseHelper.instance.deleteStructure(structureId);
    stops = await DatabaseHelper.instance.getRouteStops(routeA);
    expect(stops.map((s) => s.targetType), [RouteStop.typeScene]);
    expect(stops.single.targetId, photoId);

    final routeB = await DatabaseHelper.instance.insertRoute(
      RoutePlan(name: 'B', createdAt: now, updatedAt: now),
    );
    await DatabaseHelper.instance.addRouteStop(
      routeId: routeB,
      targetType: RouteStop.typeObjectMemory,
      targetId: objectMemoryId,
    );
    await DatabaseHelper.instance.addRouteStop(
      routeId: routeB,
      targetType: RouteStop.typeScene,
      targetId: envId,
    );
    await DatabaseHelper.instance.deleteRoomObject(roomObjectId);
    expect(
      await DatabaseHelper.instance.getObjectMemoryById(objectMemoryId),
      isNull,
    );
    stops = await DatabaseHelper.instance.getRouteStops(routeB);
    expect(stops.map((s) => s.targetType), [RouteStop.typeScene]);
    expect(stops.single.targetId, envId);

    await DatabaseHelper.instance.deleteScene(envId);
    expect(await DatabaseHelper.instance.getRouteStops(routeB), isEmpty);

    final otherWorld = await DatabaseHelper.instance.insertWorld(
      World(name: 'Bloqueado', createdAt: now, updatedAt: now),
    );
    final otherNote = await DatabaseHelper.instance.insertNote(
      _note(worldId: otherWorld, title: 'Nota bloqueante'),
    );
    expect(await DatabaseHelper.instance.deleteWorld(otherWorld), 0);
    expect(await DatabaseHelper.instance.getWorldById(otherWorld), isNotNull);
    await DatabaseHelper.instance.deleteNote(otherNote);
    expect(await DatabaseHelper.instance.deleteWorld(otherWorld), 1);
  });

  test('backup v13 exporta e reimporta notas, rotas e paradas', () async {
    final now = DateTime.utc(2026, 3, 4);
    final worldId = await DatabaseHelper.instance.getOrCreateDefaultWorld();
    final folderId = await DatabaseHelper.instance.insertFolder(
      Folder(worldId: worldId, name: 'Estudos', createdAt: now, updatedAt: now),
    );
    final sceneId = await DatabaseHelper.instance.insertScene(
      Scene(name: 'Foto', imagePath: 'assets/salar.jpg', createdAt: now),
    );
    final structureId = await DatabaseHelper.instance.insertStructure(
      Structure(name: 'Biblioteca', createdAt: now, updatedAt: now),
    );
    final noteA = await DatabaseHelper.instance.insertNote(
      _note(
        worldId: worldId,
        folderId: folderId,
        title: 'Nota A',
        body: 'Liga [[Nota B]] e [[Pendente]]',
        tags: 'a, b',
        favorite: true,
      ),
    );
    final noteB = await DatabaseHelper.instance.insertNote(
      _note(worldId: worldId, title: 'Nota B', body: 'De volta [[Nota A]]'),
    );
    final routeId = await DatabaseHelper.instance.insertRoute(
      RoutePlan(
        worldId: worldId,
        name: 'Percurso final',
        createdAt: now,
        updatedAt: now,
      ),
    );
    await DatabaseHelper.instance.addRouteStop(
      routeId: routeId,
      targetType: RouteStop.typeScene,
      targetId: sceneId,
    );
    await DatabaseHelper.instance.addRouteStop(
      routeId: routeId,
      targetType: RouteStop.typeStructure,
      targetId: structureId,
    );

    final dir = await Directory.systemTemp.createTemp('ske_notes_rt_');
    addTearDown(() => dir.delete(recursive: true));
    final path = await DatabaseHelper.instance.exportDatabaseToJson(
      directory: dir,
    );
    final exported =
        jsonDecode(await File(path).readAsString()) as Map<String, dynamic>;
    expect(exported['version'], 15);
    expect(exported['notes'], hasLength(2));
    expect(exported['routes'], hasLength(1));
    expect(exported['routeStops'], hasLength(2));

    final parsed = await ImportService().parse(jsonEncode(exported));
    expect(parsed.preview.backupVersion, 15);
    expect(parsed.preview.noteCount, 2);
    expect(parsed.preview.routeCount, 1);
    expect(parsed.preview.routeStopCount, 2);
    expect(parsed.notes, hasLength(2));
    expect(parsed.routes, hasLength(1));
    expect(parsed.routeStops, hasLength(2));

    await ImportService().execute(parsed);
    final restoredA = (await DatabaseHelper.instance.getNoteById(noteA))!;
    expect(restoredA.worldId, worldId);
    expect(restoredA.folderId, folderId);
    expect(restoredA.body, 'Liga [[Nota B]] e [[Pendente]]');
    expect(restoredA.tags, 'a, b');
    expect(restoredA.favorite, isTrue);
    expect(
      (await DatabaseHelper.instance.getNoteById(noteB))!.body,
      'De volta [[Nota A]]',
    );
    final restoredRoute = (await DatabaseHelper.instance.getRouteById(
      routeId,
    ))!;
    expect(restoredRoute.name, 'Percurso final');
    expect(restoredRoute.worldId, worldId);
    final restoredStops = await DatabaseHelper.instance.getRouteStops(routeId);
    expect(restoredStops.map((s) => s.position), [0, 1]);
    expect(restoredStops.map((s) => s.targetId), [sceneId, structureId]);
  });

  test('importação v13 valida e sanitiza notas e rotas com avisos', () async {
    final now = DateTime.utc(2026, 4, 5).toIso8601String();
    final json = jsonEncode({
      'version': 13,
      'worlds': [
        {'id': 1, 'name': 'Meu mundo', 'created_at': now, 'updated_at': now},
      ],
      'folders': [
        {
          'id': 1,
          'world_id': 1,
          'parent_id': null,
          'name': 'Estudos',
          'sort_order': 0,
          'created_at': now,
          'updated_at': now,
        },
      ],
      'notes': [
        {
          'id': 1,
          'world_id': 1,
          'folder_id': 1,
          'title': 'Nota válida',
          'body': 'Original',
          'tags': 'x',
          'favorite': 1,
          'created_at': now,
          'updated_at': now,
        },
        {
          'id': 2,
          'world_id': 999,
          'folder_id': 999,
          'title': 'Nota sem mundo/pasta',
          'body': null,
          'tags': null,
          'favorite': null,
          'created_at': now,
          'updated_at': now,
        },
        {
          'id': 3,
          'world_id': 1,
          'folder_id': 1,
          'title': 'Nota na pasta',
          'body': '',
          'tags': '',
          'favorite': 0,
          'created_at': now,
          'updated_at': now,
        },
      ],
      'scenes': [
        {
          'id': 1,
          'name': 'Foto',
          'image_path': 'assets/salar.jpg',
          'created_at': now,
          'type': 'image',
          'world_id': 1,
        },
      ],
      'hotspots': <Map<String, dynamic>>[],
      'memories': <Map<String, dynamic>>[],
      'associations': <Map<String, dynamic>>[],
      'structures': [
        {
          'id': 1,
          'name': 'Torre',
          'kind': 'building',
          'created_at': now,
          'updated_at': now,
          'world_id': 1,
        },
      ],
      'routes': [
        {
          'id': 1,
          'world_id': 1,
          'name': 'Rota válida',
          'created_at': now,
          'updated_at': now,
        },
        {
          'id': 2,
          'world_id': 999,
          'name': 'Rota sem mundo',
          'created_at': now,
          'updated_at': now,
        },
      ],
      'routeStops': [
        {
          'id': 10,
          'route_id': 1,
          'position': 0,
          'target_type': 'scene',
          'target_id': 1,
          'label': null,
          'created_at': now,
          'updated_at': now,
        },
        {
          'id': 11,
          'route_id': 1,
          'position': 1,
          'target_type': 'scene',
          'target_id': 999,
          'label': null,
          'created_at': now,
          'updated_at': now,
        },
        {
          'id': 12,
          'route_id': 1,
          'position': 3,
          'target_type': 'structure',
          'target_id': 1,
          'label': null,
          'created_at': now,
          'updated_at': now,
        },
        {
          'id': 13,
          'route_id': 2,
          'position': 0,
          'target_type': 'scene',
          'target_id': 1,
          'label': null,
          'created_at': now,
          'updated_at': now,
        },
        {
          'id': 14,
          'route_id': 2,
          'position': 2,
          'target_type': 'object_memory',
          'target_id': 999,
          'label': null,
          'created_at': now,
          'updated_at': now,
        },
        {
          'id': 15,
          'route_id': 999,
          'position': 0,
          'target_type': 'scene',
          'target_id': 1,
          'label': null,
          'created_at': now,
          'updated_at': now,
        },
      ],
    });

    final parsed = await ImportService().parse(json);
    expect(parsed.preview.backupVersion, 13);
    expect(parsed.preview.noteCount, 3);
    expect(parsed.preview.routeCount, 2);
    expect(parsed.preview.routeStopCount, 3);
    expect(
      parsed.preview.warnings.any((w) => w.contains('nota(s) com mundo')),
      isTrue,
    );
    expect(
      parsed.preview.warnings.any((w) => w.contains('nota(s) com pasta')),
      isTrue,
    );
    expect(
      parsed.preview.warnings.any((w) => w.contains('percurso(s) com mundo')),
      isTrue,
    );
    expect(
      parsed.preview.warnings.any((w) => w.contains('parada(s) de percurso')),
      isTrue,
    );

    await ImportService().execute(parsed);
    final notes = await DatabaseHelper.instance.getAllNotes();
    expect(notes, hasLength(3));
    final normalized = (await DatabaseHelper.instance.getNoteById(2))!;
    expect(normalized.worldId, 1);
    expect(normalized.folderId, isNull);
    expect(normalized.body, '');
    expect(normalized.tags, '');
    expect(normalized.favorite, isFalse);
    expect((await DatabaseHelper.instance.getNoteById(3))!.folderId, 1);

    final routes = await DatabaseHelper.instance.getAllRoutes();
    expect(routes, hasLength(2));
    expect((await DatabaseHelper.instance.getRouteById(2))!.worldId, 1);

    final route1Stops = await DatabaseHelper.instance.getRouteStops(1);
    expect(route1Stops.map((s) => s.id), [10, 12]);
    expect(route1Stops.map((s) => s.position), [0, 1]);
    expect(route1Stops.map((s) => s.targetType), [
      RouteStop.typeScene,
      RouteStop.typeStructure,
    ]);
    final route2Stops = await DatabaseHelper.instance.getRouteStops(2);
    expect(route2Stops.map((s) => s.id), [13]);
    expect(route2Stops.single.position, 0);
  });

  test(
    'importação v13 rejeita position duplicada e target_type inválido',
    () async {
      final now = DateTime.utc(2026, 4, 5).toIso8601String();
      String buildJson(List<Map<String, dynamic>> stops) => jsonEncode({
        'version': 13,
        'scenes': <Map<String, dynamic>>[],
        'hotspots': <Map<String, dynamic>>[],
        'memories': <Map<String, dynamic>>[],
        'associations': <Map<String, dynamic>>[],
        'routes': [
          {
            'id': 1,
            'world_id': 1,
            'name': 'Rota',
            'created_at': now,
            'updated_at': now,
          },
        ],
        'routeStops': stops,
      });
      await expectLater(
        ImportService().parse(
          buildJson([
            {
              'id': 1,
              'route_id': 1,
              'position': 0,
              'target_type': 'scene',
              'target_id': 1,
              'created_at': now,
              'updated_at': now,
            },
            {
              'id': 2,
              'route_id': 1,
              'position': 0,
              'target_type': 'scene',
              'target_id': 1,
              'created_at': now,
              'updated_at': now,
            },
          ]),
        ),
        throwsA(
          isA<ImportException>().having(
            (e) => e.message,
            'message',
            contains('position duplicada'),
          ),
        ),
      );

      await expectLater(
        ImportService().parse(
          buildJson([
            {
              'id': 1,
              'route_id': 1,
              'position': 0,
              'target_type': 'note',
              'target_id': 1,
              'created_at': now,
              'updated_at': now,
            },
          ]),
        ),
        throwsA(
          isA<ImportException>().having(
            (e) => e.message,
            'message',
            contains('target_type inválido'),
          ),
        ),
      );
    },
  );
}
