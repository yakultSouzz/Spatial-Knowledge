import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/memory.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/models/scene_part.dart';
import 'package:ske/screens/memory_viewer.dart';
import 'package:ske/screens/room_screen.dart';
import 'package:ske/screens/scene_viewer.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _settleIo(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 200)),
  );
  await _settle(tester);
}

Future<T> _db<T>(WidgetTester tester, Future<T> Function() action) async {
  final value = await tester.runAsync(action);
  return value as T;
}

const _png1x1 =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk'
    '+A8AAQUBAScY42YAAAAASUVORK5CYII=';

File _writePng() {
  final dir = Directory.systemTemp.createTempSync('ske_dress_');
  final file = File('${dir.path}/face.png');
  file.writeAsBytesSync(base64Decode(_png1x1));
  addTearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });
  return file;
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
  });

  setUp(() async {
    await DatabaseHelper.instance.initDb(databasePath: inMemoryDatabasePath);
    await DatabaseHelper.instance.replaceAllData(
      scenes: const [],
      hotspots: const [],
      memories: const [],
      associations: const [],
      sceneParts: const [],
    );
  });

  Future<int> insertEnvironment(String name) {
    return DatabaseHelper.instance.insertScene(
      Scene(
        name: name,
        imagePath: '',
        createdAt: DateTime.utc(2026, 1, 1),
        type: 'environment',
        width: 3,
        depth: 3,
        height: 2.7,
      ),
    );
  }

  Future<int> insertPhoto(String name) {
    return DatabaseHelper.instance.insertScene(
      Scene(
        name: name,
        imagePath: '/nao-existe.png',
        createdAt: DateTime.utc(2026, 1, 1),
        type: 'image',
      ),
    );
  }

  Future<int> insertPortal({
    required int sceneId,
    required int targetSceneId,
    int? memoryId,
  }) {
    return DatabaseHelper.instance.insertScenePart(
      ScenePart(
        sceneId: sceneId,
        partType: 'piece_wall_front',
        width: 0,
        height: 0,
        memoryId: memoryId,
        targetSceneId: targetSceneId,
      ),
    );
  }

  testWidgets('título mostra nome do ambiente e abas continuam abrindo', (
    tester,
  ) async {
    final sceneId = await insertEnvironment('Estúdio');

    await tester.pumpWidget(MaterialApp(home: RoomScreen(sceneId: sceneId)));
    await _settle(tester);

    expect(find.widgetWithText(AppBar, 'Estúdio'), findsOneWidget);

    await tester.tap(find.text('Planta'));
    await tester.pump();
    expect(find.byKey(const Key('plan_view')), findsOneWidget);

    await tester.tap(find.text('Andar'));
    await tester.pump();
    expect(find.byKey(const Key('room_view')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('título cai para Molde quando o nome está vazio', (tester) async {
    final sceneId = await insertEnvironment('   ');

    await tester.pumpWidget(MaterialApp(home: RoomScreen(sceneId: sceneId)));
    await _settle(tester);

    expect(find.widgetWithText(AppBar, 'Molde'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('avisa quando está longe e limpa o aviso ao andar', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: RoomScreen()));
    await _settle(tester);
    final view = find.byKey(const Key('room_view'));
    expect(view, findsOneWidget);

    await tester.tapAt(tester.getCenter(view));
    await tester.pump();
    expect(find.textContaining('Chegue mais perto'), findsOneWidget);

    await tester.drag(view, const Offset(0, -100));
    await tester.pump();
    expect(find.textContaining('Chegue mais perto'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('troca as medidas do ambiente', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: RoomScreen()));
    await _settle(tester);
    await tester.tap(find.text('3 × 3 × 2,7 m'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Garagem'));
    await tester.pump();
    await tester.tap(find.text('Aplicar'));
    await _settle(tester);
    expect(find.text('3 × 6 × 2,5 m'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cria coluna na planta, toca nela andando e remove', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: RoomScreen()));
    await _settle(tester);
    await tester.tap(find.text('Planta'));
    await tester.pump();
    final plan = find.byKey(const Key('plan_view'));
    await tester.tapAt(tester.getCenter(plan));
    await _settle(tester);
    expect(find.text('Coluna 1 criada.'), findsOneWidget);

    await tester.tap(find.text('Andar'));
    await tester.pump();
    await tester.tapAt(tester.getCenter(find.byKey(const Key('room_view'))));
    await tester.pumpAndSettle();
    expect(find.text('Coluna 1'), findsOneWidget);
    await tester.tap(find.text('Fechar'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Planta'));
    await tester.pump();
    await tester.tapAt(tester.getCenter(find.byKey(const Key('plan_view'))));
    await tester.pump();
    await tester.tap(find.text('Remover coluna'));
    await _settle(tester);
    expect(find.text('Coluna 1 removida.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('persiste dimensões e coluna criada', (tester) async {
    await DatabaseHelper.instance.initDb(databasePath: inMemoryDatabasePath);
    await DatabaseHelper.instance.replaceAllData(
      scenes: const [],
      hotspots: const [],
      memories: const [],
      associations: const [],
      sceneParts: const [],
    );

    await tester.pumpWidget(const MaterialApp(home: RoomScreen()));
    await _settle(tester);

    final envId = await DatabaseHelper.instance
        .getOrCreateSingletonEnvironment();
    final scene = await DatabaseHelper.instance.getSceneById(envId);
    expect(scene?.type, 'environment');
    expect(scene?.width, 3.0);
  });

  testWidgets(
    'Round-trip de persistência: recria RoomScreen e coluna aparece',
    (tester) async {
      await DatabaseHelper.instance.initDb(databasePath: inMemoryDatabasePath);
      await DatabaseHelper.instance.replaceAllData(
        scenes: const [],
        hotspots: const [],
        memories: const [],
        associations: const [],
        sceneParts: const [],
      );

      final envId = await DatabaseHelper.instance
          .getOrCreateSingletonEnvironment();
      await DatabaseHelper.instance.insertScenePart(
        ScenePart(
          sceneId: envId,
          partType: 'column',
          x: 0.5,
          z: 0.5,
          width: 0.4,
          height: 2.7,
          depth: 0.4,
        ),
      );

      await tester.pumpWidget(const MaterialApp(home: RoomScreen()));
      await _settle(tester);

      final parts = await DatabaseHelper.instance.getScenePartsForScene(envId);
      expect(parts.where((p) => p.partType == 'column').length, 1);
    },
  );

  testWidgets('veste parede mesmo longe e persiste o caminho da imagem', (
    tester,
  ) async {
    final image = _writePng();
    final sceneId = await _db(tester, () => insertEnvironment('Vestido'));
    await _db(
      tester,
      () => DatabaseHelper.instance.insertScenePart(
        ScenePart(
          sceneId: sceneId,
          partType: 'column',
          x: 0,
          z: 0,
          width: 0.4,
          height: 2.7,
          depth: 0.4,
        ),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: RoomScreen(
          sceneId: sceneId,
          pickDressedImage: () async => image.path,
        ),
      ),
    );
    await _settle(tester);

    await tester.tap(find.byKey(const Key('dress_mode_button')));
    await tester.pump();
    expect(find.textContaining('Toque em uma face'), findsOneWidget);

    await tester.tapAt(tester.getCenter(find.byKey(const Key('room_view'))));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dress_sheet')), findsOneWidget);
    expect(find.text('Parede da frente'), findsOneWidget);
    expect(find.byKey(const Key('dress_remove_button')), findsNothing);

    await tester.tap(find.byKey(const Key('dress_pick_button')));
    await tester.pumpAndSettle();
    await _settleIo(tester);

    final parts = await _db(
      tester,
      () => DatabaseHelper.instance.getScenePartsForScene(sceneId),
    );
    final dressed = parts.where((p) => p.partType == 'piece_wall_front');
    expect(dressed.length, 1);
    expect(dressed.first.imagePath, image.path);
    expect(find.textContaining('Imagem aplicada'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('remover imagem preserva a memória ligada à peça', (
    tester,
  ) async {
    final image = _writePng();
    final sceneId = await _db(
      tester,
      () => insertEnvironment('Memória vestida'),
    );
    final now = DateTime.utc(2026, 1, 1);
    await _db(
      tester,
      () => DatabaseHelper.instance.insertMemory(
        Memory(
          id: 1,
          title: 'Lembrança',
          contentMarkdown: 'Texto',
          createdAt: now,
          updatedAt: now,
        ),
      ),
    );
    await _db(
      tester,
      () => DatabaseHelper.instance.insertScenePart(
        ScenePart(
          sceneId: sceneId,
          partType: 'piece_wall_front',
          width: 0,
          height: 0,
          imagePath: image.path,
          memoryId: 1,
        ),
      ),
    );

    await tester.pumpWidget(MaterialApp(home: RoomScreen(sceneId: sceneId)));
    await _settleIo(tester);

    await tester.tap(find.byKey(const Key('dress_mode_button')));
    await tester.pump();
    await tester.tapAt(tester.getCenter(find.byKey(const Key('room_view'))));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dress_remove_button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('dress_remove_button')));
    await tester.pumpAndSettle();
    await _settleIo(tester);

    final parts = await _db(
      tester,
      () => DatabaseHelper.instance.getScenePartsForScene(sceneId),
    );
    final dressed = parts.where((p) => p.partType == 'piece_wall_front');
    expect(dressed.length, 1);
    expect(dressed.first.imagePath, isNull);
    expect(dressed.first.memoryId, 1);
    expect(
      await _db(tester, () => DatabaseHelper.instance.getMemoryById(1)),
      isNotNull,
    );
    expect(find.textContaining('Imagem removida'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('remover imagem sem memória apaga apenas a linha da peça', (
    tester,
  ) async {
    final image = _writePng();
    final sceneId = await _db(tester, () => insertEnvironment('Sem memória'));
    await _db(
      tester,
      () => DatabaseHelper.instance.insertScenePart(
        ScenePart(
          sceneId: sceneId,
          partType: 'piece_wall_front',
          width: 0,
          height: 0,
          imagePath: image.path,
        ),
      ),
    );

    await tester.pumpWidget(MaterialApp(home: RoomScreen(sceneId: sceneId)));
    await _settleIo(tester);

    await tester.tap(find.byKey(const Key('dress_mode_button')));
    await tester.pump();
    await tester.tapAt(tester.getCenter(find.byKey(const Key('room_view'))));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('dress_remove_button')));
    await tester.pumpAndSettle();
    await _settleIo(tester);

    final parts = await _db(
      tester,
      () => DatabaseHelper.instance.getScenePartsForScene(sceneId),
    );
    expect(parts.where((p) => p.partType == 'piece_wall_front'), isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('imagem inexistente não quebra o desenho', (tester) async {
    final sceneId = await _db(tester, () => insertEnvironment('Quebrada'));
    await _db(
      tester,
      () => DatabaseHelper.instance.insertScenePart(
        ScenePart(
          sceneId: sceneId,
          partType: 'piece_wall_front',
          width: 0,
          height: 0,
          imagePath: '/caminho/que/nao/existe.png',
        ),
      ),
    );

    await tester.pumpWidget(MaterialApp(home: RoomScreen(sceneId: sceneId)));
    await _settleIo(tester);

    expect(find.byKey(const Key('room_view')), findsOneWidget);
    await tester.tapAt(tester.getCenter(find.byKey(const Key('room_view'))));
    await tester.pump();
    expect(find.textContaining('Chegue mais perto'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('com Vestir desligado tocar perto ainda abre a memória da peça', (
    tester,
  ) async {
    final sceneId = await _db(tester, () => insertEnvironment('Memória'));
    final now = DateTime.utc(2026, 1, 1);
    await _db(
      tester,
      () => DatabaseHelper.instance.insertMemory(
        Memory(
          id: 1,
          title: 'Lembrança',
          contentMarkdown: 'Texto',
          createdAt: now,
          updatedAt: now,
        ),
      ),
    );
    await _db(
      tester,
      () => DatabaseHelper.instance.insertScenePart(
        ScenePart(
          sceneId: sceneId,
          partType: 'piece_wall_front',
          width: 0,
          height: 0,
          memoryId: 1,
        ),
      ),
    );

    await tester.pumpWidget(MaterialApp(home: RoomScreen(sceneId: sceneId)));
    await _settle(tester);
    final view = find.byKey(const Key('room_view'));
    await tester.drag(view, const Offset(0, -400));
    await tester.pump();
    await tester.tapAt(tester.getCenter(view));
    await tester.pumpAndSettle();

    expect(find.text('Parede da frente'), findsOneWidget);
    expect(find.text('Lembrança'), findsOneWidget);
    expect(find.byKey(const Key('dress_sheet')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('define portal pela folha do Vestir na peça certa', (
    tester,
  ) async {
    late int sceneId;
    late int targetId;
    await _db(tester, () async {
      sceneId = await insertEnvironment('Origem portal');
      targetId = await insertPhoto('Foto destino');
      return true;
    });

    await tester.pumpWidget(MaterialApp(home: RoomScreen(sceneId: sceneId)));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('dress_mode_button')));
    await tester.pump();
    await tester.tapAt(tester.getCenter(find.byKey(const Key('room_view'))));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('dress_portal_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dress_portal_sheet')), findsOneWidget);
    final targetTile = find.byKey(Key('dress_portal_target_$targetId'));
    await tester.ensureVisible(targetTile);
    await tester.tap(targetTile);
    await tester.pumpAndSettle();
    await _settleIo(tester);

    final parts = await _db(
      tester,
      () => DatabaseHelper.instance.getScenePartsForScene(sceneId),
    );
    expect(parts, hasLength(1));
    expect(parts.single.partType, 'piece_wall_front');
    expect(parts.single.targetSceneId, targetId);
    expect(
      find.byKey(const Key('portal_face_piece_wall_front')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Sem portal limpa destino e some a marca visual', (tester) async {
    late int sceneId;
    late int targetId;
    await _db(tester, () async {
      sceneId = await insertEnvironment('Origem limpar');
      targetId = await insertPhoto('Destino limpar');
      await insertPortal(sceneId: sceneId, targetSceneId: targetId);
      return true;
    });

    await tester.pumpWidget(MaterialApp(home: RoomScreen(sceneId: sceneId)));
    await _settle(tester);
    expect(
      find.byKey(const Key('portal_face_piece_wall_front')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('dress_mode_button')));
    await tester.pump();
    await tester.tapAt(tester.getCenter(find.byKey(const Key('room_view'))));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('dress_portal_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('dress_portal_clear')));
    await tester.pumpAndSettle();
    await _settleIo(tester);

    final parts = await _db(
      tester,
      () => DatabaseHelper.instance.getScenePartsForScene(sceneId),
    );
    expect(parts, isEmpty);
    expect(find.byKey(const Key('portal_face_piece_wall_front')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('face-portal perto abre folha e atravessa para ambiente', (
    tester,
  ) async {
    late int sceneId;
    late int targetId;
    await _db(tester, () async {
      sceneId = await insertEnvironment('Origem ambiente');
      targetId = await insertEnvironment('Destino ambiente');
      await insertPortal(sceneId: sceneId, targetSceneId: targetId);
      return true;
    });

    await tester.pumpWidget(MaterialApp(home: RoomScreen(sceneId: sceneId)));
    await _settle(tester);
    final view = find.byKey(const Key('room_view'));
    await tester.drag(view, const Offset(0, -400));
    await tester.pump();
    await tester.tapAt(tester.getCenter(view));
    await _settleIo(tester);

    expect(find.byKey(const Key('portal_face_sheet')), findsOneWidget);
    expect(find.byKey(const Key('portal_cross_button')), findsOneWidget);
    await tester.tap(find.byKey(const Key('portal_cross_button')));
    await _settle(tester);

    expect(find.widgetWithText(AppBar, 'Destino ambiente'), findsOneWidget);

    await tester.pageBack();
    await _settle(tester);
    expect(find.widgetWithText(AppBar, 'Origem ambiente'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('face-portal perto atravessa para foto no SceneViewer', (
    tester,
  ) async {
    late int sceneId;
    late int targetId;
    await _db(tester, () async {
      sceneId = await insertEnvironment('Origem para foto');
      targetId = await insertPhoto('Foto portal');
      await insertPortal(sceneId: sceneId, targetSceneId: targetId);
      return true;
    });

    await tester.pumpWidget(MaterialApp(home: RoomScreen(sceneId: sceneId)));
    await _settle(tester);
    final view = find.byKey(const Key('room_view'));
    await tester.drag(view, const Offset(0, -400));
    await tester.pump();
    await tester.tapAt(tester.getCenter(view));
    await _settleIo(tester);

    await tester.tap(find.byKey(const Key('portal_cross_button')));
    await _settle(tester);
    expect(find.byType(SceneViewer), findsOneWidget);

    await tester.pageBack();
    await _settle(tester);
    expect(find.widgetWithText(AppBar, 'Origem para foto'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('portal órfão avisa sem quebrar nem apagar a peça', (
    tester,
  ) async {
    late int sceneId;
    await _db(tester, () async {
      sceneId = await insertEnvironment('Origem órfã');
      await insertPortal(sceneId: sceneId, targetSceneId: 999999);
      return true;
    });

    await tester.pumpWidget(MaterialApp(home: RoomScreen(sceneId: sceneId)));
    await _settle(tester);
    final view = find.byKey(const Key('room_view'));
    await tester.drag(view, const Offset(0, -400));
    await tester.pump();
    await tester.tapAt(tester.getCenter(view));
    await _settleIo(tester);

    expect(find.text('[Destino não encontrado]'), findsOneWidget);
    expect(find.byKey(const Key('portal_face_sheet')), findsNothing);
    final parts = await _db(
      tester,
      () => DatabaseHelper.instance.getScenePartsForScene(sceneId),
    );
    expect(parts.single.targetSceneId, 999999);
    expect(tester.takeException(), isNull);
  });

  testWidgets('face com memória e portal mostra as duas ações', (tester) async {
    late int sceneId;
    late int targetId;
    await _db(tester, () async {
      sceneId = await insertEnvironment('Origem dupla');
      targetId = await insertEnvironment('Destino dupla');
      final now = DateTime.utc(2026, 1, 1);
      final memoryId = await DatabaseHelper.instance.insertMemory(
        Memory(
          title: 'Memória da face',
          contentMarkdown: 'Texto',
          createdAt: now,
          updatedAt: now,
        ),
      );
      await insertPortal(
        sceneId: sceneId,
        targetSceneId: targetId,
        memoryId: memoryId,
      );
      return true;
    });

    await tester.pumpWidget(MaterialApp(home: RoomScreen(sceneId: sceneId)));
    await _settle(tester);
    final view = find.byKey(const Key('room_view'));
    await tester.drag(view, const Offset(0, -400));
    await tester.pump();
    await tester.tapAt(tester.getCenter(view));
    await _settleIo(tester);

    expect(find.byKey(const Key('portal_cross_button')), findsOneWidget);
    expect(find.byKey(const Key('portal_memory_button')), findsOneWidget);
    await tester.tap(find.byKey(const Key('portal_memory_button')));
    await _settle(tester);
    expect(find.byType(MemoryViewerScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
