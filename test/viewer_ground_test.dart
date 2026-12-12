import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/hotspot.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/screens/scene_viewer.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
  });
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

Future<int> _buildScene({
  required String name,
  required double? floorY,
  int mode = 1,
}) async {
  final sceneId = await DatabaseHelper.instance.insertScene(
    Scene(
      name: name,
      imagePath: '/nao-existe.png',
      createdAt: DateTime.utc(2026, 1, 1),
      type: 'image',
    ),
  );
  await DatabaseHelper.instance.updateSceneGuides(
    sceneId,
    mode: mode,
    vp1X: mode > 0 ? 0.5 : null,
    vp1Y: mode > 0 ? 0.5 : null,
    horizonY: mode > 0 ? 0.5 : null,
    floorY: floorY,
  );
  for (final hotspot in [
    Hotspot(
      sceneId: sceneId,
      xCoord: 0.2,
      yCoord: 0.9,
      type: 'memory',
      label: 'Perto',
      onGround: true,
    ),
    Hotspot(
      sceneId: sceneId,
      xCoord: 0.5,
      yCoord: 0.6,
      type: 'memory',
      label: 'Longe',
      onGround: true,
    ),
    Hotspot(
      sceneId: sceneId,
      xCoord: 0.8,
      yCoord: 0.2,
      type: 'memory',
      label: 'Acima',
      onGround: true,
    ),
    Hotspot(
      sceneId: sceneId,
      xCoord: 0.35,
      yCoord: 0.7,
      type: 'memory',
      label: 'Flutuante',
      onGround: false,
    ),
  ]) {
    await DatabaseHelper.instance.insertHotspot(hotspot);
  }
  return sceneId;
}

double _scale(WidgetTester tester, int id) {
  return tester
      .widget<Transform>(find.byKey(Key('hotspot_visual_scale_$id')))
      .transform
      .storage[0];
}

