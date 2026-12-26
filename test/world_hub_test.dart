import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/folder.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/models/structure.dart';
import 'package:ske/models/world.dart';
import 'package:ske/screens/scene_list_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _settleDb(WidgetTester tester, {int ms = 300}) async {
  for (var round = 0; round < 4; round++) {
    await tester.runAsync(() async {
      await Future<void>.delayed(Duration(milliseconds: ms));
    });
    await tester.pump();
  }
  await tester.pump(const Duration(milliseconds: 300));
}

void _usePhoneSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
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
    'hub seleciona mundo/pastas e filtra favoritos/recentes em 360x640',
    (tester) async {
      _usePhoneSize(tester);
      final now = DateTime.utc(2026);
      late int worldA;
      late int worldB;
      late int rootFolderId;
      late int childFolderId;
      late int sceneRootId;
      late int sceneRecentId;
      late int sceneChildId;
      late int structureFavId;
      late int structureBId;
      await tester.runAsync(() async {
        worldA = await DatabaseHelper.instance.getOrCreateDefaultWorld();
        worldB = await DatabaseHelper.instance.insertWorld(
          World(name: 'Mundo B', createdAt: now, updatedAt: now),
        );
        rootFolderId = await DatabaseHelper.instance.insertFolder(
          Folder(
            worldId: worldA,
            name: 'Castelo',
            createdAt: now,
            updatedAt: now,
          ),
        );
        childFolderId = await DatabaseHelper.instance.insertFolder(
          Folder(
            worldId: worldA,
            parentId: rootFolderId,
            name: 'Torre',
            sortOrder: 1,
            createdAt: now,
            updatedAt: now,
          ),
        );
        sceneRootId = await DatabaseHelper.instance.insertScene(
          Scene(
            name: 'Sala Raiz',
            imagePath: '',
            createdAt: now,
            type: 'environment',
            worldId: worldA,
          ),
        );
        sceneRecentId = await DatabaseHelper.instance.insertScene(
          Scene(
            name: 'Sala Recente',
            imagePath: '',
            createdAt: now,
            type: 'environment',
            worldId: worldA,
            favorite: true,
          ),
        );
        sceneChildId = await DatabaseHelper.instance.insertScene(
          Scene(
            name: 'Quarto da Torre',
            imagePath: '',
            createdAt: now,
            type: 'environment',
            worldId: worldA,
            folderId: childFolderId,
          ),
        );
        structureFavId = await DatabaseHelper.instance.insertStructure(
          Structure(
            name: 'Casa Favorita',
            kind: 'building',
            createdAt: now,
            updatedAt: now,
            worldId: worldA,
            favorite: true,
          ),
        );
        structureBId = await DatabaseHelper.instance.insertStructure(
          Structure(
            name: 'Casa do Mundo B',
            kind: 'building',
            createdAt: now,
            updatedAt: now,
            worldId: worldB,
          ),
        );
        await DatabaseHelper.instance.markSceneOpened(sceneRecentId);
      });

      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: [FlutterQuillLocalizations.delegate],
          home: SceneListScreen(),
        ),
      );
      await _settleDb(tester, ms: 500);

      expect(find.byKey(const Key('world_selector')), findsOneWidget);
      expect(find.byKey(Key('scene_tile_$sceneRootId')), findsOneWidget);
      expect(find.byKey(Key('scene_tile_$sceneRecentId')), findsOneWidget);
      expect(find.byKey(Key('scene_tile_$sceneChildId')), findsNothing);
      expect(find.byKey(Key('structure_tile_$structureFavId')), findsOneWidget);
      expect(find.byKey(Key('structure_tile_$structureBId')), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(const Key('folder_browser_button')));
      await _settleDb(tester);
      expect(find.byKey(const Key('folder_browser_sheet')), findsOneWidget);
      expect(find.byKey(Key('folder_option_$rootFolderId')), findsOneWidget);
      expect(find.byKey(Key('folder_option_$childFolderId')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(Key('folder_option_$childFolderId')));
      await _settleDb(tester);

      expect(find.textContaining('Castelo / Torre'), findsOneWidget);
      expect(find.byKey(Key('scene_tile_$sceneChildId')), findsOneWidget);
      expect(find.byKey(Key('scene_tile_$sceneRootId')), findsNothing);
      expect(find.byKey(Key('structure_tile_$structureFavId')), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(const Key('folder_browser_button')));
      await _settleDb(tester);
      await tester.tap(find.byKey(const Key('folder_option_root')));
      await _settleDb(tester);

      await tester.tap(find.byKey(const Key('hub_filter_favorites')));
      await tester.pumpAndSettle();
      expect(find.byKey(Key('scene_tile_$sceneRecentId')), findsOneWidget);
      expect(find.byKey(Key('structure_tile_$structureFavId')), findsOneWidget);
      expect(find.byKey(Key('scene_tile_$sceneRootId')), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(const Key('hub_filter_all')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('hub_filter_recents')));
      await tester.pumpAndSettle();
      expect(find.byKey(Key('scene_tile_$sceneRecentId')), findsOneWidget);
      expect(find.byKey(Key('scene_tile_$sceneRootId')), findsNothing);
      expect(find.byKey(Key('structure_tile_$structureFavId')), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(const Key('world_selector')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mundo B').last);
      await tester.pump();
      await _settleDb(tester);
      expect(find.byKey(Key('structure_tile_$structureBId')), findsOneWidget);
      expect(find.byKey(Key('scene_tile_$sceneRecentId')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'gerencia mundos, cria pastas aninhadas, move e favorita item em 360x640',
    (tester) async {
      _usePhoneSize(tester);
      final now = DateTime.utc(2026);
      late int worldA;
      late int sceneId;
      await tester.runAsync(() async {
        worldA = await DatabaseHelper.instance.getOrCreateDefaultWorld();
        sceneId = await DatabaseHelper.instance.insertScene(
          Scene(
            name: 'Sala Móvel',
            imagePath: '',
            createdAt: now,
            type: 'environment',
            worldId: worldA,
            width: 4,
            depth: 5,
            height: 2.8,
          ),
        );
      });

      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: [FlutterQuillLocalizations.delegate],
          home: SceneListScreen(),
        ),
      );
      await _settleDb(tester, ms: 500);
      expect(find.byKey(Key('scene_tile_$sceneId')), findsOneWidget);

      await tester.tap(find.byKey(const Key('world_manage_button')));
      await _settleDb(tester);
      expect(find.byKey(const Key('world_manager_sheet')), findsOneWidget);
      await tester.tap(find.byKey(const Key('create_world_button')));
      await _settleDb(tester);
      expect(find.byKey(const Key('create_world_dialog')), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('new_world_name_field')),
        'Mundo Novo',
      );
      await tester.tap(find.byKey(const Key('save_world_button')));
      await _settleDb(tester, ms: 500);
      final worlds = await tester.runAsync(
        () => DatabaseHelper.instance.getAllWorlds(),
      );
      expect(worlds!.any((w) => w.name == 'Mundo Novo'), isTrue);
      expect(find.text('Mundo Novo'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(const Key('world_selector')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Meu mundo').last);
      await tester.pump();
      await _settleDb(tester);

      await tester.tap(find.byKey(const Key('create_folder_button')));
      await _settleDb(tester);
      expect(find.byKey(const Key('create_folder_dialog')), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('new_folder_name_field')),
        'Projetos',
      );
      await tester.tap(find.byKey(const Key('save_folder_button')));
      await _settleDb(tester, ms: 500);
      expect(tester.takeException(), isNull);

      final foldersAfterRoot = await tester.runAsync(
        () => DatabaseHelper.instance.getAllFolders(),
      );
      final rootFolder = foldersAfterRoot!.singleWhere(
        (f) => f.name == 'Projetos',
      );
      await tester.tap(find.byKey(const Key('folder_browser_button')));
      await _settleDb(tester);
      await tester.tap(find.byKey(Key('folder_option_${rootFolder.id}')));
      await _settleDb(tester);

      await tester.tap(find.byKey(const Key('create_folder_button')));
      await _settleDb(tester);
      await tester.enterText(
        find.byKey(const Key('new_folder_name_field')),
        'Fase 1',
      );
      await tester.tap(find.byKey(const Key('save_folder_button')));
      await _settleDb(tester, ms: 500);
      final foldersAfterChild = await tester.runAsync(
        () => DatabaseHelper.instance.getAllFolders(),
      );
      final childFolder = foldersAfterChild!.singleWhere(
        (f) => f.name == 'Fase 1',
      );
      expect(childFolder.parentId, rootFolder.id);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(const Key('folder_browser_button')));
      await _settleDb(tester);
      await tester.tap(find.byKey(const Key('folder_option_root')));
      await _settleDb(tester);

      await tester.longPress(find.byKey(Key('scene_tile_$sceneId')));
      await _settleDb(tester);
      expect(
        find.byKey(const Key('environment_actions_dialog')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const Key('move_environment_button')));
      await _settleDb(tester);
      expect(find.byKey(const Key('move_item_sheet')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(Key('move_target_folder_${childFolder.id}')));
      await _settleDb(tester, ms: 500);
      var scene = await tester.runAsync(
        () => DatabaseHelper.instance.getSceneById(sceneId),
      );
      expect(scene!.folderId, childFolder.id);
      expect(find.textContaining('Projetos / Fase 1'), findsOneWidget);
      expect(find.byKey(Key('scene_tile_$sceneId')), findsOneWidget);

      await tester.longPress(find.byKey(Key('scene_tile_$sceneId')));
      await _settleDb(tester);
      await tester.tap(find.byKey(const Key('favorite_environment_button')));
      await _settleDb(tester, ms: 500);
      scene = await tester.runAsync(
        () => DatabaseHelper.instance.getSceneById(sceneId),
      );
      expect(scene!.favorite, isTrue);
      await tester.tap(find.byKey(const Key('hub_filter_favorites')));
      await tester.pumpAndSettle();
      expect(find.byKey(Key('scene_tile_$sceneId')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
