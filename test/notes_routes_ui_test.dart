import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/association.dart';
import 'package:ske/models/cutout.dart';
import 'package:ske/models/hotspot.dart';
import 'package:ske/models/memory.dart';
import 'package:ske/models/note.dart';
import 'package:ske/models/object_memory.dart';
import 'package:ske/models/room_object.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/models/structure.dart';
import 'package:ske/screens/global_search_screen.dart';
import 'package:ske/screens/grimorio_screen.dart';
import 'package:ske/screens/memory_viewer.dart';
import 'package:ske/screens/note_editor_screen.dart';
import 'package:ske/screens/room_screen.dart';
import 'package:ske/screens/route_planner_screen.dart';
import 'package:ske/screens/scene_list_screen.dart';
import 'package:ske/screens/scene_viewer.dart';
import 'package:ske/screens/universe_map_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _settleDb(WidgetTester tester, {int ms = 200}) async {
  for (var round = 0; round < 3; round++) {
    await tester.runAsync(() async {
      await Future<void>.delayed(Duration(milliseconds: ms));
    });
    await tester.pump();
  }
  await tester.pump(const Duration(milliseconds: 500));
}

void _usePhoneSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await _settleDb(tester);
}

Future<void> _popRoute(WidgetTester tester) async {
  final navigator = tester.state<NavigatorState>(find.byType(Navigator).first);
  navigator.pop();
  await _settleDb(tester);
}

Future<void> _enter(WidgetTester tester, Key key, String text) async {
  final field = find.byKey(key);
  await tester.ensureVisible(field);
  await tester.pump();
  await tester.enterText(field, text);
  await tester.pump();
}

String _textOf(WidgetTester tester, Key key) {
  return tester.widget<Text>(find.byKey(key)).data ?? '';
}

Widget _app(Widget home) {
  return MaterialApp(
    localizationsDelegates: const [FlutterQuillLocalizations.delegate],
    home: home,
  );
}

