import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/geometry/orbit_camera.dart';
import 'package:ske/geometry/walk_world.dart';
import 'package:ske/models/scene.dart';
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
  await tester.pump(const Duration(milliseconds: 100));
}

Future<(int, int, int)> _fixture({
  double y = 0,
  double sizeW = 4,
  double sizeD = 4,
  double sizeH = 3,
  bool withScene = true,
}) async {
  final now = DateTime.now();
  final structureId = await DatabaseHelper.instance.insertStructure(
    Structure(name: 'Casa', createdAt: now, updatedAt: now),
  );
  var sceneId = 0;
  if (withScene) {
    sceneId = await DatabaseHelper.instance.insertScene(
      Scene(
        name: 'Sala externa',
        imagePath: '',
        createdAt: now,
        type: 'environment',
        width: sizeW,
        depth: sizeD,
        height: sizeH,
      ),
    );
  }
  final blockId = await DatabaseHelper.instance.insertStructureBlock(
    StructureBlock(
      structureId: structureId,
      sceneId: withScene ? sceneId : null,
      label: 'Base',
      posX: 0,
      posY: y,
      posZ: 0,
      sizeW: sizeW,
      sizeD: sizeD,
      sizeH: sizeH,
      sortOrder: 0,
    ),
  );
  return (sceneId, structureId, blockId);
}

Structure3DView _view(WidgetTester tester) =>
    tester.widget<Structure3DView>(find.byType(Structure3DView));

Future<void> _pumpScreen(WidgetTester tester, int structureId) async {
  await tester.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      localizationsDelegates: const [FlutterQuillLocalizations.delegate],
      home: StructureScreen(structureId: structureId),
    ),
  );
  await _settle(tester, ms: 500);
}

