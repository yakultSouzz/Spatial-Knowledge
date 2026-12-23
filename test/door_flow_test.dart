import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/geometry/orbit_camera.dart';
import 'package:ske/models/object_memory.dart';
import 'package:ske/models/room_object.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/models/structure.dart';
import 'package:ske/models/structure_block.dart';
import 'package:ske/screens/room_screen.dart';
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

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

Future<(int, int, int)> _fixture({
  String? doorFace,
  String name = 'Sala da porta',
}) async {
  final now = DateTime.now();
  final sceneId = await DatabaseHelper.instance.insertScene(
    Scene(
      name: name,
      imagePath: '',
      createdAt: now,
      type: 'environment',
      width: 4,
      depth: 4,
      height: 3,
    ),
  );
  final structureId = await DatabaseHelper.instance.insertStructure(
    Structure(name: 'Casa', createdAt: now, updatedAt: now),
  );
  final blockId = await DatabaseHelper.instance.insertStructureBlock(
    StructureBlock(
      structureId: structureId,
      sceneId: sceneId,
      label: 'Sala',
      posX: 0,
      posY: 0,
      posZ: 0,
      sizeW: 4,
      sizeD: 4,
      sizeH: 3,
      sortOrder: 0,
      doorFace: doorFace,
    ),
  );
  return (sceneId, structureId, blockId);
}

Structure3DView _view(WidgetTester tester) =>
    tester.widget<Structure3DView>(find.byType(Structure3DView));

OrbitCamera _camera(WidgetTester tester) {
  final paint = tester.widget<CustomPaint>(
    find
        .descendant(
          of: find.byKey(const Key('structure_3d_view')),
          matching: find.byType(CustomPaint),
        )
        .first,
  );
  return (paint.painter! as dynamic).camera as OrbitCamera;
}

Future<void> _tapStructurePoint(WidgetTester tester, Vec3 point) async {
  final finder = find.byKey(const Key('structure_3d_view'));
  final size = tester.getSize(finder);
  final local = _camera(tester).project(point, size, structureFocalFor(size))!;
  await tester.tapAt(tester.getTopLeft(finder) + local);
  await tester.pumpAndSettle();
}