void main() {
  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await DatabaseHelper.instance.initDb(databasePath: inMemoryDatabasePath);
  });

  setUp(() async {
    await DatabaseHelper.instance.replaceAllData(
      scenes: const [],
      hotspots: const [],
      memories: const [],
      associations: const [],
    );
  });

  testWidgets(
    'Grimório pelo hub cria nota, resolve links/backlinks e exclui em 360x640',
    (tester) async {
      _usePhoneSize(tester);
      final now = DateTime.utc(2026, 5, 1);
      late int noteAId;
      late int noteBId;
      await tester.runAsync(() async {
        await DatabaseHelper.instance.insertScene(
          Scene(
            name: 'Casa',
            imagePath: '',
            createdAt: now,
            type: 'environment',
            width: 4,
            depth: 4,
            height: 3,
          ),
        );
      });

      await tester.pumpWidget(_app(const SceneListScreen()));
      await _settleDb(tester, ms: 500);
      await _tapVisible(tester, find.byKey(const Key('hub_notes_button')));
      expect(find.byType(GrimorioScreen), findsOneWidget);
      expect(find.byKey(const Key('grimoire_screen')), findsOneWidget);
      expect(find.byKey(const Key('grimoire_empty_state')), findsOneWidget);

      await tester.tap(find.byKey(const Key('add_note_button')));
      await _settleDb(tester);
      expect(find.byType(NoteEditorScreen), findsOneWidget);
      await _enter(tester, const Key('note_title_field'), 'Mapa');
      await _enter(
        tester,
        const Key('note_body_field'),
        'Liga [[Destino]] e [[Fantasma]]',
      );
      await _enter(tester, const Key('note_tags_field'), 'estudo, plano');
      await tester.tap(find.byKey(const Key('note_favorite_button')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('note_save_button')));
      await _settleDb(tester);
      expect(find.byType(GrimorioScreen), findsOneWidget);
      expect(find.byKey(const Key('note_tile_1')), findsOneWidget);

      await tester.runAsync(() async {
        final notes = await DatabaseHelper.instance.getAllNotes();
        noteAId = notes.singleWhere((n) => n.title == 'Mapa').id!;
        final saved = (await DatabaseHelper.instance.getNoteById(noteAId))!;
        expect(saved.favorite, isTrue);
        expect(saved.tags, 'estudo, plano');
        expect(saved.body, 'Liga [[Destino]] e [[Fantasma]]');
        expect(
          saved.worldId,
          await DatabaseHelper.instance.getOrCreateDefaultWorld(),
        );
      });

      await tester.tap(find.byKey(const Key('add_note_button')));
      await _settleDb(tester);
      await _enter(tester, const Key('note_title_field'), 'Destino');
      await _enter(tester, const Key('note_body_field'), 'Volta [[Mapa]]');
      await tester.tap(find.byKey(const Key('note_save_button')));
      await _settleDb(tester);
      expect(find.byKey(const Key('note_tile_2')), findsOneWidget);
      await tester.runAsync(() async {
        noteBId = (await DatabaseHelper.instance.getAllNotes())
            .singleWhere((n) => n.title == 'Destino')
            .id!;
      });

      await _tapVisible(tester, find.byKey(Key('note_tile_$noteAId')));
      expect(find.byType(NoteEditorScreen), findsOneWidget);
      expect(find.byKey(const Key('note_link_resolved_0')), findsOneWidget);
      expect(find.byKey(const Key('note_link_pending_1')), findsOneWidget);
      expect(find.byKey(Key('note_backlink_$noteBId')), findsOneWidget);

      await _enter(tester, const Key('note_title_field'), 'Mapa Novo');
      await tester.tap(find.byKey(const Key('note_save_button')));
      await _settleDb(tester);
      expect(find.byType(GrimorioScreen), findsOneWidget);
      await tester.runAsync(() async {
        expect(
          (await DatabaseHelper.instance.getNoteById(noteAId))!.title,
          'Mapa Novo',
        );
      });

      await _tapVisible(tester, find.byKey(Key('note_tile_$noteBId')));
      expect(find.byType(NoteEditorScreen), findsOneWidget);
      expect(find.byKey(const Key('note_link_resolved_0')), findsNothing);
      expect(find.byKey(const Key('note_link_pending_0')), findsOneWidget);

      await tester.tap(find.byKey(const Key('note_delete_button')));
      await tester.pump();
      expect(
        find.byKey(const Key('confirm_delete_note_dialog')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('confirm_delete_note_button')));
      await _settleDb(tester);
      expect(find.byKey(Key('note_tile_$noteBId')), findsNothing);
      expect(find.byKey(Key('note_tile_$noteAId')), findsOneWidget);
      await tester.runAsync(() async {
        expect(await DatabaseHelper.instance.getNoteById(noteBId), isNull);
      });

      await tester.tap(find.byKey(const Key('grimoire_filter_favorites')));
      await tester.pump();
      expect(find.byKey(Key('note_tile_$noteAId')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('busca global filtra e abre nota, memória e objeto em 360x640', (
    tester,
  ) async {
    _usePhoneSize(tester);
    final now = DateTime.utc(2026, 5, 2);
    late int noteId;
    late int envId;
    late int photoId;
    late int structureId;
    late int objectId;
    late int memoryId;
    late int sceneMemoryId;
    await tester.runAsync(() async {
      final helper = DatabaseHelper.instance;
      final worldId = await helper.getOrCreateDefaultWorld();
      noteId = await helper.insertNote(
        Note(
          worldId: worldId,
          title: 'Orquídea Azul',
          body: 'Planta rara [[Pendente]]',
          tags: 'botânica',
          createdAt: now,
          updatedAt: now,
        ),
      );
      envId = await helper.insertScene(
        Scene(
          name: 'Câmara Secreta',
          imagePath: '',
          type: 'environment',
          width: 4,
          depth: 4,
          height: 3,
          createdAt: now,
        ),
      );
      photoId = await helper.insertScene(
        Scene(name: 'Galeria', imagePath: 'assets/salar.jpg', createdAt: now),
      );
      structureId = await helper.insertStructure(
        Structure(name: 'Torre de Marfim', createdAt: now, updatedAt: now),
      );
      final cutoutId = await helper.insertCutout(
        Cutout(
          name: 'Recorte de Jade',
          imagePath: 'assets/salar.jpg',
          aspect: 1,
          createdAt: now,
        ),
      );
      objectId = await helper.insertRoomObject(
        RoomObject(
          environmentId: envId,
          cutoutId: cutoutId,
          imagePath: 'assets/salar.jpg',
          label: 'Vaso Azul',
          createdAt: now,
        ),
      );
      memoryId = await helper.insertObjectMemory(
        ObjectMemory(
          roomObjectId: objectId,
          title: 'Lembrança do Vaso',
          body: 'memória do objeto',
          locusNumber: 1,
          createdAt: now,
          updatedAt: now,
        ),
      );
      final hotspotId = await helper.insertHotspot(
        Hotspot(
          sceneId: photoId,
          xCoord: 0.5,
          yCoord: 0.5,
          type: 'memory',
          label: 'Ponto de memória',
        ),
      );
      sceneMemoryId = await helper.insertMemory(
        Memory(
          title: 'Segredo Antigo',
          contentMarkdown: 'conteúdo',
          createdAt: now,
          updatedAt: now,
        ),
      );
      await helper.insertAssociation(
        Association(
          hotspotId: hotspotId,
          memoryId: sceneMemoryId,
          relationType: 'about',
        ),
      );
    });

    await tester.pumpWidget(_app(const SceneListScreen()));
    await _settleDb(tester, ms: 500);
    await _tapVisible(tester, find.byKey(const Key('hub_search_button')));
    expect(find.byType(GlobalSearchScreen), findsOneWidget);
    expect(find.byKey(const Key('search_initial_hint')), findsOneWidget);

    await _enter(tester, const Key('global_search_field'), 'orquidea');
    await tester.pump();
    expect(find.byKey(Key('search_result_note_$noteId')), findsOneWidget);
    await tester.tap(find.byKey(const Key('search_filter_places')));
    await tester.pump();
    expect(find.byKey(const Key('search_empty_state')), findsOneWidget);
    await tester.tap(find.byKey(const Key('search_filter_all')));
    await tester.pump();
    expect(find.byKey(Key('search_result_note_$noteId')), findsOneWidget);

    await _tapVisible(tester, find.byKey(Key('search_result_note_$noteId')));
    expect(find.byType(NoteEditorScreen), findsOneWidget);
    expect(find.text('Orquídea Azul'), findsWidgets);
    await tester.pageBack();
    await _settleDb(tester);

    await _enter(tester, const Key('global_search_field'), 'camara');
    await tester.pump();
    expect(find.byKey(Key('search_result_scene_$envId')), findsOneWidget);

    await _enter(tester, const Key('global_search_field'), 'segredo');
    await tester.pump();
    expect(
      find.byKey(Key('search_result_memory_$sceneMemoryId')),
      findsOneWidget,
    );
    await _tapVisible(
      tester,
      find.byKey(Key('search_result_memory_$sceneMemoryId')),
    );
    expect(find.byType(SceneViewer), findsOneWidget);
    await tester.pageBack();
    await _settleDb(tester);

    await _enter(tester, const Key('global_search_field'), 'torre');
    await tester.pump();
    expect(
      find.byKey(Key('search_result_structure_$structureId')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('search_filter_structures')));
    await tester.pump();
    expect(
      find.byKey(Key('search_result_structure_$structureId')),
      findsOneWidget,
    );
    expect(find.byKey(Key('search_result_scene_$photoId')), findsNothing);

    await tester.tap(find.byKey(const Key('search_filter_all')));
    await tester.pump();
    await _enter(tester, const Key('global_search_field'), 'vaso');
    await tester.pump();
    expect(find.byKey(Key('search_result_object_$objectId')), findsOneWidget);
    expect(
      find.byKey(Key('search_result_object_memory_$memoryId')),
      findsOneWidget,
    );
    await _tapVisible(
      tester,
      find.byKey(Key('search_result_object_$objectId')),
    );
    expect(find.byType(RoomScreen), findsOneWidget);
    await _popRoute(tester);

    await _enter(tester, const Key('global_search_field'), 'nada inexistente');
    await tester.pump();
    expect(find.byKey(const Key('search_empty_state')), findsOneWidget);
    expect(find.byType(MemoryViewerScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Mapa-múndi em grafo mostra notas, links pendentes e abre editor em 360x640',
    (tester) async {
      _usePhoneSize(tester);
      final now = DateTime.utc(2026, 5, 3);
      late int noteA;
      late int noteB;
      late int sceneId;
      late int structureId;
      await tester.runAsync(() async {
        final helper = DatabaseHelper.instance;
        final worldId = await helper.getOrCreateDefaultWorld();
        noteA = await helper.insertNote(
          Note(
            worldId: worldId,
            title: 'Nota A',
            body: '[[Nota B]] [[Fantasma]]',
            createdAt: now,
            updatedAt: now,
          ),
        );
        noteB = await helper.insertNote(
          Note(
            worldId: worldId,
            title: 'Nota B',
            body: '[[Nota A]]',
            createdAt: now,
            updatedAt: now,
          ),
        );
        sceneId = await helper.insertScene(
          Scene(name: 'Foto', imagePath: 'assets/salar.jpg', createdAt: now),
        );
        structureId = await helper.insertStructure(
          Structure(name: 'Torre', createdAt: now, updatedAt: now),
        );
      });

      await tester.pumpWidget(_app(const UniverseMapScreen()));
      await _settleDb(tester, ms: 500);
      expect(find.byKey(const Key('map_fit_button')), findsOneWidget);
      expect(find.byKey(Key('map_scene_node_$sceneId')), findsOneWidget);
      expect(
        find.byKey(Key('map_structure_node_$structureId')),
        findsOneWidget,
      );
      expect(find.byKey(Key('map_note_node_$noteA')), findsOneWidget);
      expect(find.byKey(Key('map_note_node_$noteB')), findsOneWidget);
      expect(
        find.byKey(const Key('map_pending_node_fantasma')),
        findsOneWidget,
      );
      expect(find.text('[[Fantasma]]'), findsOneWidget);

      await tester.tap(find.byKey(const Key('map_fit_button')));
      await tester.pump();
      await _tapVisible(tester, find.byKey(Key('map_note_node_$noteA')));
      expect(find.byType(NoteEditorScreen), findsOneWidget);
      expect(find.text('Nota A'), findsWidgets);
      await tester.pageBack();
      await _settleDb(tester);
      expect(
        find.byKey(const Key('map_pending_node_fantasma')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'percurso numerado pelo hub adiciona, reordena, navega, renomeia e exclui',
    (tester) async {
      _usePhoneSize(tester);
      final now = DateTime.utc(2026, 5, 4);
      late int envId;
      late int structureId;
      late int memoryId;
      late int routeId;
      await tester.runAsync(() async {
        final helper = DatabaseHelper.instance;
        envId = await helper.insertScene(
          Scene(
            name: 'Sala',
            imagePath: '',
            type: 'environment',
            width: 4,
            depth: 4,
            height: 3,
            createdAt: now,
          ),
        );
        structureId = await helper.insertStructure(
          Structure(name: 'Torre', createdAt: now, updatedAt: now),
        );
        final cutoutId = await helper.insertCutout(
          Cutout(
            name: 'Vaso',
            imagePath: 'assets/salar.jpg',
            aspect: 1,
            createdAt: now,
          ),
        );
        final objectId = await helper.insertRoomObject(
          RoomObject(
            environmentId: envId,
            cutoutId: cutoutId,
            imagePath: 'assets/salar.jpg',
            createdAt: now,
          ),
        );
        memoryId = await helper.insertObjectMemory(
          ObjectMemory(
            roomObjectId: objectId,
            title: 'Memória do Vaso',
            locusNumber: 1,
            createdAt: now,
            updatedAt: now,
          ),
        );
      });

      await tester.pumpWidget(_app(const SceneListScreen()));
      await _settleDb(tester, ms: 500);
      await _tapVisible(tester, find.byKey(const Key('hub_routes_button')));
      expect(find.byType(RoutePlannerScreen), findsOneWidget);
      expect(find.byKey(const Key('routes_empty_state')), findsOneWidget);

      await tester.tap(find.byKey(const Key('add_route_button')));
      await tester.pump();
      expect(find.byKey(const Key('create_route_dialog')), findsOneWidget);
      await tester.tap(find.byKey(const Key('save_route_button')));
      await tester.pump();
      expect(find.text('Informe um nome para o percurso.'), findsOneWidget);
      await _enter(
        tester,
        const Key('new_route_name_field'),
        'Rota da Memória',
      );
      await tester.tap(find.byKey(const Key('save_route_button')));
      await _settleDb(tester);
      await tester.runAsync(() async {
        routeId = (await DatabaseHelper.instance.getAllRoutes()).single.id!;
      });
      expect(find.byKey(Key('route_tile_$routeId')), findsOneWidget);

      await _tapVisible(tester, find.byKey(Key('route_tile_$routeId')));
      expect(find.byType(RouteDetailScreen), findsOneWidget);
      expect(find.byKey(const Key('route_empty_state')), findsOneWidget);

      await tester.tap(find.byKey(const Key('route_add_stop_button')));
      await _settleDb(tester);
      expect(find.byKey(const Key('route_add_stop_sheet')), findsOneWidget);
      await _tapVisible(tester, find.byKey(Key('route_add_scene_$envId')));
      expect(
        _textOf(tester, const Key('route_progress_label')),
        'Parada 1 de 1',
      );
      expect(_textOf(tester, const Key('route_current_stop_label')), 'Sala');

      await tester.tap(find.byKey(const Key('route_add_stop_button')));
      await _settleDb(tester);
      await _tapVisible(
        tester,
        find.byKey(Key('route_add_structure_$structureId')),
      );
      expect(
        _textOf(tester, const Key('route_progress_label')),
        'Parada 1 de 2',
      );
      await tester.tap(find.byKey(const Key('route_next_button')));
      await tester.pump();
      expect(
        _textOf(tester, const Key('route_progress_label')),
        'Parada 2 de 2',
      );
      expect(_textOf(tester, const Key('route_current_stop_label')), 'Torre');
      await tester.tap(find.byKey(const Key('route_prev_button')));
      await tester.pump();
      expect(_textOf(tester, const Key('route_current_stop_label')), 'Sala');

      await tester.tap(find.byKey(const Key('route_add_stop_button')));
      await _settleDb(tester);
      await _tapVisible(
        tester,
        find.byKey(Key('route_add_object_memory_$memoryId')),
      );
      expect(
        _textOf(tester, const Key('route_progress_label')),
        'Parada 1 de 3',
      );
      late int sceneStopId;
      late int structureStopId;
      late int memoryStopId;
      await tester.runAsync(() async {
        final stops = await DatabaseHelper.instance.getRouteStops(routeId);
        sceneStopId = stops[0].id!;
        structureStopId = stops[1].id!;
        memoryStopId = stops[2].id!;
      });

      await _tapVisible(
        tester,
        find.byKey(Key('route_stop_down_$sceneStopId')),
      );
      await tester.runAsync(() async {
        final stops = await DatabaseHelper.instance.getRouteStops(routeId);
        expect(stops.map((s) => s.id), [
          structureStopId,
          sceneStopId,
          memoryStopId,
        ]);
        expect(stops.map((s) => s.position), [0, 1, 2]);
      });

      await _tapVisible(
        tester,
        find.byKey(Key('route_stop_remove_$memoryStopId')),
      );
      expect(
        _textOf(tester, const Key('route_progress_label')),
        'Parada 2 de 2',
      );
      expect(_textOf(tester, const Key('route_current_stop_label')), 'Sala');
      await tester.runAsync(() async {
        final stops = await DatabaseHelper.instance.getRouteStops(routeId);
        expect(stops.map((s) => s.id), [structureStopId, sceneStopId]);
        expect(stops.map((s) => s.position), [0, 1]);
      });

      await tester.tap(find.byKey(const Key('route_open_current_button')));
      await _settleDb(tester, ms: 400);
      expect(find.byType(RoomScreen), findsOneWidget);
      await _popRoute(tester);

      await tester.tap(find.byKey(const Key('route_rename_button')));
      await tester.pump();
      await _enter(tester, const Key('rename_route_name_field'), 'Rota Nova');
      await tester.tap(find.byKey(const Key('save_rename_route_button')));
      await _settleDb(tester);
      await tester.runAsync(() async {
        expect(
          (await DatabaseHelper.instance.getRouteById(routeId))!.name,
          'Rota Nova',
        );
      });

      await tester.tap(find.byKey(const Key('route_delete_button')));
      await tester.pump();
      expect(
        find.byKey(const Key('confirm_delete_route_dialog')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('confirm_delete_route_button')));
      await _settleDb(tester);
      expect(find.byType(RoutePlannerScreen), findsOneWidget);
      expect(find.byKey(Key('route_tile_$routeId')), findsNothing);
      expect(find.byKey(const Key('routes_empty_state')), findsOneWidget);
      await tester.runAsync(() async {
        expect(await DatabaseHelper.instance.getRouteById(routeId), isNull);
        expect(await DatabaseHelper.instance.getRouteStops(routeId), isEmpty);
      });
      expect(tester.takeException(), isNull);
    },
  );
}
