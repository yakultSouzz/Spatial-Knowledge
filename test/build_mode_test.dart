import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/geometry/block_snap.dart';
import 'package:ske/geometry/orbit_camera.dart';
import 'package:ske/models/structure.dart';
import 'package:ske/models/structure_block.dart';
import 'package:ske/screens/structure_screen.dart';
import 'package:ske/widgets/structure_3d_view.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _settleDb(WidgetTester tester, {int ms = 300}) async {
  for (var round = 0; round < 5; round++) {
    await tester.runAsync(() async {
      await Future<void>.delayed(Duration(milliseconds: ms));
    });
    await tester.pump();
  }
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _tapAt(WidgetTester tester, Offset globalPoint) async {
  await tester.tapAt(globalPoint);
  await tester.pumpAndSettle();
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
    for (final scene in await DatabaseHelper.instance.getAllScenes()) {
      if (scene.type == 'environment') {
        await DatabaseHelper.instance.deleteScene(scene.id!);
      }
    }
  });

  testWidgets('modo construir adiciona caixa encaixada na face', (tester) async {
    late int structureId;
    late int blockId;
    await tester.runAsync(() async {
      final now = DateTime.now();
      structureId = await DatabaseHelper.instance.insertStructure(
        Structure(name: 'Torre', createdAt: now, updatedAt: now),
      );
      blockId = await DatabaseHelper.instance.insertStructureBlock(
        StructureBlock(
          structureId: structureId,
          shape: 'box',
          label: 'Base',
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
      const MaterialApp(
        localizationsDelegates: [FlutterQuillLocalizations.delegate],
        home: Scaffold(body: SizedBox.shrink()),
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [FlutterQuillLocalizations.delegate],
        home: StructureScreen(structureId: structureId),
      ),
    );
    await _settleDb(tester, ms: 500);

    await tester.tap(find.byKey(const Key('structure_build_toggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('build_mode_hint')), findsOneWidget);

    // Select block by tapping center of 3D view.
    final viewFinder = find.byKey(const Key('structure_3d_view'));
    expect(viewFinder, findsOneWidget);
    final viewTopLeft = tester.getTopLeft(viewFinder);
    final viewSize = tester.getSize(viewFinder);
    final viewWidget = tester.widget<Structure3DView>(find.byType(Structure3DView));
    final camera = viewWidget.camera;
    final focal = structureFocalFor(viewSize);

    // tap block center to select
    final blockCenter = camera.project(const Vec3(0, 1.5, 0), viewSize, focal)!;
    await _tapAt(tester, viewTopLeft + blockCenter);

    // now tap east face center
    final eastCenter = camera.project(const Vec3(2, 1.5, 0), viewSize, focal)!;
    await _tapAt(tester, viewTopLeft + eastCenter);
    expect(find.byKey(const Key('build_face_sheet')), findsOneWidget);

    await _tapVisible(tester, find.byKey(const Key('build_shape_box')));
    // shape form opens
    expect(find.byKey(const Key('structure_block_edit_sheet')), findsOneWidget);
    await _tapVisible(tester, find.byKey(const Key('shape_save_button')));
    await _settleDb(tester, ms: 500);

    await tester.runAsync(() async {
      final blocks = await DatabaseHelper.instance.getBlocksForStructure(structureId);
      expect(blocks.length, 2);
      final added = blocks.firstWhere((b) => b.id != blockId);
      // east face of 4-wide block at origin: new 3-wide block center at 2+1.5=3.5
      expect(added.posX, closeTo(3.5, 0.001));
      expect(added.posY, closeTo(0.0, 0.001));
      expect(added.posZ, closeTo(0.0, 0.001));
      expect(added.rotY, closeTo(0.0, 0.001));
    });
  });

  testWidgets('snap recusa sobreposição e modo desligado mantém folha antiga', (tester) async {
    // Regra de negócio: snap em espaço ocupado não cria bloco.
    final a = StructureBlock(
      id: 1, structureId: 1, shape: 'box',
      posX: 0, posY: 0, posZ: 0, sizeW: 4, sizeD: 4, sizeH: 3,
    );
    final b = StructureBlock(
      id: 2, structureId: 1, shape: 'box',
      posX: 0, posY: 0, posZ: 4, sizeW: 4, sizeD: 4, sizeH: 3,
    );
    final snap = snapNewBlock(ofBlock: a, face: BlockFace.south, newSize: (w: 4.0, d: 4.0, h: 3.0));
    expect(snap, isNotNull);
    final candidate = candidateBlock(
      structureId: 1, shape: 'box', snap: snap!, sizeW: 4, sizeD: 4, sizeH: 3,
    );
    expect(overlapsAny(candidate, [a, b]), isTrue);

    // UI: sem modo construir, tocar bloco abre folha normal.
    late int structureId;
    await tester.runAsync(() async {
      final now = DateTime.now();
      structureId = await DatabaseHelper.instance.insertStructure(
        Structure(name: 'Torre2', createdAt: now, updatedAt: now),
      );
      await DatabaseHelper.instance.insertStructureBlock(a.copyWith(structureId: structureId, id: null));
      await DatabaseHelper.instance.insertStructureBlock(b.copyWith(structureId: structureId, id: null));
    });
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [FlutterQuillLocalizations.delegate],
        home: StructureScreen(structureId: structureId),
      ),
    );
    await _settleDb(tester, ms: 500);
    // Força vista Fora.
    await tester.tap(find.byKey(const Key('structure_view_toggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('structure_view_toggle_option')));
    await tester.pumpAndSettle();

    final viewFinder = find.byKey(const Key('structure_3d_view'));
    final viewTopLeft = tester.getTopLeft(viewFinder);
    final viewSize = tester.getSize(viewFinder);
    final viewWidget = tester.widget<Structure3DView>(find.byType(Structure3DView));
    final camera = viewWidget.camera;
    final focal = structureFocalFor(viewSize);
    final northCenter = camera.project(const Vec3(0, 1.5, -2), viewSize, focal)!;
    await _tapAt(tester, viewTopLeft + northCenter);
    expect(find.byKey(const Key('structure_block_sheet')), findsOneWidget);
    await tester.runAsync(() async {
      final blocks = await DatabaseHelper.instance.getBlocksForStructure(structureId);
      expect(blocks.length, 2);
    });
  });
}