void main() {
  testWidgets('chão só escala hotspots quando floor_y está preenchido', (
    tester,
  ) async {
    late Scene semChao;
    late Scene comChao;
    late Scene semGuias;
    late List<int> idsSemChao;
    late Map<String, int> idsComChao;

    await tester.runAsync(() async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfiNoIsolate;
      await DatabaseHelper.instance.initDb(databasePath: inMemoryDatabasePath);

      final semChaoId = await _buildScene(name: 'Sem chão', floorY: null);
      final comChaoId = await _buildScene(name: 'Com chão', floorY: 0.5);
      final semGuiasId = await _buildScene(
        name: 'Sem guias',
        floorY: 0.5,
        mode: 0,
      );
      idsSemChao = (await DatabaseHelper.instance.getHotspotsForScene(
        semChaoId,
      )).map((h) => h.id!).toList();
      idsComChao = {
        for (final hotspot in await DatabaseHelper.instance.getHotspotsForScene(
          comChaoId,
        ))
          hotspot.label: hotspot.id!,
      };
      semChao = (await DatabaseHelper.instance.getSceneById(semChaoId))!;
      comChao = (await DatabaseHelper.instance.getSceneById(comChaoId))!;
      semGuias = (await DatabaseHelper.instance.getSceneById(semGuiasId))!;
    });

    await tester.pumpWidget(
      MaterialApp(
        key: const ValueKey('sem-chao'),
        home: SceneViewer(scene: semChao),
      ),
    );
    await _settle(tester);

    for (final id in idsSemChao) {
      expect(_scale(tester, id), closeTo(1, 1e-9));
    }
    for (final id in idsSemChao) {
      expect(find.byKey(Key('hotspot_ground_shadow_$id')), findsNothing);
    }
    final labelSemChao = tester.getSize(find.text('Perto'));

    await tester.pumpWidget(
      MaterialApp(
        key: const ValueKey('com-chao'),
        home: SceneViewer(
          key: const ValueKey('com-chao-viewer'),
          scene: comChao,
        ),
      ),
    );
    await _settle(tester);

    final perto = idsComChao['Perto']!;
    final longe = idsComChao['Longe']!;
    final acima = idsComChao['Acima']!;
    final flutuante = idsComChao['Flutuante']!;

    expect(comChao.floorY, 0.5);
    expect(_scale(tester, perto), greaterThan(_scale(tester, longe)));
    expect(_scale(tester, longe), lessThan(1));
    expect(_scale(tester, acima), closeTo(1, 1e-9));
    expect(_scale(tester, flutuante), closeTo(1, 1e-9));
    expect(find.byKey(Key('hotspot_ground_shadow_$perto')), findsOneWidget);
    expect(find.byKey(Key('hotspot_ground_shadow_$longe')), findsOneWidget);
    expect(find.byKey(Key('hotspot_ground_shadow_$acima')), findsNothing);
    expect(find.byKey(Key('hotspot_ground_shadow_$flutuante')), findsNothing);

    expect(
      tester.getCenter(find.byKey(Key('hotspot_ground_shadow_$perto'))).dx,
      closeTo(tester.getCenter(find.byKey(Key('hotspot_$perto'))).dx, 0.01),
    );
    expect(labelSemChao, tester.getSize(find.text('Perto')));

    await tester.tap(find.byKey(const Key('builder_mode_button')));
    await _settle(tester);
    expect(find.byKey(const Key('floor_hint')), findsNothing);

    await tester.pumpWidget(
      MaterialApp(
        key: const ValueKey('sem-guias'),
        home: SceneViewer(
          key: const ValueKey('sem-guias-viewer'),
          scene: semGuias,
        ),
      ),
    );
    await _settle(tester);
    await tester.tap(find.byKey(const Key('builder_mode_button')));
    await _settle(tester);

    expect(find.byKey(const Key('floor_hint')), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(const Key('floor_hint'))).dy,
      lessThan(
        tester.getTopLeft(find.byKey(const Key('add_hotspot_button'))).dy,
      ),
    );
  });

  testWidgets('interruptor Pousado no chão persiste e muda o desenho', (
    tester,
  ) async {
    late Scene scene;
    late int flutuanteId;

    await tester.runAsync(() async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfiNoIsolate;
      await DatabaseHelper.instance.initDb(databasePath: inMemoryDatabasePath);
      final sceneId = await _buildScene(name: 'Toggle', floorY: 0.5);
      scene = (await DatabaseHelper.instance.getSceneById(sceneId))!;
      flutuanteId = (await DatabaseHelper.instance.getHotspotsForScene(sceneId))
          .firstWhere((hotspot) => hotspot.label == 'Flutuante')
          .id!;
    });

    await tester.pumpWidget(MaterialApp(home: SceneViewer(scene: scene)));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('builder_mode_button')));
    await _settle(tester);

    expect(_scale(tester, flutuanteId), closeTo(1, 1e-9));
    expect(find.byKey(Key('hotspot_ground_shadow_$flutuanteId')), findsNothing);

    await tester.longPress(find.byKey(Key('hotspot_$flutuanteId')));
    await _settle(tester);
    expect(find.byKey(const Key('hotspot_on_ground_switch')), findsOneWidget);
    await tester.tap(find.byKey(const Key('hotspot_on_ground_switch')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('save_hotspot_ground_button')));
    await _settle(tester);

    expect(_scale(tester, flutuanteId), lessThan(1));
    expect(
      find.byKey(Key('hotspot_ground_shadow_$flutuanteId')),
      findsOneWidget,
    );

    final persisted = await tester.runAsync(
      () => DatabaseHelper.instance.getHotspotsForScene(scene.id!),
    );
    expect(
      persisted!.firstWhere((hotspot) => hotspot.id == flutuanteId).onGround,
      isTrue,
    );
  });

  testWidgets('chão ligado acompanha o arraste do VP e atualiza floor_y', (
    tester,
  ) async {
    late Scene scene;
    late int hotspotId;

    await tester.runAsync(() async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfiNoIsolate;
      await DatabaseHelper.instance.initDb(databasePath: inMemoryDatabasePath);
      final sceneId = await _buildScene(name: 'Chão dinâmico', floorY: 0.5);
      scene = (await DatabaseHelper.instance.getSceneById(sceneId))!;
      hotspotId = (await DatabaseHelper.instance.getHotspotsForScene(sceneId))
          .firstWhere((hotspot) => hotspot.label == 'Perto')
          .id!;
    });

    await tester.pumpWidget(MaterialApp(home: SceneViewer(scene: scene)));
    await _settle(tester);
    final before = _scale(tester, hotspotId);

    await tester.tap(find.byKey(const Key('builder_mode_button')));
    await _settle(tester);
    expect(find.byKey(const Key('vp_0')), findsOneWidget);

    await tester.drag(find.byKey(const Key('vp_0')), const Offset(0, 40));
    await _settle(tester);

    late Scene saved;
    await tester.runAsync(() async {
      saved = (await DatabaseHelper.instance.getSceneById(scene.id!))!;
    });

    expect(saved.floorY, isNotNull);
    expect(saved.vp1Y, greaterThan(0.5));
    expect(saved.floorY, closeTo(saved.vp1Y!, 1e-9));
    expect(_scale(tester, hotspotId), lessThan(before));
  });

  testWidgets('chão desligado mantém floor_y nulo ao arrastar o VP', (
    tester,
  ) async {
    late Scene scene;
    late int hotspotId;

    await tester.runAsync(() async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfiNoIsolate;
      await DatabaseHelper.instance.initDb(databasePath: inMemoryDatabasePath);
      final sceneId = await _buildScene(
        name: 'Sem chão dinâmico',
        floorY: null,
      );
      scene = (await DatabaseHelper.instance.getSceneById(sceneId))!;
      hotspotId = (await DatabaseHelper.instance.getHotspotsForScene(sceneId))
          .firstWhere((hotspot) => hotspot.label == 'Perto')
          .id!;
    });

    await tester.pumpWidget(MaterialApp(home: SceneViewer(scene: scene)));
    await _settle(tester);

    await tester.tap(find.byKey(const Key('builder_mode_button')));
    await _settle(tester);
    await tester.drag(find.byKey(const Key('vp_0')), const Offset(0, 40));
    await _settle(tester);

    late Scene saved;
    await tester.runAsync(() async {
      saved = (await DatabaseHelper.instance.getSceneById(scene.id!))!;
    });

    expect(saved.floorY, isNull);
    expect(_scale(tester, hotspotId), closeTo(1, 1e-9));
  });
}