void main() {
  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await DatabaseHelper.instance.initDb(databasePath: inMemoryDatabasePath);
  });

  setUp(() async {
    WalkPoseSession.clear();
    for (final structure in await DatabaseHelper.instance.getAllStructures()) {
      await DatabaseHelper.instance.deleteStructure(structure.id!);
    }
    for (final scene in await DatabaseHelper.instance.getAllScenes()) {
      if (scene.type == 'environment') {
        await DatabaseHelper.instance.deleteScene(scene.id!);
      }
    }
  });

  testWidgets('alterna Órbita/Andar, anda e reposiciona', (tester) async {
    late int structureId;
    await tester.runAsync(() async {
      structureId = (await _fixture()).$2;
    });
    await _pumpScreen(tester, structureId);

    expect(find.byKey(const Key('structure_camera_orbit')), findsOneWidget);
    expect(find.byKey(const Key('structure_camera_walk')), findsOneWidget);
    expect(_view(tester).walkMode, isFalse);
    expect(find.byKey(const Key('structure_walk_bar')), findsNothing);

    await _tap(tester, find.byKey(const Key('structure_camera_walk')));
    await _settle(tester);
    expect(_view(tester).walkMode, isTrue);
    expect(find.byKey(const Key('structure_walk_bar')), findsOneWidget);
    expect(find.byKey(const Key('structure_add_button')), findsNothing);
    expect(find.byKey(const Key('build_mode_drawer')), findsNothing);

    final start = _view(tester).walkPose!;
    expect(find.byKey(const Key('structure_walk_pose')), findsOneWidget);
    await _tap(tester, find.byKey(const Key('structure_walk_step_forward')));
    await _settle(tester);
    final stepped = _view(tester).walkPose!;
    expect(stepped.z, lessThan(start.z - 0.5));

    await _tap(tester, find.byKey(const Key('structure_walk_reset')));
    await _settle(tester);
    final reset = _view(tester).walkPose!;
    expect(reset.x, closeTo(start.x, 1e-6));
    expect(reset.z, closeTo(start.z, 1e-6));
    expect(reset.yaw, closeTo(start.yaw, 1e-6));

    await _tap(tester, find.byKey(const Key('structure_camera_orbit')));
    await _settle(tester);
    expect(_view(tester).walkMode, isFalse);
    expect(find.byKey(const Key('structure_walk_bar')), findsNothing);
    expect(find.byKey(const Key('structure_add_button')), findsOneWidget);
  });

  testWidgets('pose externa salva na sessão ao reabrir a estrutura', (
    tester,
  ) async {
    late int structureId;
    await tester.runAsync(() async {
      structureId = (await _fixture()).$2;
    });
    await _pumpScreen(tester, structureId);
    await _tap(tester, find.byKey(const Key('structure_camera_walk')));
    await _settle(tester);
    final start = _view(tester).walkPose!;
    await _tap(tester, find.byKey(const Key('structure_walk_step_forward')));
    await _settle(tester);
    final moved = _view(tester).walkPose!;
    expect(moved.z, lessThan(start.z - 0.5));

    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    await tester.pump();
    await _pumpScreen(tester, structureId);
    await _tap(tester, find.byKey(const Key('structure_camera_walk')));
    await _settle(tester);
    final restored = _view(tester).walkPose!;
    expect(restored.x, closeTo(moved.x, 1e-6));
    expect(restored.z, closeTo(moved.z, 1e-6));
    expect(restored.yaw, closeTo(moved.yaw, 1e-6));
    expect(restored.pitch, closeTo(moved.pitch, 1e-6));

    await _tap(tester, find.byKey(const Key('structure_walk_reset')));
    await _settle(tester);
    final reset = _view(tester).walkPose!;
    expect(reset.x, closeTo(start.x, 1e-6));
    expect(reset.z, closeTo(start.z, 1e-6));
    expect(reset.yaw, closeTo(start.yaw, 1e-6));
  });

  testWidgets('arrastar olha em volta no modo Andar', (tester) async {
    late int structureId;
    await tester.runAsync(() async {
      structureId = (await _fixture()).$2;
    });
    await _pumpScreen(tester, structureId);
    await _tap(tester, find.byKey(const Key('structure_camera_walk')));
    await _settle(tester);
    final before = _view(tester).walkPose!;
    await tester.drag(
      find.byKey(const Key('structure_3d_view')),
      const Offset(60, -20),
    );
    await _settle(tester);
    final after = _view(tester).walkPose!;
    expect(after.yaw, greaterThan(before.yaw));
    expect(after.pitch, greaterThan(before.pitch));
    expect(after.pitch, lessThanOrEqualTo(walkMaxPitch));
  });

  testWidgets('sensibilidade alterna em memoria e amplia o olhar', (
    tester,
  ) async {
    late int structureId;
    await tester.runAsync(() async {
      structureId = (await _fixture()).$2;
    });
    await _pumpScreen(tester, structureId);
    await _tap(tester, find.byKey(const Key('structure_camera_walk')));
    await _settle(tester);

    final start = _view(tester).walkPose!;
    expect(_view(tester).walkLookSensitivity, closeTo(1.0, 1e-9));
    expect(
      tester.getSize(find.byKey(const Key('structure_walk_sensitivity'))),
      const Size(44, 44),
    );
    await tester.drag(
      find.byKey(const Key('structure_3d_view')),
      const Offset(60, -20),
    );
    await _settle(tester);
    final normal = _view(tester).walkPose!;
    final normalYaw = normal.yaw - start.yaw;
    expect(normalYaw, greaterThan(0));

    await _tap(tester, find.byKey(const Key('structure_walk_reset')));
    await _settle(tester);
    await _tap(tester, find.byKey(const Key('structure_walk_sensitivity')));
    await _settle(tester);
    expect(
      _view(tester).walkLookSensitivity,
      closeTo(walkHighSensitivityFactor, 1e-9),
    );
    final toggled = _view(tester).walkPose!;
    expect(toggled.x, closeTo(start.x, 1e-9));
    expect(toggled.z, closeTo(start.z, 1e-9));
    expect(toggled.yaw, closeTo(start.yaw, 1e-9));

    await tester.drag(
      find.byKey(const Key('structure_3d_view')),
      const Offset(60, -20),
    );
    await _settle(tester);
    final highYaw = _view(tester).walkPose!.yaw - start.yaw;
    expect(highYaw, greaterThan(normalYaw * 1.4));
    expect(highYaw, lessThan(normalYaw * 2.2));

    await _tap(tester, find.byKey(const Key('structure_camera_orbit')));
    await _settle(tester);
    await _tap(tester, find.byKey(const Key('structure_camera_walk')));
    await _settle(tester);
    expect(
      _view(tester).walkLookSensitivity,
      closeTo(walkHighSensitivityFactor, 1e-9),
    );
    await _tap(tester, find.byKey(const Key('structure_walk_sensitivity')));
    await _settle(tester);
    expect(_view(tester).walkLookSensitivity, closeTo(1.0, 1e-9));
    expect(tester.takeException(), isNull);
  });

  testWidgets('colisão barra bloco no chão e deixa passar sob flutuante', (
    tester,
  ) async {
    late int groundedId;
    late int floatingId;
    await tester.runAsync(() async {
      groundedId = (await _fixture()).$2;
      floatingId = (await _fixture(y: 2.0, sizeH: 1.0)).$2;
    });

    await _pumpScreen(tester, groundedId);
    await _tap(tester, find.byKey(const Key('structure_camera_walk')));
    await _settle(tester);
    for (var i = 0; i < 15; i++) {
      await _tap(tester, find.byKey(const Key('structure_walk_step_forward')));
    }
    await _settle(tester);
    final blocked = _view(tester).walkPose!;
    expect(blocked.z, greaterThanOrEqualTo(2.29));
    final world = WalkWorld([
      StructureBlock(
        structureId: groundedId,
        posY: 0,
        sizeW: 4,
        sizeD: 4,
        sizeH: 3,
      ),
    ]);
    expect(world.blocksPose(blocked), isFalse);
    for (var i = 0; i < 4; i++) {
      await _tap(tester, find.byKey(const Key('structure_walk_step_forward')));
    }
    await _settle(tester);
    expect(_view(tester).walkPose!.z, closeTo(blocked.z, 0.02));

    await _pumpScreen(tester, floatingId);
    await _tap(tester, find.byKey(const Key('structure_camera_walk')));
    await _settle(tester);
    for (var i = 0; i < 15; i++) {
      await _tap(tester, find.byKey(const Key('structure_walk_step_forward')));
    }
    await _settle(tester);
    expect(_view(tester).walkPose!.z, lessThan(0));
  });

  testWidgets('tocar num bloco no modo Andar abre a folha com Entrar', (
    tester,
  ) async {
    late int structureId;
    await tester.runAsync(() async {
      structureId = (await _fixture(withScene: true)).$2;
    });
    await _pumpScreen(tester, structureId);
    await _tap(tester, find.byKey(const Key('structure_camera_walk')));
    await _settle(tester);

    final view = _view(tester);
    final camera = WalkCamera(pose: view.walkPose!);
    final size = tester.getSize(find.byKey(const Key('structure_3d_view')));
    final local = camera.project(
      const Vec3(0, 1.5, 2),
      size,
      structureFocalFor(size),
    )!;
    await tester.tapAt(
      tester.getTopLeft(find.byKey(const Key('structure_3d_view'))) + local,
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('structure_block_sheet')), findsOneWidget);
    expect(find.byKey(const Key('structure_enter_button')), findsOneWidget);
  });

  testWidgets('gamepad PS anda, gira, desvia e reposiciona', (tester) async {
    late int structureId;
    await tester.runAsync(() async {
      structureId = (await _fixture()).$2;
    });
    await _pumpScreen(tester, structureId);
    await _tap(tester, find.byKey(const Key('structure_camera_walk')));
    await _settle(tester);

    const buttons = [
      'structure_walk_step_forward',
      'structure_walk_step_back',
      'structure_walk_turn_left',
      'structure_walk_turn_right',
      'structure_walk_strafe_left',
      'structure_walk_strafe_right',
      'structure_walk_face_forward',
      'structure_walk_reset',
    ];
    for (final name in buttons) {
      final finder = find.byKey(Key(name));
      expect(finder, findsOneWidget, reason: name);
      final size = tester.getSize(finder);
      expect(size.width, greaterThanOrEqualTo(44), reason: name);
      expect(size.height, greaterThanOrEqualTo(44), reason: name);
    }
    expect(find.byKey(const Key('structure_walk_dpad')), findsOneWidget);
    expect(find.byKey(const Key('structure_walk_actions')), findsOneWidget);

    final start = _view(tester).walkPose!;
    await _tap(tester, find.byKey(const Key('structure_walk_turn_right')));
    await _settle(tester);
    final turned = _view(tester).walkPose!;
    expect(turned.yaw, closeTo(start.yaw + walkDefaultTurn, 1e-6));
    expect(turned.x, closeTo(start.x, 1e-6));
    expect(turned.z, closeTo(start.z, 1e-6));

    await _tap(tester, find.byKey(const Key('structure_walk_step_forward')));
    await _settle(tester);
    final forward = _view(tester).walkPose!;
    final forwardDistance = Offset(
      forward.x - turned.x,
      forward.z - turned.z,
    ).distance;
    expect(forwardDistance, closeTo(walkDefaultStep, 0.02));

    await _tap(tester, find.byKey(const Key('structure_walk_strafe_left')));
    await _settle(tester);
    final left = _view(tester).walkPose!;
    expect(
      Offset(left.x - forward.x, left.z - forward.z).distance,
      closeTo(walkDefaultStep, 0.02),
    );
    await _tap(tester, find.byKey(const Key('structure_walk_strafe_right')));
    await _settle(tester);
    final right = _view(tester).walkPose!;
    expect(right.x, closeTo(forward.x, 1e-5));
    expect(right.z, closeTo(forward.z, 1e-5));

    await _tap(tester, find.byKey(const Key('structure_walk_face_forward')));
    await _settle(tester);
    final faceForward = _view(tester).walkPose!;
    expect(
      Offset(faceForward.x - right.x, faceForward.z - right.z).distance,
      closeTo(walkDefaultStep, 0.02),
    );

    await _tap(tester, find.byKey(const Key('structure_walk_reset')));
    await _settle(tester);
    final reset = _view(tester).walkPose!;
    expect(reset.x, closeTo(start.x, 1e-6));
    expect(reset.z, closeTo(start.z, 1e-6));
    expect(reset.yaw, closeTo(start.yaw, 1e-6));
    expect(tester.takeException(), isNull);
  });

  testWidgets('segurar passo repete e nao deixa timer pendente ao sair', (
    tester,
  ) async {
    late int structureId;
    await tester.runAsync(() async {
      structureId = (await _fixture()).$2;
    });
    await _pumpScreen(tester, structureId);
    await _tap(tester, find.byKey(const Key('structure_camera_walk')));
    await _settle(tester);
    final start = _view(tester).walkPose!;
    final button = find.byKey(const Key('structure_walk_step_forward'));
    final gesture = await tester.startGesture(tester.getCenter(button));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 400));
    await gesture.up();
    await tester.pump();
    await _settle(tester);
    final moved = _view(tester).walkPose!;
    expect(
      Offset(moved.x - start.x, moved.z - start.z).distance,
      greaterThan(walkDefaultStep * 1.5),
    );
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
  });

  testWidgets('modo Andar cabe em 360x640 sem overflow', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late int structureId;
    await tester.runAsync(() async {
      structureId = (await _fixture()).$2;
    });
    await _pumpScreen(tester, structureId);
    await _tap(tester, find.byKey(const Key('structure_camera_walk')));
    await _settle(tester);
    await _tap(tester, find.byKey(const Key('structure_walk_step_forward')));
    await _settle(tester);
    expect(find.byKey(const Key('structure_walk_bar')), findsOneWidget);
    for (final name in const [
      'structure_walk_step_forward',
      'structure_walk_step_back',
      'structure_walk_turn_left',
      'structure_walk_turn_right',
      'structure_walk_strafe_left',
      'structure_walk_strafe_right',
      'structure_walk_reset',
    ]) {
      final rect = tester.getRect(find.byKey(Key(name)));
      expect(rect.left, greaterThanOrEqualTo(0), reason: name);
      expect(rect.right, lessThanOrEqualTo(360), reason: name);
      expect(rect.top, greaterThanOrEqualTo(0), reason: name);
      expect(rect.bottom, lessThanOrEqualTo(640), reason: name);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('barra em Órbita alcança Enquadrar em 360x640 sem overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late int structureId;
    await tester.runAsync(() async {
      structureId = (await _fixture()).$2;
    });
    await _pumpScreen(tester, structureId);
    expect(find.byKey(const Key('structure_camera_orbit')), findsOneWidget);
    expect(tester.takeException(), isNull);
    final reset = find.byKey(const Key('structure_reset_camera'));
    await tester.scrollUntilVisible(
      reset,
      80,
      scrollable: find.descendant(
        of: find.byKey(const Key('structure_command_bar')),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.ensureVisible(reset);
    await tester.pumpAndSettle();
    final rect = tester.getRect(reset);
    expect(rect.left, greaterThanOrEqualTo(0));
    expect(rect.right, lessThanOrEqualTo(360));
    expect(rect.top, greaterThanOrEqualTo(0));
    expect(rect.bottom, lessThanOrEqualTo(640));
    expect(tester.takeException(), isNull);
  });
}
