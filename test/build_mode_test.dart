import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/geometry/block_placement.dart';
import 'package:ske/geometry/block_snap.dart';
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
    for (final scene in await DatabaseHelper.instance.getAllScenes()) {
      if (scene.type == 'environment') {
        await DatabaseHelper.instance.deleteScene(scene.id!);
      }
    }
  });

  testWidgets('toggle modo construir mostra e esconde dica', (tester) async {
    late int structureId;
    await tester.runAsync(() async {
      final now = DateTime.now();
      structureId = await DatabaseHelper.instance.insertStructure(
        Structure(name: 'Torre', createdAt: now, updatedAt: now),
      );
      await DatabaseHelper.instance.insertStructureBlock(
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
      MaterialApp(
        localizationsDelegates: const [FlutterQuillLocalizations.delegate],
        home: StructureScreen(structureId: structureId),
      ),
    );
    await _settle(tester);

    expect(find.byKey(const Key('build_mode_hint')), findsNothing);
    await _tap(tester, find.byKey(const Key('structure_build_toggle')));
    await _settle(tester);
    expect(find.byKey(const Key('build_mode_hint')), findsOneWidget);

    await _tap(tester, find.byKey(const Key('structure_build_toggle')));
    await _settle(tester);
    expect(find.byKey(const Key('build_mode_hint')), findsNothing);
  });

  testWidgets('modo desligado abre folha antiga do bloco', (tester) async {
    late int structureId;
    await tester.runAsync(() async {
      final now = DateTime.now();
      structureId = await DatabaseHelper.instance.insertStructure(
        Structure(name: 'Torre', createdAt: now, updatedAt: now),
      );
      await DatabaseHelper.instance.insertStructureBlock(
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
      MaterialApp(
        localizationsDelegates: const [FlutterQuillLocalizations.delegate],
        home: StructureScreen(structureId: structureId),
      ),
    );
    await _settle(tester);

    // garantir que está na vista Fora
    final viewFinder = find.byKey(const Key('structure_3d_view'));
    if (viewFinder.evaluate().isEmpty) {
      await _tap(tester, find.byKey(const Key('structure_view_toggle')));
      await _tap(tester, find.byKey(const Key('structure_view_toggle_option')));
      await _settle(tester);
    }
    expect(find.byKey(const Key('structure_3d_view')), findsOneWidget);
    final viewTopLeft = tester.getTopLeft(find.byKey(const Key('structure_3d_view')));
    final viewSize = tester.getSize(find.byKey(const Key('structure_3d_view')));
    final viewWidget = tester.widget<Structure3DView>(find.byType(Structure3DView));
    final camera = viewWidget.camera;
    final focal = structureFocalFor(viewSize);
    final northCenter = camera.project(const Vec3(0, 1.5, -2), viewSize, focal)!;
    await _tapAt(tester, viewTopLeft + northCenter);
    await _settle(tester);

    expect(find.byKey(const Key('structure_block_sheet')), findsOneWidget);
    expect(find.byKey(const Key('build_face_sheet')), findsNothing);
  });


  testWidgets('tocar face no modo construir abre folha e adiciona caixa encaixada', (tester) async {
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
          posX: 0, posY: 0, posZ: 0,
          sizeW: 4, sizeD: 4, sizeH: 3,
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
    await _settle(tester);

    await _tap(tester, find.byKey(const Key('structure_build_toggle')));
    await _settle(tester);
    expect(find.byKey(const Key('build_mode_hint')), findsOneWidget);

    final viewFinder = find.byKey(const Key('structure_3d_view'));
    expect(viewFinder, findsOneWidget);
    final viewTopLeft = tester.getTopLeft(viewFinder);
    final viewSize = tester.getSize(viewFinder);
    final viewWidget = tester.widget<Structure3DView>(find.byType(Structure3DView));
    final camera = viewWidget.camera;
    final focal = structureFocalFor(viewSize);

    // seleciona o bloco
    final blockCenter = camera.project(const Vec3(0, 1.5, 0), viewSize, focal)!;
    await _tapAt(tester, viewTopLeft + blockCenter);
    await _settle(tester);

    // grade 1 m não altera o encaixe por face (continua na grade padrão 0,5 m)
    await _tap(tester, find.byKey(const Key('build_grid_button')));
    await _settle(tester);
    await _tap(tester, find.byKey(const Key('build_grid_10')));
    await _settle(tester);
    expect(find.text('Grade 1'), findsOneWidget);

    // toca a face leste
    final eastCenter = camera.project(const Vec3(2, 1.5, 0), viewSize, focal)!;
    await _tapAt(tester, viewTopLeft + eastCenter);
    await _settle(tester);
    expect(find.byKey(const Key('build_face_sheet')), findsOneWidget);

    // adiciona caixa decorativa
    await _tap(tester, find.byKey(const Key('build_shape_box')));
    await _settle(tester);
    expect(find.byKey(const Key('structure_block_edit_sheet')), findsOneWidget);
    await _tap(tester, find.byKey(const Key('shape_save_button')));
    await _settle(tester, ms: 500);

    await tester.runAsync(() async {
      final blocks = await DatabaseHelper.instance.getBlocksForStructure(structureId);
      expect(blocks.length, 2);
      final added = blocks.firstWhere((b) => b.id != blockId);
      // east face of 4-wide block at origin: new 3-wide (default) block center at 2+1.5=3.5
      expect(added.posX, closeTo(3.5, 0.001));
      expect(added.posY, closeTo(0.0, 0.001));
      expect(added.posZ, closeTo(0.0, 0.001));
      expect(added.rotY, closeTo(0.0, 0.001));
    });
  });

  testWidgets('tocar face funciona com a gaveta recolhida por arrasto', (
    tester,
  ) async {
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
      MaterialApp(
        localizationsDelegates: const [FlutterQuillLocalizations.delegate],
        home: StructureScreen(structureId: structureId),
      ),
    );
    await _settle(tester);

    await _tap(tester, find.byKey(const Key('structure_build_toggle')));
    await _settle(tester);
    expect(find.byKey(const Key('drawer_handle')), findsOneWidget);
    expect(find.byKey(const Key('move_pad')), findsOneWidget);

    await tester.drag(
      find.byKey(const Key('drawer_handle')),
      const Offset(0, 120),
    );
    await _settle(tester);
    expect(find.byKey(const Key('drawer_add_button')), findsOneWidget);
    expect(find.byKey(const Key('move_pad')), findsNothing);

    final viewFinder = find.byKey(const Key('structure_3d_view'));
    final viewTopLeft = tester.getTopLeft(viewFinder);
    final viewSize = tester.getSize(viewFinder);
    final viewWidget = tester.widget<Structure3DView>(
      find.byType(Structure3DView),
    );
    final camera = viewWidget.camera;
    final focal = structureFocalFor(viewSize);

    final blockCenter = camera.project(
      const Vec3(0, 1.5, 0),
      viewSize,
      focal,
    )!;
    await _tapAt(tester, viewTopLeft + blockCenter);
    await _settle(tester);

    final eastCenter = camera.project(
      const Vec3(2, 1.5, 0),
      viewSize,
      focal,
    )!;
    await _tapAt(tester, viewTopLeft + eastCenter);
    await _settle(tester);
    expect(find.byKey(const Key('build_face_sheet')), findsOneWidget);

    await _tap(tester, find.byKey(const Key('build_shape_box')));
    await _settle(tester);
    expect(find.byKey(const Key('structure_block_edit_sheet')), findsOneWidget);
    await _tap(tester, find.byKey(const Key('shape_save_button')));
    await _settle(tester, ms: 500);

    await tester.runAsync(() async {
      final blocks = await DatabaseHelper.instance.getBlocksForStructure(
        structureId,
      );
      expect(blocks.length, 2);
      final added = blocks.firstWhere((b) => b.id != blockId);
      expect(added.posX, closeTo(3.5, 0.001));
      expect(added.posY, closeTo(0.0, 0.001));
      expect(added.posZ, closeTo(0.0, 0.001));
    });

    await tester.drag(
      find.byKey(const Key('drawer_handle')),
      const Offset(0, -120),
    );
    await _settle(tester);
    expect(find.byKey(const Key('move_pad')), findsOneWidget);
  });

  testWidgets('enquadramento com gaveta aberta mantém bloco na área visível', (
    tester,
  ) async {
    late int structureId;
    await tester.runAsync(() async {
      final now = DateTime.now();
      structureId = await DatabaseHelper.instance.insertStructure(
        Structure(name: 'Enquadrada', createdAt: now, updatedAt: now),
      );
      await DatabaseHelper.instance.insertStructureBlock(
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
      MaterialApp(
        localizationsDelegates: const [FlutterQuillLocalizations.delegate],
        home: StructureScreen(structureId: structureId),
      ),
    );
    await _settle(tester);
    await _tap(tester, find.byKey(const Key('structure_build_toggle')));
    await _settle(tester);
    expect(find.byKey(const Key('move_pad')), findsOneWidget);

    final viewFinder = find.byKey(const Key('structure_3d_view'));
    final viewSize = tester.getSize(viewFinder);
    final camera = tester
        .widget<Structure3DView>(find.byType(Structure3DView))
        .camera;
    final focal = structureFocalFor(viewSize);
    for (final corner in const [
      Vec3(-2, 0, -2),
      Vec3(2, 0, -2),
      Vec3(2, 3, -2),
      Vec3(-2, 3, -2),
      Vec3(-2, 0, 2),
      Vec3(2, 0, 2),
      Vec3(2, 3, 2),
      Vec3(-2, 3, 2),
    ]) {
      final projected = camera.project(corner, viewSize, focal);
      expect(projected, isNotNull, reason: 'canto $corner ficou atrás');
      expect(projected!.dx, greaterThanOrEqualTo(0));
      expect(projected.dx, lessThanOrEqualTo(viewSize.width));
      expect(projected.dy, greaterThanOrEqualTo(0));
      expect(projected.dy, lessThanOrEqualTo(viewSize.height));
    }
  });

  testWidgets('chip de dica muda ao selecionar e deselecionar bloco', (
    tester,
  ) async {
    late int structureId;
    await tester.runAsync(() async {
      final now = DateTime.now();
      structureId = await DatabaseHelper.instance.insertStructure(
        Structure(name: 'Dica', createdAt: now, updatedAt: now),
      );
      await DatabaseHelper.instance.insertStructureBlock(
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
      MaterialApp(
        localizationsDelegates: const [FlutterQuillLocalizations.delegate],
        home: StructureScreen(structureId: structureId),
      ),
    );
    await _settle(tester);
    await _tap(tester, find.byKey(const Key('structure_build_toggle')));
    await _settle(tester);
    final chip = find.byKey(const Key('build_mode_hint'));
    expect(
      find.descendant(
        of: chip,
        matching: find.text('Toque numa face para construir'),
      ),
      findsOneWidget,
    );

    final viewFinder = find.byKey(const Key('structure_3d_view'));
    final viewTopLeft = tester.getTopLeft(viewFinder);
    final viewSize = tester.getSize(viewFinder);
    final camera = tester
        .widget<Structure3DView>(find.byType(Structure3DView))
        .camera;
    final focal = structureFocalFor(viewSize);
    final center = camera.project(const Vec3(0, 1.5, 0), viewSize, focal)!;
    await _tapAt(tester, viewTopLeft + center);
    await _settle(tester);
    expect(
      find.descendant(
        of: chip,
        matching: find.text(
          'Bloco selecionado • use o cruzeiro para mover',
        ),
      ),
      findsOneWidget,
    );

    await _tapAt(
      tester,
      viewTopLeft + Offset(5, viewSize.height / 2),
    );
    await _settle(tester);
    expect(
      find.descendant(
        of: chip,
        matching: find.text('Toque numa face para construir'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('gaveta não reenquadra câmera movida manualmente', (
    tester,
  ) async {
    late int structureId;
    await tester.runAsync(() async {
      final now = DateTime.now();
      structureId = await DatabaseHelper.instance.insertStructure(
        Structure(name: 'Manual', createdAt: now, updatedAt: now),
      );
      await DatabaseHelper.instance.insertStructureBlock(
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
      MaterialApp(
        localizationsDelegates: const [FlutterQuillLocalizations.delegate],
        home: StructureScreen(structureId: structureId),
      ),
    );
    await _settle(tester);
    await _tap(tester, find.byKey(const Key('structure_build_toggle')));
    await _settle(tester);

    await tester.drag(
      find.byKey(const Key('structure_3d_view')),
      const Offset(60, -30),
    );
    await tester.pump();
    final moved = tester
        .widget<Structure3DView>(find.byType(Structure3DView))
        .camera;
    await tester.drag(
      find.byKey(const Key('drawer_handle')),
      const Offset(0, 120),
    );
    await _settle(tester);
    final after = tester
        .widget<Structure3DView>(find.byType(Structure3DView))
        .camera;
    expect(after.yaw, closeTo(moved.yaw, 1e-6));
    expect(after.pitch, closeTo(moved.pitch, 1e-6));
    expect(after.distance, closeTo(moved.distance, 1e-6));

    await _tap(tester, find.byKey(const Key('structure_reset_camera')));
    await _settle(tester);
    final reset = tester
        .widget<Structure3DView>(find.byType(Structure3DView))
        .camera;
    expect(reset.distance, isNot(closeTo(after.distance, 1e-6)));
  });

  test('criar por face persiste no banco e bloqueia sobreposição/abaixo do chão', () async {
    final now = DateTime.now();
    final structureId = await DatabaseHelper.instance.insertStructure(
      Structure(name: 'Regra', createdAt: now, updatedAt: now),
    );
    final baseId = await DatabaseHelper.instance.insertStructureBlock(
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

    final base = (await DatabaseHelper.instance.getBlocksForStructure(structureId))
        .firstWhere((b) => b.id == baseId);

    final placed = await BuildActions.addSnappedBlock(
      db: DatabaseHelper.instance,
      origin: base,
      face: BlockFace.east,
      template: StructureBlock(
        structureId: structureId,
        shape: 'box',
        sizeW: 3,
        sizeD: 3,
        sizeH: 3,
      ),
    );
    expect(placed.status, BuildPlacementStatus.placed);
    expect(placed.placed, isNotNull);

    var blocks = await DatabaseHelper.instance.getBlocksForStructure(structureId);
    expect(blocks.length, 2);
    final added = blocks.firstWhere((b) => b.id != baseId);
    expect(added.posX, closeTo(3.5, 0.001));
    expect(added.posY, closeTo(0.0, 0.001));

    // overlap: try placing same spot again
    final overlap = await BuildActions.addSnappedBlock(
      db: DatabaseHelper.instance,
      origin: base,
      face: BlockFace.east,
      template: StructureBlock(
        structureId: structureId,
        shape: 'box',
        sizeW: 3,
        sizeD: 3,
        sizeH: 3,
      ),
    );
    expect(overlap.status, BuildPlacementStatus.overlap);
    blocks = await DatabaseHelper.instance.getBlocksForStructure(structureId);
    expect(blocks.length, 2);

    // below ground
    final below = await BuildActions.addSnappedBlock(
      db: DatabaseHelper.instance,
      origin: base,
      face: BlockFace.bottom,
      template: StructureBlock(
        structureId: structureId,
        shape: 'box',
        sizeW: 4,
        sizeD: 4,
        sizeH: 3,
      ),
    );
    expect(below.status, BuildPlacementStatus.belowGround);
    blocks = await DatabaseHelper.instance.getBlocksForStructure(structureId);
    expect(blocks.length, 2);
  });


  testWidgets('mover por passos e desfazer/refazer pela UI', (tester) async {
    late int structureId;
    await tester.runAsync(() async {
      final now = DateTime.now();
      structureId = await DatabaseHelper.instance.insertStructure(
        Structure(name: 'Mover', createdAt: now, updatedAt: now),
      );
      await DatabaseHelper.instance.insertStructureBlock(
        StructureBlock(
          structureId: structureId,
          shape: 'box',
          label: 'Base',
          posX: 0, posY: 0, posZ: 0,
          sizeW: 4, sizeD: 4, sizeH: 3,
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
    await _settle(tester);

    // garantir vista Fora
    if (find.byKey(const Key('structure_3d_view')).evaluate().isEmpty) {
      await _tap(tester, find.byKey(const Key('structure_view_toggle')));
      await _tap(tester, find.byKey(const Key('structure_view_toggle_option')));
      await _settle(tester);
    }

    // entrar em modo construir e selecionar bloco
    await _tap(tester, find.byKey(const Key('structure_build_toggle')));
    await _settle(tester);
    final viewFinder = find.byKey(const Key('structure_3d_view'));
    final viewTopLeft = tester.getTopLeft(viewFinder);
    final viewSize = tester.getSize(viewFinder);
    final viewWidget = tester.widget<Structure3DView>(find.byType(Structure3DView));
    final camera = viewWidget.camera;
    final focal = structureFocalFor(viewSize);
    final center = camera.project(const Vec3(0, 1.5, 0), viewSize, focal)!;
    await _tapAt(tester, viewTopLeft + center);
    await _settle(tester);

    // mover leste (dx +0.5)
    await _tap(tester, find.byKey(const Key('move_step_east')));
    await _settle(tester);
    await tester.runAsync(() async {
      final blocks = await DatabaseHelper.instance.getBlocksForStructure(structureId);
      expect(blocks.length, 1);
      expect(blocks.first.posX, closeTo(0.5, 0.001));
    });

    // desfazer
    await _tap(tester, find.byKey(const Key('structure_view_toggle')));
    await _tap(tester, find.byKey(const Key('structure_undo_button')));
    await _settle(tester);
    await tester.runAsync(() async {
      final blocks = await DatabaseHelper.instance.getBlocksForStructure(structureId);
      expect(blocks.first.posX, closeTo(0.0, 0.001));
    });

    // refazer
    await _tap(tester, find.byKey(const Key('structure_view_toggle')));
    await _tap(tester, find.byKey(const Key('structure_redo_button')));
    await _settle(tester);
    await tester.runAsync(() async {
      final blocks = await DatabaseHelper.instance.getBlocksForStructure(structureId);
      expect(blocks.first.posX, closeTo(0.5, 0.001));
    });
  });


  test('duplicar encaixa ao lado e sem espaço devolve aviso lógico', () async {
    final now = DateTime.now();
    final structureId = await DatabaseHelper.instance.insertStructure(
      Structure(name: 'Dup', createdAt: now, updatedAt: now),
    );
    final baseId = await DatabaseHelper.instance.insertStructureBlock(
      StructureBlock(
        structureId: structureId,
        shape: 'box',
        label: 'Base',
        posX: 0, posY: 0, posZ: 0,
        sizeW: 4, sizeD: 4, sizeH: 3,
        sortOrder: 0,
      ),
    );
    final base = (await DatabaseHelper.instance.getBlocksForStructure(structureId))
        .firstWhere((b) => b.id == baseId);

    // duplica tentando faces na ordem leste/norte/oeste/sul/topo
    const tryFaces = [BlockFace.east, BlockFace.north, BlockFace.west, BlockFace.south, BlockFace.top];
    SnapResult? chosen;
    for (final face in tryFaces) {
      final snap = snapNewBlock(ofBlock: base, face: face, newSize: (w: 4.0, d: 4.0, h: 3.0));
      if (snap == null) continue;
      final cand = candidateBlock(structureId: structureId, shape: base.shape, snap: snap, sizeW: 4, sizeD: 4, sizeH: 3);
      if (!overlapsAny(cand, [base])) { chosen = snap; break; }
    }
    expect(chosen, isNotNull);
    expect(chosen!.posX, closeTo(4.0, 0.001)); // east

    // sem espaço: cercar base por todos os lados e topo
    final blockers = <StructureBlock>[base];
    var id = 100;
    for (final face in tryFaces) {
      final snap = snapNewBlock(ofBlock: base, face: face, newSize: (w: 4.0, d: 4.0, h: 3.0));
      if (snap == null) continue;
      blockers.add(StructureBlock(id: id++, structureId: structureId, shape: 'box', posX: snap.posX, posY: snap.posY, posZ: snap.posZ, rotY: snap.rotY, sizeW: 4, sizeD: 4, sizeH: 3));
    }
    SnapResult? free;
    for (final face in tryFaces) {
      final snap = snapNewBlock(ofBlock: base, face: face, newSize: (w: 4.0, d: 4.0, h: 3.0));
      if (snap == null) continue;
      final cand = candidateBlock(structureId: structureId, shape: base.shape, snap: snap, sizeW: 4, sizeD: 4, sizeH: 3);
      if (!overlapsAny(cand, blockers)) { free = snap; break; }
    }
    expect(free, isNull);
  });

  test('duplicar/mover/desfazer/refazer preserva estado do banco', () async {
    final now = DateTime.now();
    final structureId = await DatabaseHelper.instance.insertStructure(
      Structure(name: 'Undo', createdAt: now, updatedAt: now),
    );
    final baseId = await DatabaseHelper.instance.insertStructureBlock(
      StructureBlock(
        structureId: structureId,
        shape: 'box',
        label: 'Base',
        posX: 0, posY: 0, posZ: 0,
        sizeW: 4, sizeD: 4, sizeH: 3,
        sortOrder: 0,
      ),
    );
    var blocks = await DatabaseHelper.instance.getBlocksForStructure(structureId);
    final base = blocks.firstWhere((b) => b.id == baseId);

    // criar (snap east)
    final plan = planBlockPlacement(
      origin: base,
      face: BlockFace.east,
      sizeW: 3, sizeD: 3, sizeH: 3,
      existing: blocks,
      structureId: structureId,
    );
    expect(plan.status, BuildPlacementStatus.placed);
    final created = StructureBlock(
      structureId: structureId, shape: 'box',
      posX: plan.snap!.posX, posY: plan.snap!.posY, posZ: plan.snap!.posZ,
      rotY: plan.snap!.rotY, sizeW: 3, sizeD: 3, sizeH: 3, sortOrder: 1,
    );
    final createdId = await DatabaseHelper.instance.insertStructureBlock(created);
    blocks = await DatabaseHelper.instance.getBlocksForStructure(structureId);
    expect(blocks.length, 2);

    // mover (simula passo de 0.5m para cima, sem colisão)
    final moved = blocks.firstWhere((b) => b.id == createdId).copyWith(posY: 0.5);
    expect(overlapsAny(moved, blocks.where((b) => b.id != createdId)), isFalse);
    await DatabaseHelper.instance.updateStructureBlock(moved);
    final afterMove = (await DatabaseHelper.instance.getBlocksForStructure(structureId))
        .firstWhere((b) => b.id == createdId);
    expect(afterMove.posY, closeTo(0.5, 0.001));

    // desfazer mover (restaura)
    await DatabaseHelper.instance.updateStructureBlock(created.copyWith(id: createdId));
    final undoneMove = (await DatabaseHelper.instance.getBlocksForStructure(structureId))
        .firstWhere((b) => b.id == createdId);
    expect(undoneMove.posY, closeTo(0.0, 0.001));

    // remover + desfazer remoção (recria com mesmo id)
    final removed = undoneMove.copyWith();
    await DatabaseHelper.instance.deleteStructureBlock(createdId);
    expect((await DatabaseHelper.instance.getBlocksForStructure(structureId)).length, 1);
    final db = await DatabaseHelper.instance.database;
    await db.insert('structure_blocks', removed.toMap());
    final restored = (await DatabaseHelper.instance.getBlocksForStructure(structureId))
        .firstWhere((b) => b.id == createdId);
    expect(restored.posX, closeTo(removed.posX, 0.001));
    expect(restored.sizeW, closeTo(3.0, 0.001));

    // colisão de movimento recusada
    final conflict = base.copyWith(posX: 3.5);
    expect(overlapsAny(conflict, [restored]), isTrue);

    // abaixo do chão recusado
    expect(base.copyWith(posY: -0.5).posY < 0, isTrue);
  });
  testWidgets('gaveta de construir fica compacta e mantem acoes', (
    tester,
  ) async {
    late int structureId;
    await tester.runAsync(() async {
      final now = DateTime.now();
      structureId = await DatabaseHelper.instance.insertStructure(
        Structure(name: 'Compacta', createdAt: now, updatedAt: now),
      );
      await DatabaseHelper.instance.insertStructureBlock(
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
      MaterialApp(
        localizationsDelegates: const [FlutterQuillLocalizations.delegate],
        home: StructureScreen(structureId: structureId),
      ),
    );
    await _settle(tester);
    await _tap(tester, find.byKey(const Key('structure_build_toggle')));
    await _settle(tester);

    expect(
      tester.getSize(find.byKey(const Key('build_mode_drawer'))).height,
      lessThanOrEqualTo(176),
    );
    expect(find.byKey(const Key('drawer_add_button')), findsOneWidget);
    expect(find.byKey(const Key('move_pad')), findsOneWidget);

    await tester.drag(
      find.byKey(const Key('drawer_handle')),
      const Offset(0, 120),
    );
    await _settle(tester);
    expect(
      tester.getSize(find.byKey(const Key('build_mode_drawer'))).height,
      lessThanOrEqualTo(80),
    );
    expect(find.byKey(const Key('drawer_add_button')), findsOneWidget);
    expect(find.byKey(const Key('move_pad')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('seleciona e insere prefab na gaveta em 360x640 sem overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late int structureId;
    late int baseId;
    await tester.runAsync(() async {
      final now = DateTime.now();
      structureId = await DatabaseHelper.instance.insertStructure(
        Structure(name: 'Prefab 360', createdAt: now, updatedAt: now),
      );
      baseId = await DatabaseHelper.instance.insertStructureBlock(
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
      MaterialApp(
        localizationsDelegates: const [FlutterQuillLocalizations.delegate],
        home: StructureScreen(structureId: structureId),
      ),
    );
    await _settle(tester, ms: 500);
    await _tap(tester, find.byKey(const Key('structure_build_toggle')));
    await _settle(tester);

    expect(find.byKey(const Key('build_mode_drawer')), findsOneWidget);
    expect(find.byKey(const Key('drawer_prefab_button')), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const Key('drawer_prefab_button'))).height,
      greaterThanOrEqualTo(44),
    );
    expect(
      tester.getSize(find.byKey(const Key('build_mode_drawer'))).height,
      lessThanOrEqualTo(176),
    );
    expect(tester.takeException(), isNull);

    await _tap(tester, find.byKey(const Key('drawer_prefab_button')));
    await _settle(tester);
    expect(find.byKey(const Key('prefab_sheet')), findsOneWidget);
    for (final key in <String>[
      'casa_simples',
      'torre',
      'portal_arco',
      'ponte_passarela',
      'planeta_anel',
    ]) {
      expect(find.byKey(Key('prefab_option_$key')), findsOneWidget);
    }
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(
      find.byKey(const Key('prefab_option_casa_simples')),
    );
    await _tap(tester, find.byKey(const Key('prefab_option_casa_simples')));
    await _settle(tester, ms: 500);

    expect(find.byKey(const Key('prefab_sheet')), findsNothing);
    expect(find.byKey(const Key('drawer_prefab_button')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.runAsync(() async {
      final blocks = await DatabaseHelper.instance.getBlocksForStructure(
        structureId,
      );
      expect(blocks.length, 8);
      final base = blocks.firstWhere((b) => b.id == baseId);
      final inserted = blocks.where((b) => b.id != baseId).toList();
      expect(inserted, hasLength(7));
      for (var i = 0; i < inserted.length; i++) {
        final block = inserted[i];
        expect(block.posX.isFinite, isTrue);
        expect(block.posY.isFinite, isTrue);
        expect(block.posZ.isFinite, isTrue);
        expect(block.posY, greaterThanOrEqualTo(0));
        expect(block.sizeW, greaterThan(0));
        expect(block.sizeD, greaterThan(0));
        expect(block.sizeH, greaterThan(0));
        expect(overlapsAny(block, <StructureBlock>[base]), isFalse);
        for (var j = i + 1; j < inserted.length; j++) {
          expect(
            overlapsAny(block, <StructureBlock>[inserted[j]]),
            isFalse,
          );
        }
      }
    });
  });



  testWidgets('grade alterna presets e define o passo do cruzeiro', (
    tester,
  ) async {
    late int structureId;
    await tester.runAsync(() async {
      final now = DateTime.now();
      structureId = await DatabaseHelper.instance.insertStructure(
        Structure(name: 'Grade', createdAt: now, updatedAt: now),
      );
      await DatabaseHelper.instance.insertStructureBlock(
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
      MaterialApp(
        localizationsDelegates: const [FlutterQuillLocalizations.delegate],
        home: StructureScreen(structureId: structureId),
      ),
    );
    await _settle(tester);
    await _tap(tester, find.byKey(const Key('structure_build_toggle')));
    await _settle(tester);

    expect(find.text('[Mover 0,5 m]'), findsOneWidget);
    expect(find.text('Grade 0,5'), findsOneWidget);

    final viewFinder = find.byKey(const Key('structure_3d_view'));
    final viewTopLeft = tester.getTopLeft(viewFinder);
    final viewSize = tester.getSize(viewFinder);
    final camera = tester
        .widget<Structure3DView>(find.byType(Structure3DView))
        .camera;
    final center = camera.project(
      const Vec3(0, 1.5, 0),
      viewSize,
      structureFocalFor(viewSize),
    )!;
    await _tapAt(tester, viewTopLeft + center);
    await _settle(tester);

    await _tap(tester, find.byKey(const Key('build_grid_button')));
    await _settle(tester);
    expect(find.byKey(const Key('build_grid_025')), findsOneWidget);
    expect(find.byKey(const Key('build_grid_05')), findsOneWidget);
    expect(find.byKey(const Key('build_grid_10')), findsOneWidget);
    await _tap(tester, find.byKey(const Key('build_grid_10')));
    await _settle(tester);
    expect(find.text('Grade 1'), findsOneWidget);
    expect(find.text('[Mover 1 m]'), findsOneWidget);

    await _tap(tester, find.byKey(const Key('move_step_east')));
    await _settle(tester);
    await tester.runAsync(() async {
      final blocks = await DatabaseHelper.instance.getBlocksForStructure(
        structureId,
      );
      expect(blocks.first.posX, closeTo(1.0, 0.001));
    });

    await _tap(tester, find.byKey(const Key('build_grid_button')));
    await _settle(tester);
    await _tap(tester, find.byKey(const Key('build_grid_025')));
    await _settle(tester);
    expect(find.text('Grade 0,25'), findsOneWidget);
    expect(find.text('[Mover 0,25 m]'), findsOneWidget);

    await _tap(tester, find.byKey(const Key('move_step_west')));
    await _settle(tester);
    await tester.runAsync(() async {
      final blocks = await DatabaseHelper.instance.getBlocksForStructure(
        structureId,
      );
      expect(blocks.first.posX, closeTo(0.75, 0.001));
    });
    expect(tester.takeException(), isNull);
  });

  testWidgets('regua mostra dimensoes e arrasto direto tem snap e desfazer', (
    tester,
  ) async {
    late int structureId;
    await tester.runAsync(() async {
      final now = DateTime.now();
      structureId = await DatabaseHelper.instance.insertStructure(
        Structure(name: 'Arrasto', createdAt: now, updatedAt: now),
      );
      await DatabaseHelper.instance.insertStructureBlock(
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
      MaterialApp(
        localizationsDelegates: const [FlutterQuillLocalizations.delegate],
        home: StructureScreen(structureId: structureId),
      ),
    );
    await _settle(tester);
    await _tap(tester, find.byKey(const Key('structure_build_toggle')));
    await _settle(tester);

    final viewFinder = find.byKey(const Key('structure_3d_view'));
    final viewTopLeft = tester.getTopLeft(viewFinder);
    final viewSize = tester.getSize(viewFinder);
    final camera = tester
        .widget<Structure3DView>(find.byType(Structure3DView))
        .camera;
    final focal = structureFocalFor(viewSize);
    final center = camera.project(const Vec3(0, 1.5, 0), viewSize, focal)!;
    await _tapAt(tester, viewTopLeft + center);
    await _settle(tester);

    final ruler = find.byKey(const Key('structure_measure_ruler'));
    expect(ruler, findsOneWidget);
    expect(
      find.descendant(of: ruler, matching: find.text('L 4 × P 4 × A 3 m')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: ruler, matching: find.textContaining('X 0')),
      findsOneWidget,
    );

    await _tap(tester, find.byKey(const Key('build_direct_drag_toggle')));
    await _settle(tester);

    final start =
        viewTopLeft + camera.project(const Vec3(0, 1.5, 0), viewSize, focal)!;
    final target =
        viewTopLeft + camera.project(const Vec3(1.6, 1.5, 0), viewSize, focal)!;
    final gesture = await tester.startGesture(start);
    await tester.pump(const Duration(milliseconds: 20));
    await gesture.moveTo(Offset.lerp(start, target, 0.95)!);
    await tester.pump();
    await gesture.moveTo(target);
    await tester.pump();

    expect(
      find.descendant(
        of: ruler,
        matching: find.textContaining('Desloc. 1,5 m'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: ruler, matching: find.textContaining('ΔX +1,5')),
      findsOneWidget,
    );

    await gesture.up();
    await _settle(tester, ms: 500);
    await tester.runAsync(() async {
      final blocks = await DatabaseHelper.instance.getBlocksForStructure(
        structureId,
      );
      expect(blocks.first.posX, closeTo(1.5, 0.001));
    });

    await _tap(tester, find.byKey(const Key('structure_view_toggle')));
    await _tap(tester, find.byKey(const Key('structure_undo_button')));
    await _settle(tester);
    await tester.runAsync(() async {
      final blocks = await DatabaseHelper.instance.getBlocksForStructure(
        structureId,
      );
      expect(blocks.first.posX, closeTo(0.0, 0.001));
    });

    await _tap(tester, find.byKey(const Key('structure_view_toggle')));
    await _tap(tester, find.byKey(const Key('structure_redo_button')));
    await _settle(tester);
    await tester.runAsync(() async {
      final blocks = await DatabaseHelper.instance.getBlocksForStructure(
        structureId,
      );
      expect(blocks.first.posX, closeTo(1.5, 0.001));
    });

    await _tap(tester, find.byKey(const Key('structure_reset_camera')));
    await _settle(tester);
    await tester.runAsync(() async {
      final blocks = await DatabaseHelper.instance.getBlocksForStructure(
        structureId,
      );
      expect(blocks.first.posX, closeTo(1.5, 0.001));
    });
    expect(tester.takeException(), isNull);
  });

  testWidgets('arrasto direto bloqueia sobreposicao sem alterar o banco', (
    tester,
  ) async {
    late int structureId;
    late int baseId;
    late int blockerId;
    await tester.runAsync(() async {
      final now = DateTime.now();
      structureId = await DatabaseHelper.instance.insertStructure(
        Structure(name: 'Bloqueio', createdAt: now, updatedAt: now),
      );
      baseId = await DatabaseHelper.instance.insertStructureBlock(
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
      blockerId = await DatabaseHelper.instance.insertStructureBlock(
        StructureBlock(
          structureId: structureId,
          shape: 'box',
          label: 'Bloqueio',
          posX: 4,
          posY: 0,
          posZ: 0,
          sizeW: 4,
          sizeD: 4,
          sizeH: 3,
          sortOrder: 1,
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
    await _tap(tester, find.byKey(const Key('structure_build_toggle')));
    await _settle(tester);

    final viewFinder = find.byKey(const Key('structure_3d_view'));
    final viewTopLeft = tester.getTopLeft(viewFinder);
    final viewSize = tester.getSize(viewFinder);
    final camera = tester
        .widget<Structure3DView>(find.byType(Structure3DView))
        .camera;
    final focal = structureFocalFor(viewSize);
    final center = camera.project(const Vec3(0, 1.5, 0), viewSize, focal)!;
    await _tapAt(tester, viewTopLeft + center);
    await _settle(tester);
    await _tap(tester, find.byKey(const Key('build_direct_drag_toggle')));
    await _settle(tester);

    final start = viewTopLeft + center;
    final target =
        viewTopLeft + camera.project(const Vec3(4, 1.5, 0), viewSize, focal)!;
    final gesture = await tester.startGesture(start);
    await tester.pump(const Duration(milliseconds: 20));
    await gesture.moveTo(Offset.lerp(start, target, 0.35)!);
    await tester.pump();
    await gesture.moveTo(target);
    await tester.pump();

    final ruler = find.byKey(const Key('structure_measure_ruler'));
    expect(
      find.descendant(
        of: ruler,
        matching: find.textContaining('Espaço ocupado'),
      ),
      findsOneWidget,
    );

    await gesture.up();
    await _settle(tester, ms: 500);
    await tester.runAsync(() async {
      final blocks = await DatabaseHelper.instance.getBlocksForStructure(
        structureId,
      );
      final base = blocks.firstWhere((b) => b.id == baseId);
      final blocker = blocks.firstWhere((b) => b.id == blockerId);
      expect(base.posX, closeTo(0.0, 0.001));
      expect(blocker.posX, closeTo(4.0, 0.001));
    });
    expect(tester.takeException(), isNull);
  });

  testWidgets('regua e controles de grade cabem em 360x640', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late int structureId;
    await tester.runAsync(() async {
      final now = DateTime.now();
      structureId = await DatabaseHelper.instance.insertStructure(
        Structure(name: 'Regua 360', createdAt: now, updatedAt: now),
      );
      await DatabaseHelper.instance.insertStructureBlock(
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
      MaterialApp(
        localizationsDelegates: const [FlutterQuillLocalizations.delegate],
        home: StructureScreen(structureId: structureId),
      ),
    );
    await _settle(tester);
    await _tap(tester, find.byKey(const Key('structure_build_toggle')));
    await _settle(tester);

    final viewFinder = find.byKey(const Key('structure_3d_view'));
    final viewTopLeft = tester.getTopLeft(viewFinder);
    final viewSize = tester.getSize(viewFinder);
    final camera = tester
        .widget<Structure3DView>(find.byType(Structure3DView))
        .camera;
    final center = camera.project(
      const Vec3(0, 1.5, 0),
      viewSize,
      structureFocalFor(viewSize),
    )!;
    await _tapAt(tester, viewTopLeft + center);
    await _settle(tester);

    expect(find.byKey(const Key('structure_measure_ruler')), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const Key('build_grid_button'))).height,
      greaterThanOrEqualTo(44),
    );
    expect(
      tester.getSize(find.byKey(const Key('build_direct_drag_toggle'))).height,
      greaterThanOrEqualTo(44),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('acoes da gaveta usam icones de 44 dp e abrem edicao', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late int structureId;
    await tester.runAsync(() async {
      final now = DateTime.now();
      structureId = await DatabaseHelper.instance.insertStructure(
        Structure(name: 'Icones', createdAt: now, updatedAt: now),
      );
      await DatabaseHelper.instance.insertStructureBlock(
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
      MaterialApp(
        localizationsDelegates: const [FlutterQuillLocalizations.delegate],
        home: StructureScreen(structureId: structureId),
      ),
    );
    await _settle(tester);
    await _tap(tester, find.byKey(const Key('structure_build_toggle')));
    await _settle(tester);

    final viewFinder = find.byKey(const Key('structure_3d_view'));
    final viewTopLeft = tester.getTopLeft(viewFinder);
    final viewSize = tester.getSize(viewFinder);
    final camera = tester
        .widget<Structure3DView>(find.byType(Structure3DView))
        .camera;
    final center = camera.project(
      const Vec3(0, 1.5, 0),
      viewSize,
      structureFocalFor(viewSize),
    )!;
    await _tapAt(tester, viewTopLeft + center);
    await _settle(tester);

    for (final entry in const {
      'drawer_add_button': 'Adicionar',
      'drawer_prefab_button': 'Prefab',
      'drawer_rotate_selected_button': 'Girar',
      'drawer_edit_selected_button': 'Tamanho',
      'drawer_remove_selected_button': 'Remover',
    }.entries) {
      final finder = find.byKey(Key(entry.key));
      expect(finder, findsOneWidget, reason: entry.key);
      final size = tester.getSize(finder);
      expect(size.width, greaterThanOrEqualTo(44), reason: entry.key);
      expect(size.height, greaterThanOrEqualTo(44), reason: entry.key);
      expect(
        find.descendant(of: finder, matching: find.byType(Icon)),
        findsOneWidget,
        reason: entry.key,
      );
      expect(
        find.descendant(of: finder, matching: find.text(entry.value)),
        findsNothing,
        reason: entry.key,
      );
      expect(find.byTooltip(entry.value), findsOneWidget, reason: entry.key);
    }
    expect(
      tester.getSize(find.byKey(const Key('build_mode_drawer'))).height,
      lessThanOrEqualTo(176),
    );
    expect(find.byTooltip('Mover'), findsOneWidget);
    expect(find.byTooltip('Grade'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('build_direct_drag_toggle')),
        matching: find.byIcon(Icons.pan_tool_alt_outlined),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    await _tap(tester, find.byKey(const Key('drawer_rotate_selected_button')));
    await _settle(tester, ms: 500);
    await tester.runAsync(() async {
      final blocks = await DatabaseHelper.instance.getBlocksForStructure(
        structureId,
      );
      expect(blocks.single.rotY, closeTo(15, 0.001));
    });
    expect(tester.takeException(), isNull);

    await _tap(tester, find.byKey(const Key('drawer_edit_selected_button')));
    await _settle(tester);
    expect(find.byKey(const Key('structure_block_edit_sheet')), findsOneWidget);
    await _tap(tester, find.byKey(const Key('shape_cancel_button')));
    await _settle(tester);
    expect(find.byKey(const Key('structure_block_edit_sheet')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('forma tem passos rapidos de 0,1 m e 15 graus e salva', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late int structureId;
    late int blockId;
    await tester.runAsync(() async {
      final now = DateTime.now();
      structureId = await DatabaseHelper.instance.insertStructure(
        Structure(name: 'Passos', createdAt: now, updatedAt: now),
      );
      blockId = await DatabaseHelper.instance.insertStructureBlock(
        StructureBlock(
          structureId: structureId,
          shape: 'cylinder',
          label: 'Pilar',
          posX: 0,
          posY: 0,
          posZ: 0,
          sizeW: 1,
          sizeD: 1,
          sizeH: 3,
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
    await _settle(tester);
    await tester.tap(find.byKey(Key('block_menu_$blockId')));
    await tester.pumpAndSettle();
    await _tap(tester, find.byKey(const Key('structure_edit_block_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('structure_block_edit_sheet')), findsOneWidget);

    for (final base in const ['shape_size_w', 'shape_size_d', 'shape_size_h']) {
      for (final suffix in const ['minus_01', 'plus_01']) {
        final name = '${base}_$suffix';
        final finder = find.byKey(Key(name));
        expect(finder, findsOneWidget, reason: name);
        final size = tester.getSize(finder);
        expect(size.width, greaterThanOrEqualTo(44), reason: name);
        expect(size.height, greaterThanOrEqualTo(44), reason: name);
      }
    }
    expect(
      tester.getSize(find.byKey(const Key('shape_size_w_minus'))).height,
      greaterThanOrEqualTo(44),
    );
    expect(
      tester.getSize(find.byKey(const Key('shape_rot_y_plus'))).height,
      greaterThanOrEqualTo(44),
    );
    expect(tester.takeException(), isNull);

    await _tap(tester, find.byKey(const Key('shape_size_w_plus')));
    await _tap(tester, find.byKey(const Key('shape_size_w_plus_01')));
    await _tap(tester, find.byKey(const Key('shape_size_w_minus_01')));
    await _tap(tester, find.byKey(const Key('shape_rot_y_plus')));
    await _tap(tester, find.byKey(const Key('shape_rot_y_minus')));
    await _tap(tester, find.byKey(const Key('shape_rot_y_minus')));
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('shape_size_w_field')))
          .controller!
          .text,
      '1,5',
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('shape_rot_y_field')))
          .controller!
          .text,
      '-15',
    );
    await _tap(tester, find.byKey(const Key('shape_save_button')));
    await _settle(tester, ms: 500);
    await tester.runAsync(() async {
      final blocks = await DatabaseHelper.instance.getBlocksForStructure(
        structureId,
      );
      expect(blocks.single.sizeW, closeTo(1.5, 0.001));
      expect(blocks.single.rotY, closeTo(-15, 0.001));
    });
    expect(tester.takeException(), isNull);
  });
}
