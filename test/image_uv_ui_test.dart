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
import 'package:ske/screens/room_screen.dart';
import 'package:ske/screens/structure_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _png1x1 =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk'
    '+A8AAQUBAScY42YAAAAASUVORK5CYII=';

File _writePng() {
  final dir = Directory.systemTemp.createTempSync('ske_uv_ui_');
  final file = File('${dir.path}/face.png');
  file.writeAsBytesSync(base64Decode(_png1x1));
  addTearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });
  return file;
}

Future<void> _settleIo(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 200)),
  );
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 150));
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
  });

  testWidgets('ajuste de imagem da face usa 44 dp e persiste em 360x640', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final image = _writePng();
    late int sceneId;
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
          name: 'Ajuste de face',
          imagePath: '',
          createdAt: DateTime.utc(2026),
          type: 'environment',
          width: 3,
          depth: 3,
          height: 2.7,
        ),
      );
      await DatabaseHelper.instance.insertScenePart(
        ScenePart(
          sceneId: sceneId,
          partType: 'piece_wall_front',
          width: 0,
          height: 0,
          imagePath: image.path,
        ),
      );
    });

    await tester.pumpWidget(MaterialApp(home: RoomScreen(sceneId: sceneId)));
    await _settleIo(tester);

    await tester.tap(find.byKey(const Key('dress_mode_button')));
    await tester.pump();
    await tester.tapAt(tester.getCenter(find.byKey(const Key('room_view'))));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dress_sheet')), findsOneWidget);
    expect(find.byKey(const Key('dress_adjust_button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('dress_adjust_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dress_uv_sheet')), findsOneWidget);
    for (final base in const [
      'dress_uv_offset_x',
      'dress_uv_offset_y',
      'dress_uv_scale',
      'dress_uv_rotation',
    ]) {
      for (final suffix in const ['minus', 'plus']) {
        final finder = find.byKey(Key('${base}_$suffix'));
        expect(finder, findsOneWidget, reason: '${base}_$suffix');
        final size = tester.getSize(finder);
        expect(size.width, greaterThanOrEqualTo(44));
        expect(size.height, greaterThanOrEqualTo(44));
      }
    }
    expect(tester.takeException(), isNull);

    await _tapVisible(tester, find.byKey(const Key('dress_uv_fit_contain')));
    await _tapVisible(
      tester,
      find.byKey(const Key('dress_uv_offset_x_plus')),
    );
    await _tapVisible(
      tester,
      find.byKey(const Key('dress_uv_offset_x_plus')),
    );
    await _tapVisible(tester, find.byKey(const Key('dress_uv_scale_plus')));
    await _tapVisible(
      tester,
      find.byKey(const Key('dress_uv_rotation_plus')),
    );
    await _tapVisible(tester, find.byKey(const Key('dress_uv_apply')));
    await tester.pumpAndSettle();
    await _settleIo(tester);

    final part = await tester.runAsync(() async {
      final parts = await DatabaseHelper.instance.getScenePartsForScene(
        sceneId,
      );
      return parts.singleWhere((p) => p.partType == 'piece_wall_front');
    });
    expect(part!.imageAdjustment.fitMode, 'contain');
    expect(part.imageAdjustment.offsetX, closeTo(0.1, 0.001));
    expect(part.imageAdjustment.scale, closeTo(1.1, 0.001));
    expect(part.imageAdjustment.rotationDeg, closeTo(15, 0.001));
    expect(find.textContaining('Ajuste de imagem salvo'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('forma ajusta UV em 360x640 e persiste no bloco', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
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
        Structure(name: 'UV forma', createdAt: now, updatedAt: now),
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
        ),
      );
    });

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [FlutterQuillLocalizations.delegate],
        home: StructureScreen(structureId: structureId),
      ),
    );
    await _settleIo(tester);
    await tester.tap(find.byKey(Key('block_menu_$blockId')));
    await tester.pumpAndSettle();
    await _tapVisible(
      tester,
      find.byKey(const Key('structure_edit_block_button')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('structure_block_edit_sheet')), findsOneWidget);

    for (final base in const [
      'shape_uv_offset_x',
      'shape_uv_offset_y',
      'shape_uv_scale',
      'shape_uv_rotation',
    ]) {
      for (final suffix in const ['minus', 'plus']) {
        final finder = find.byKey(Key('${base}_$suffix'));
        expect(finder, findsOneWidget, reason: '${base}_$suffix');
        final size = tester.getSize(finder);
        expect(size.width, greaterThanOrEqualTo(44), reason: '${base}_$suffix');
        expect(size.height, greaterThanOrEqualTo(44), reason: '${base}_$suffix');
      }
    }
    expect(tester.takeException(), isNull);

    await _tapVisible(tester, find.byKey(const Key('shape_uv_fit_tile')));
    await _tapVisible(
      tester,
      find.byKey(const Key('shape_uv_offset_x_plus')),
    );
    await _tapVisible(
      tester,
      find.byKey(const Key('shape_uv_offset_y_minus')),
    );
    await _tapVisible(tester, find.byKey(const Key('shape_uv_scale_plus')));
    await _tapVisible(
      tester,
      find.byKey(const Key('shape_uv_rotation_plus')),
    );
    await _tapVisible(
      tester,
      find.byKey(const Key('shape_uv_rotation_plus')),
    );
    await _tapVisible(tester, find.byKey(const Key('shape_save_button')));
    await tester.pumpAndSettle();
    await _settleIo(tester);

    final block = await tester.runAsync(() async {
      final blocks = await DatabaseHelper.instance.getBlocksForStructure(
        structureId,
      );
      return blocks.single;
    });
    expect(block!.imageAdjustment.fitMode, 'tile');
    expect(block.imageAdjustment.offsetX, closeTo(0.05, 0.001));
    expect(block.imageAdjustment.offsetY, closeTo(-0.05, 0.001));
    expect(block.imageAdjustment.scale, closeTo(1.1, 0.001));
    expect(block.imageAdjustment.rotationDeg, closeTo(30, 0.001));
    expect(tester.takeException(), isNull);
  });
}
