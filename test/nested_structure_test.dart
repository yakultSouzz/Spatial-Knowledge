import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/geometry/orbit_camera.dart';
import 'package:ske/models/structure.dart';
import 'package:ske/models/structure_block.dart';
import 'package:ske/screens/structure_screen.dart';
import 'package:ske/widgets/structure_3d_view.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _settle(WidgetTester tester, {int ms = 300}) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(() async {
      await Future<void>.delayed(Duration(milliseconds: ms ~/ 3));
    });
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 200));
}

Future<void> _tapAt(WidgetTester tester, Offset globalPoint) async {
  await tester.tapAt(globalPoint);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 200));
}

void main() {
  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await DatabaseHelper.instance.initDb(databasePath: inMemoryDatabasePath);
  });

  setUp(() async {
    for (final structure in await DatabaseHelper.instance.getAllStructures()) {
      await DatabaseHelper.instance.deleteStructure(structure.id!);
    }
  });

  test('excluir estrutura alvo limpa vinculos dos blocos', () async {
    final now = DateTime.now();
    final originId = await DatabaseHelper.instance.insertStructure(
      Structure(name: 'Origem', createdAt: now, updatedAt: now),
    );
    final targetId = await DatabaseHelper.instance.insertStructure(
      Structure(name: 'Destino', createdAt: now, updatedAt: now),
    );
    final blockId = await DatabaseHelper.instance.insertStructureBlock(
      StructureBlock(
        structureId: originId,
        shape: 'box',
        linkKind: 'structure',
        linkedStructureId: targetId,
      ),
    );

    await DatabaseHelper.instance.deleteStructure(targetId);

    final block = (await DatabaseHelper.instance.getBlocksForStructure(
      originId,
    )).single;
    expect(block.id, blockId);
    expect(block.linkKind, isNull);
    expect(block.linkedStructureId, isNull);
  });

  testWidgets(
    'vincula bloco e abre estrutura alvo preservando estado em 360x640',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      late int originId;
      late int targetId;
      late int blockId;
      await tester.runAsync(() async {
        final now = DateTime.now();
        originId = await DatabaseHelper.instance.insertStructure(
          Structure(name: 'A Origem', createdAt: now, updatedAt: now),
        );
        targetId = await DatabaseHelper.instance.insertStructure(
          Structure(name: 'Z Alvo', createdAt: now, updatedAt: now),
        );
        blockId = await DatabaseHelper.instance.insertStructureBlock(
          StructureBlock(
            structureId: originId,
            shape: 'box',
            label: 'Portal',
            posX: 0,
            posY: 0,
            posZ: 0,
            sizeW: 4,
            sizeD: 4,
            sizeH: 3,
            sortOrder: 0,
          ),
        );
        await DatabaseHelper.instance.insertStructureBlock(
          StructureBlock(
            structureId: targetId,
            shape: 'box',
            label: 'Núcleo',
            posX: 0,
            posY: 0,
            posZ: 0,
            sizeW: 4,
            sizeD: 4,
            sizeH: 3,
            sortOrder: 0,
          ),
        );
      });

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [FlutterQuillLocalizations.delegate],
          home: StructureScreen(structureId: originId),
        ),
      );
      await _settle(tester, ms: 500);

      await _tap(tester, find.byKey(const Key('structure_build_toggle')));
      await _settle(tester);
      await _tap(tester, find.byKey(const Key('structure_build_toggle')));
      await _settle(tester);

      final viewFinder = find.byKey(const Key('structure_3d_view'));
      expect(viewFinder, findsOneWidget);
      var topLeft = tester.getTopLeft(viewFinder);
      var viewSize = tester.getSize(viewFinder);
      var viewWidget = tester.widget<Structure3DView>(
        find.byType(Structure3DView),
      );
      final focal = structureFocalFor(viewSize);
      final center = viewWidget.camera.project(
        const Vec3(0, 1.5, 0),
        viewSize,
        focal,
      )!;
      await _tapAt(tester, topLeft + center);
      await _settle(tester);
      expect(find.byKey(const Key('structure_block_sheet')), findsOneWidget);

      await _tap(tester, find.byKey(const Key('structure_edit_block_button')));
      await _settle(tester);
      expect(find.byKey(const Key('structure_block_edit_sheet')), findsOneWidget);
      expect(find.byKey(const Key('block_link_kind_selector')), findsOneWidget);
      expect(find.byKey(const Key('block_link_target_selector')), findsNothing);
      expect(tester.takeException(), isNull);

      await _tap(tester, find.byKey(const Key('block_link_kind_structure')));
      await _settle(tester);
      expect(find.byKey(const Key('block_link_target_selector')), findsOneWidget);
      expect(tester.takeException(), isNull);

      await _tap(tester, find.byKey(const Key('shape_save_button')));
      await _settle(tester, ms: 500);

      late StructureBlock saved;
      await tester.runAsync(() async {
        saved = (await DatabaseHelper.instance.getBlocksForStructure(originId))
            .single;
      });
      expect(saved.id, blockId);
      expect(saved.linkKind, 'structure');
      expect(saved.linkedStructureId, targetId);

      final beforeView = tester.widget<Structure3DView>(
        find.byType(Structure3DView),
      );
      final cameraBefore = beforeView.camera;
      expect(beforeView.selectedBlockId, blockId);

      topLeft = tester.getTopLeft(viewFinder);
      viewSize = tester.getSize(viewFinder);
      viewWidget = tester.widget<Structure3DView>(find.byType(Structure3DView));
      final centerAgain = viewWidget.camera.project(
        const Vec3(0, 1.5, 0),
        viewSize,
        structureFocalFor(viewSize),
      )!;
      await _tapAt(tester, topLeft + centerAgain);
      await _settle(tester);
      expect(find.byKey(const Key('structure_block_sheet')), findsOneWidget);
      final openLink = find.byKey(const Key('structure_open_link_button'));
      expect(openLink, findsOneWidget);
      expect(tester.getSize(openLink).height, greaterThanOrEqualTo(44));

      await _tap(tester, openLink);
      await _settle(tester, ms: 500);
      expect(find.text('Z Alvo'), findsOneWidget);
      expect(find.text('Núcleo'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pageBack();
      await _settle(tester, ms: 500);
      expect(find.text('A Origem'), findsOneWidget);

      final afterView = tester.widget<Structure3DView>(
        find.byType(Structure3DView),
      );
      expect(afterView.camera.yaw, closeTo(cameraBefore.yaw, 1e-9));
      expect(afterView.camera.pitch, closeTo(cameraBefore.pitch, 1e-9));
      expect(afterView.camera.distance, closeTo(cameraBefore.distance, 1e-9));
      expect(afterView.selectedBlockId, blockId);
      expect(tester.takeException(), isNull);
    },
  );
}
