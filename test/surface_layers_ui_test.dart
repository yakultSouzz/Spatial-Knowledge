import 'dart:convert';
import 'dart:io';

import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/models/scene_part.dart';
import 'package:ske/models/structure.dart';
import 'package:ske/models/structure_block.dart';
import 'package:ske/models/surface_layer.dart';
import 'package:ske/screens/room_screen.dart';
import 'package:ske/screens/structure_screen.dart';
import 'package:ske/widgets/surface_layers_sheet.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _png1x1 =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk'
    '+A8AAQUBAScY42YAAAAASUVORK5CYII=';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 80)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 150));
  await _settle(tester);
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
  });

  testWidgets('editor de camadas empilha, edita, reordena e funde em 360x640', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('ske_layers_ui_');
    final image = File('${dir.path}/camada.png');
    image.writeAsBytesSync(base64Decode(_png1x1));
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    late int sceneId;
    late int partId;
    await tester.runAsync(() async {
      await DatabaseHelper.instance.initDb(databasePath: inMemoryDatabasePath);
      await DatabaseHelper.instance.replaceAllData(
        scenes: const [],
        hotspots: const [],
        memories: const [],
        associations: const [],
        sceneParts: const [],
      );
      sceneId = await DatabaseHelper.instance.insertScene(
        Scene(
          name: 'Colagem',
          imagePath: '',
          createdAt: DateTime.utc(2026),
          type: 'environment',
          width: 3,
          depth: 3,
          height: 2.7,
        ),
      );
      partId = await DatabaseHelper.instance.insertScenePart(
        ScenePart(
          sceneId: sceneId,
          partType: 'piece_wall_front',
          width: 3,
          height: 2.7,
        ),
      );
    });

    bool? bakeResult;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: FilledButton(
                key: const Key('open_layers'),
                onPressed: () async {
                  bakeResult = await showSurfaceLayersSheet(
                    context,
                    targetType: 'scene_part',
                    targetId: partId,
                    pickImage: () async => image.path,
                    onChanged: () {},
                  );
                },
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      ),
    );
    await _tap(tester, find.byKey(const Key('open_layers')));
    expect(find.byKey(const Key('surface_layers_sheet')), findsOneWidget);
    expect(find.byKey(const Key('surface_layers_empty')), findsOneWidget);

    await _tap(tester, find.byKey(const Key('surface_add_layer_button')));
    await _tap(tester, find.byKey(const Key('surface_add_layer_button')));
    var layers = await tester.runAsync(
      () => DatabaseHelper.instance.getSurfaceLayersForTarget(
        'scene_part',
        partId,
      ),
    );
    expect(layers, hasLength(2));
    final first = layers!.first;
    final second = layers.last;
    expect(first.zOrder, 0);
    expect(second.zOrder, 1);

    for (final key in [
      'surface_add_layer_button',
      'surface_bake_button',
      'surface_layer_visibility_${first.id}',
      'surface_layer_edit_${first.id}',
      'surface_layer_delete_${first.id}',
      'surface_layer_up_${first.id}',
      'surface_layer_down_${first.id}',
      'surface_layer_duplicate_${first.id}',
    ]) {
      final size = tester.getSize(find.byKey(Key(key)));
      expect(size.width, greaterThanOrEqualTo(44), reason: key);
      expect(size.height, greaterThanOrEqualTo(44), reason: key);
    }
    expect(tester.takeException(), isNull);

    await _tap(tester, find.byKey(Key('surface_layer_edit_${first.id}')));
    expect(find.byKey(const Key('surface_layer_uv_sheet')), findsOneWidget);
    await _tap(tester, find.byKey(const Key('surface_layer_opacity_minus')));
    await _tap(tester, find.byKey(const Key('surface_layer_opacity_minus')));
    await _tap(tester, find.byKey(const Key('surface_layer_scale_plus')));
    await _tap(tester, find.byKey(const Key('surface_layer_uv_apply')));
    layers = await tester.runAsync(
      () => DatabaseHelper.instance.getSurfaceLayersForTarget(
        'scene_part',
        partId,
      ),
    );
    expect(layers!.first.opacity, closeTo(0.8, 0.001));
    expect(layers.first.scale, closeTo(1.1, 0.001));

    await _tap(tester, find.byKey(Key('surface_layer_visibility_${first.id}')));
    layers = await tester.runAsync(
      () => DatabaseHelper.instance.getSurfaceLayersForTarget(
        'scene_part',
        partId,
      ),
    );
    expect(layers!.first.visible, isFalse);

    await _tap(tester, find.byKey(Key('surface_layer_duplicate_${second.id}')));
    layers = await tester.runAsync(
      () => DatabaseHelper.instance.getSurfaceLayersForTarget(
        'scene_part',
        partId,
      ),
    );
    expect(layers, hasLength(3));
    final third = layers!.last;
    expect(third.zOrder, 2);

    await _tap(tester, find.byKey(Key('surface_layer_up_${third.id}')));
    layers = await tester.runAsync(
      () => DatabaseHelper.instance.getSurfaceLayersForTarget(
        'scene_part',
        partId,
      ),
    );
    expect(layers!.map((layer) => layer.id).toList()[1], third.id);

    await _tap(tester, find.byKey(const Key('surface_bake_button')));
    expect(find.byKey(const Key('surface_layers_sheet')), findsNothing);
    expect(bakeResult, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('RoomScreen funde camadas na face e limpa a pilha', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('ske_layers_room_bake_');
    final base = File('${dir.path}/base.png');
    final layer = File('${dir.path}/layer.png');
    base.writeAsBytesSync(base64Decode(_png1x1));
    layer.writeAsBytesSync(base64Decode(_png1x1));
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    late int sceneId;
    late int partId;
    await tester.runAsync(() async {
      await DatabaseHelper.instance.initDb(databasePath: inMemoryDatabasePath);
      await DatabaseHelper.instance.replaceAllData(
        scenes: const [],
        hotspots: const [],
        memories: const [],
        associations: const [],
        sceneParts: const [],
      );
      sceneId = await DatabaseHelper.instance.insertScene(
        Scene(
          name: 'Fundir face',
          imagePath: '',
          createdAt: DateTime.utc(2026),
          type: 'environment',
          width: 3,
          depth: 3,
          height: 2.7,
        ),
      );
      partId = await DatabaseHelper.instance.insertScenePart(
        ScenePart(
          sceneId: sceneId,
          partType: 'piece_wall_front',
          width: 3,
          height: 2.7,
          imagePath: base.path,
        ),
      );
      await DatabaseHelper.instance.insertSurfaceLayer(
        SurfaceLayer(
          targetType: 'scene_part',
          targetId: partId,
          imagePath: layer.path,
          opacity: 0.6,
        ),
      );
    });

    await tester.pumpWidget(MaterialApp(home: RoomScreen(sceneId: sceneId)));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 1)),
    );
    await _settle(tester);
    await tester.tap(find.byKey(const Key('dress_mode_button')));
    await tester.pump();
    await tester.tapAt(tester.getCenter(find.byKey(const Key('room_view'))));
    await tester.pumpAndSettle();
    await _tap(tester, find.byKey(const Key('dress_layers_button')));
    expect(find.byKey(const Key('surface_layers_sheet')), findsOneWidget);
    final bakeFinder = find.byKey(const Key('surface_bake_button'));
    await _tap(tester, bakeFinder);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 1)),
    );
    await _settle(tester);

    final result = await tester.runAsync(() async {
      final part = (await DatabaseHelper.instance.getScenePartsForScene(
        sceneId,
      )).singleWhere((item) => item.id == partId);
      final layers = await DatabaseHelper.instance.getSurfaceLayersForTarget(
        'scene_part',
        partId,
      );
      return (part: part, layers: layers);
    });
    expect(result!.part.imagePath, isNotNull);
    expect(result.part.imagePath, isNot(base.path));
    expect(File(result.part.imagePath!).existsSync(), isTrue);
    expect(result.part.imageAdjustment.isDefault, isTrue);
    expect(result.layers, isEmpty);
    expect(tester.takeException(), isNull);
  });
  testWidgets('StructureScreen funde bloco e restaura no undo/redo', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('ske_layers_block_bake_');
    final base = File('${dir.path}/base.png');
    final layer = File('${dir.path}/layer.png');
    base.writeAsBytesSync(base64Decode(_png1x1));
    layer.writeAsBytesSync(base64Decode(_png1x1));
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    late int structureId;
    late int blockId;
    await tester.runAsync(() async {
      await DatabaseHelper.instance.initDb(databasePath: inMemoryDatabasePath);
      await DatabaseHelper.instance.replaceAllData(
        scenes: const [],
        hotspots: const [],
        memories: const [],
        associations: const [],
        sceneParts: const [],
      );
      final now = DateTime.utc(2026);
      structureId = await DatabaseHelper.instance.insertStructure(
        Structure(name: 'Bloco em camadas', createdAt: now, updatedAt: now),
      );
      blockId = await DatabaseHelper.instance.insertStructureBlock(
        StructureBlock(
          structureId: structureId,
          shape: 'plane',
          label: 'Painel',
          posX: 0,
          posY: 0,
          posZ: 0,
          sizeW: 2,
          sizeD: 0.1,
          sizeH: 2,
          sortOrder: 0,
          imagePath: base.path,
        ),
      );
      await DatabaseHelper.instance.insertSurfaceLayer(
        SurfaceLayer(
          targetType: 'structure_block',
          targetId: blockId,
          imagePath: layer.path,
          opacity: 0.7,
        ),
      );
    });

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [FlutterQuillLocalizations.delegate],
        home: StructureScreen(structureId: structureId),
      ),
    );
    await _settle(tester);
    await tester.tap(find.byKey(Key('block_menu_$blockId')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('structure_block_layers_$blockId')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('surface_layers_sheet')), findsOneWidget);
    await _tap(tester, find.byKey(const Key('surface_bake_button')));
    await _settle(tester);

    Future<void> expectBaked() async {
      final result = await tester.runAsync(() async {
        final blocks = await DatabaseHelper.instance.getBlocksForStructure(
          structureId,
        );
        final layers = await DatabaseHelper.instance.getSurfaceLayersForTarget(
          'structure_block',
          blockId,
        );
        return (block: blocks.single, layers: layers);
      });
      expect(result!.block.imagePath, isNot(base.path));
      expect(File(result.block.imagePath!).existsSync(), isTrue);
      expect(result.block.imageAdjustment.isDefault, isTrue);
      expect(result.layers, isEmpty);
    }

    await expectBaked();
    await tester.tap(find.byKey(const Key('structure_view_toggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('structure_undo_button')));
    await tester.pumpAndSettle();
    await _settle(tester);
    var restored = await tester.runAsync(() async {
      final blocks = await DatabaseHelper.instance.getBlocksForStructure(
        structureId,
      );
      final layers = await DatabaseHelper.instance.getSurfaceLayersForTarget(
        'structure_block',
        blockId,
      );
      return (block: blocks.single, layers: layers);
    });
    expect(restored!.block.imagePath, base.path);
    expect(restored.layers, hasLength(1));

    await tester.tap(find.byKey(const Key('structure_view_toggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('structure_redo_button')));
    await tester.pumpAndSettle();
    await _settle(tester);
    await expectBaked();
    expect(tester.takeException(), isNull);
  });
}