Future<void> _pumpScreen(WidgetTester tester, int structureId) async {
  await tester.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      localizationsDelegates: const [FlutterQuillLocalizations.delegate],
      home: StructureScreen(structureId: structureId),
    ),
  );
  await _settleDb(tester, ms: 500);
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

  testWidgets('editar andar permite marcar e salvar a face da porta', (
    tester,
  ) async {
    late int structureId;
    await tester.runAsync(() async {
      structureId = (await _fixture()).$2;
    });
    await _pumpScreen(tester, structureId);

    await _tapStructurePoint(tester, const Vec3(0, 1.5, 0));
    expect(find.byKey(const Key('structure_block_sheet')), findsOneWidget);
    await tester.tap(find.byKey(const Key('structure_edit_block_button')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('block_door_face_selector')),
      findsOneWidget,
    );

    await _tap(tester, find.byKey(const Key('block_door_face_south')));
    await _tap(tester, find.byKey(const Key('shape_save_button')));
    await _settleDb(tester, ms: 400);

    late StructureBlock saved;
    await tester.runAsync(() async {
      saved = (await DatabaseHelper.instance.getBlocksForStructure(
        structureId,
      )).single;
    });
    expect(saved.doorFace, 'south');

    await _tapStructurePoint(tester, const Vec3(0, 1.5, 0));
    await tester.tap(find.byKey(const Key('structure_edit_block_button')));
    await tester.pumpAndSettle();
    await _tap(tester, find.byKey(const Key('block_door_face_none')));
    await _tap(tester, find.byKey(const Key('shape_save_button')));
    await _settleDb(tester, ms: 400);
    await tester.runAsync(() async {
      saved = (await DatabaseHelper.instance.getBlocksForStructure(
        structureId,
      )).single;
    });
    expect(saved.doorFace, isNull);
  });

  testWidgets('forma decorativa não exibe seletor de porta', (tester) async {
    late int structureId;
    await tester.runAsync(() async {
      final now = DateTime.now();
      structureId = await DatabaseHelper.instance.insertStructure(
        Structure(name: 'Enfeites', createdAt: now, updatedAt: now),
      );
      await DatabaseHelper.instance.addShapeBlock(
        structureId,
        'cylinder',
        label: 'Pilar',
        sizeW: 1,
        sizeD: 1,
        sizeH: 3,
      );
    });
    await _pumpScreen(tester, structureId);
    final blocks = await tester.runAsync(
      () => DatabaseHelper.instance.getBlocksForStructure(structureId),
    );
    final blockId = blocks!.single.id!;
    await tester.tap(find.byKey(Key('block_menu_$blockId')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('structure_edit_block_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('structure_block_edit_sheet')), findsOneWidget);
    expect(find.byKey(const Key('block_door_face_selector')), findsNothing);
  });

  testWidgets('andar perto da porta entra com fade e Sair volta ao lado de fora', (
    tester,
  ) async {
    late int structureId;
    await tester.runAsync(() async {
      structureId = (await _fixture(doorFace: 'south')).$2;
    });
    await _pumpScreen(tester, structureId);
    await _tap(tester, find.byKey(const Key('structure_camera_walk')));
    await _settleDb(tester, ms: 200);

    expect(find.byKey(const Key('structure_door_enter_button')), findsNothing);
    for (var i = 0; i < 12; i++) {
      await _tap(tester, find.byKey(const Key('structure_walk_step_forward')));
    }
    await _settleDb(tester, ms: 200);
    expect(
      find.byKey(const Key('structure_door_enter_button')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('structure_walk_bar')), findsOneWidget);

    await _tap(tester, find.byKey(const Key('structure_door_enter_button')));
    await _settleDb(tester, ms: 500);
    await tester.pump();
    expect(find.byType(RoomScreen), findsOneWidget);
    final pose = tester.widget<Semantics>(
      find.byKey(const Key('room_door_entry_pose')),
    );
    expect(pose.properties.label, startsWith('south;'));
    expect(find.byKey(const Key('room_door_exit_button')), findsOneWidget);

    await _tap(tester, find.byKey(const Key('room_door_exit_button')));
    await _settleDb(tester, ms: 500);
    expect(find.byType(RoomScreen), findsNothing);
    expect(find.byType(StructureScreen), findsOneWidget);
    final view = _view(tester);
    expect(view.walkMode, isTrue);
    expect(view.walkPose!.x, closeTo(0, 1e-6));
    expect(view.walkPose!.z, closeTo(3.4, 1e-6));
    expect(view.walkPose!.yaw, closeTo(0, 1e-6));
  });

  testWidgets('RoomScreen pelo hub continua sem botão de saída da porta', (
    tester,
  ) async {
    late int sceneId;
    await tester.runAsync(() async {
      sceneId = (await _fixture()).$1;
    });
    await tester.pumpWidget(MaterialApp(home: RoomScreen(sceneId: sceneId)));
    expect(find.byKey(const Key('room_loading_indicator')), findsOneWidget);
    await _settleDb(tester, ms: 300);
    expect(find.byKey(const Key('room_loading_indicator')), findsNothing);
    expect(find.byType(RoomScreen), findsOneWidget);
    expect(find.byKey(const Key('room_door_exit_button')), findsNothing);
  });

  testWidgets('sala pré-carregada abre pronta no primeiro quadro', (
    tester,
  ) async {
    late int sceneId;
    await tester.runAsync(() async {
      sceneId = (await _fixture(doorFace: 'south')).$1;
      await RoomScreen.preload(sceneId);
    });
    await tester.pumpWidget(
      MaterialApp(
        home: RoomScreen(sceneId: sceneId, entryFace: 'south'),
      ),
    );
    expect(find.byType(RoomScreen), findsOneWidget);
    expect(find.byKey(const Key('room_loading_indicator')), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byKey(const Key('room_door_entry_pose')), findsOneWidget);
  });

  testWidgets('entrar pela porta não exibe indicador de carregamento', (
    tester,
  ) async {
    late int structureId;
    await tester.runAsync(() async {
      structureId = (await _fixture(doorFace: 'south')).$2;
    });
    await _pumpScreen(tester, structureId);
    await _tap(tester, find.byKey(const Key('structure_camera_walk')));
    await _settleDb(tester, ms: 200);
    for (var i = 0; i < 12; i++) {
      await _tap(tester, find.byKey(const Key('structure_walk_step_forward')));
    }
    await _settleDb(tester, ms: 200);
    await _tap(tester, find.byKey(const Key('structure_door_enter_button')));
    for (var i = 0; i < 12 && find.byType(RoomScreen).evaluate().isEmpty; i++) {
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 60));
      });
      await tester.pump(const Duration(milliseconds: 60));
    }
    expect(find.byType(RoomScreen), findsOneWidget);
    expect(find.byKey(const Key('room_loading_indicator')), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('falha de pré-carregamento não impede entrar pela porta', (
    tester,
  ) async {
    late int sceneId;
    late int structureId;
    await tester.runAsync(() async {
      final fixture = await _fixture(doorFace: 'south');
      sceneId = fixture.$1;
      structureId = fixture.$2;
    });
    await _pumpScreen(tester, structureId);
    await _tap(tester, find.byKey(const Key('structure_camera_walk')));
    await _settleDb(tester, ms: 200);
    for (var i = 0; i < 12; i++) {
      await _tap(tester, find.byKey(const Key('structure_walk_step_forward')));
    }
    await _settleDb(tester, ms: 200);
    await tester.runAsync(() async {
      await DatabaseHelper.instance.deleteScene(sceneId);
      await RoomScreen.preload(-1);
      await RoomScreen.preload(sceneId, timeout: Duration.zero);
    });
    await _tap(tester, find.byKey(const Key('structure_door_enter_button')));
    for (var i = 0; i < 12 && find.byType(RoomScreen).evaluate().isEmpty; i++) {
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 60));
      });
      await tester.pump(const Duration(milliseconds: 60));
    }
    expect(find.byType(RoomScreen), findsOneWidget);
    expect(find.byKey(const Key('room_loading_indicator')), findsNothing);
  });

  testWidgets('RoomScreen inicia na entrada correspondente a cada face', (
    tester,
  ) async {
    late int sceneId;
    await tester.runAsync(() async {
      sceneId = (await _fixture()).$1;
    });
    for (final entry in const {
      'north': ('0.00', '-1.60', '3.142'),
      'south': ('0.00', '1.60', '0.000'),
      'east': ('1.60', '0.00', '-1.571'),
      'west': ('-1.60', '0.00', '1.571'),
    }.entries) {
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: RoomScreen(sceneId: sceneId, entryFace: entry.key),
        ),
      );
      await _settleDb(tester, ms: 250);
      final pose = tester.widget<Semantics>(
        find.byKey(const Key('room_door_entry_pose')),
      );
      expect(
        pose.properties.label,
        '${entry.key};x=${entry.value.$1};'
        'z=${entry.value.$2};yaw=${entry.value.$3}',
      );
    }
  });

  testWidgets('em 360x640 com porta o título da sala aparece completo', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late int sceneId;
    await tester.runAsync(() async {
      sceneId = (await _fixture(name: 'Ambiente 1', doorFace: 'south')).$1;
    });
    await tester.pumpWidget(
      MaterialApp(
        home: RoomScreen(sceneId: sceneId, entryFace: 'south'),
      ),
    );
    await _settleDb(tester, ms: 300);
    expect(find.text('Ambiente 1'), findsOneWidget);
    final paragraph = tester.renderObject<RenderParagraph>(
      find.text('Ambiente 1'),
    );
    expect(paragraph.didExceedMaxLines, isFalse);
    final exit = tester.widget<IconButton>(
      find.byKey(const Key('room_door_exit_button')),
    );
    expect(exit.tooltip, 'Sair');
    expect(
      find.descendant(
        of: find.byKey(const Key('room_door_exit_button')),
        matching: find.text('Sair'),
      ),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('sala com porta mostra contorno e Sair flutuante perto da porta', (
    tester,
  ) async {
    late int sceneId;
    await tester.runAsync(() async {
      sceneId = (await _fixture(doorFace: 'north')).$1;
    });
    await tester.pumpWidget(
      MaterialApp(
        home: RoomScreen(sceneId: sceneId, entryFace: 'north'),
      ),
    );
    await _settleDb(tester, ms: 300);
    expect(find.byKey(const Key('room_door_outline')), findsOneWidget);
    final outline = tester.widget<Semantics>(
      find.byKey(const Key('room_door_outline')),
    );
    expect(outline.properties.label, 'door_outline;north');
    final nearButton = find.byKey(const Key('room_door_exit_near_button'));
    expect(nearButton, findsOneWidget);

    await tester.drag(
      find.byKey(const Key('room_view')),
      const Offset(0, -260),
    );
    await tester.pump();
    expect(nearButton, findsNothing);
    expect(find.byKey(const Key('room_door_outline')), findsOneWidget);

    await tester.drag(
      find.byKey(const Key('room_view')),
      const Offset(0, 260),
    );
    await tester.pump();
    expect(nearButton, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sala sem entryFace não mostra contorno nem Sair flutuante', (
    tester,
  ) async {
    late int sceneId;
    await tester.runAsync(() async {
      sceneId = (await _fixture()).$1;
    });
    await tester.pumpWidget(MaterialApp(home: RoomScreen(sceneId: sceneId)));
    await _settleDb(tester, ms: 300);
    expect(find.byKey(const Key('room_door_outline')), findsNothing);
    expect(find.byKey(const Key('room_door_exit_near_button')), findsNothing);
    await tester.drag(
      find.byKey(const Key('room_view')),
      const Offset(0, -260),
    );
    await tester.pump();
    expect(find.byKey(const Key('room_door_outline')), findsNothing);
    expect(find.byKey(const Key('room_door_exit_near_button')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Sair flutuante da porta volta ao ponto de fora em Andar', (
    tester,
  ) async {
    late int structureId;
    await tester.runAsync(() async {
      structureId = (await _fixture(doorFace: 'south')).$2;
    });
    await _pumpScreen(tester, structureId);
    await _tap(tester, find.byKey(const Key('structure_camera_walk')));
    await _settleDb(tester, ms: 200);
    for (var i = 0; i < 12; i++) {
      await _tap(tester, find.byKey(const Key('structure_walk_step_forward')));
    }
    await _settleDb(tester, ms: 200);
    await _tap(tester, find.byKey(const Key('structure_door_enter_button')));
    for (var i = 0; i < 12 && find.byType(RoomScreen).evaluate().isEmpty; i++) {
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 60));
      });
      await tester.pump(const Duration(milliseconds: 60));
    }
    expect(find.byType(RoomScreen), findsOneWidget);
    final nearButton = find.byKey(const Key('room_door_exit_near_button'));
    expect(nearButton, findsOneWidget);
    await _tap(tester, nearButton);
    await _settleDb(tester, ms: 500);
    await tester.pump();
    expect(find.byType(RoomScreen), findsNothing);
    expect(find.byType(StructureScreen), findsOneWidget);
    final view = _view(tester);
    expect(view.walkMode, isTrue);
    expect(view.walkPose!.x, closeTo(0, 1e-6));
    expect(view.walkPose!.z, closeTo(3.4, 1e-6));
    expect(view.walkPose!.yaw, closeTo(0, 1e-6));
  });

  testWidgets('em Explorar o Sair flutuante aparece sem cobrir o cartão', (
    tester,
  ) async {
    late int sceneId;
    late int objectId;
    await tester.runAsync(() async {
      sceneId = (await _fixture(doorFace: 'south')).$1;
      final now = DateTime.now();
      objectId = await DatabaseHelper.instance.insertRoomObject(
        RoomObject(
          environmentId: sceneId,
          cutoutId: 0,
          imagePath: '',
          x: 0,
          z: 0.5,
          heightM: 1.0,
          createdAt: now,
        ),
      );
      await DatabaseHelper.instance.insertObjectMemory(
        ObjectMemory(
          roomObjectId: objectId,
          title: 'Vaso',
          locusNumber: 1,
          createdAt: now,
          updatedAt: now,
        ),
      );
    });
    await tester.pumpWidget(
      MaterialApp(
        home: RoomScreen(sceneId: sceneId, entryFace: 'south'),
      ),
    );
    await _settleDb(tester, ms: 300);
    await tester.tap(find.byKey(const Key('room_explore_toggle')));
    await tester.pumpAndSettle();
    final nearButton = find.byKey(const Key('room_door_exit_near_button'));
    expect(nearButton, findsOneWidget);
    final pin = find.byKey(Key('locus_pin_$objectId'));
    expect(pin, findsOneWidget);
    await tester.tap(pin);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('memory_card')), findsOneWidget);
    expect(nearButton, findsOneWidget);
    expect(nearButton.hitTestable(), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('porta por dentro cabe em 360x640 sem overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late int sceneId;
    await tester.runAsync(() async {
      sceneId = (await _fixture(doorFace: 'east')).$1;
    });
    await tester.pumpWidget(
      MaterialApp(
        home: RoomScreen(sceneId: sceneId, entryFace: 'east'),
      ),
    );
    await _settleDb(tester, ms: 300);
    expect(find.byKey(const Key('room_door_outline')), findsOneWidget);
    expect(
      find.byKey(const Key('room_door_exit_near_button')),
      findsOneWidget,
    );
    final rect = tester.getRect(
      find.byKey(const Key('room_door_exit_near_button')),
    );
    expect(rect.left, greaterThanOrEqualTo(0));
    expect(rect.right, lessThanOrEqualTo(360));
    expect(rect.bottom, lessThanOrEqualTo(640));
    expect(tester.takeException(), isNull);
  });
}
