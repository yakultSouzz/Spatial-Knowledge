import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/hotspot.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/screens/scene_viewer.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
  });
  await tester.pump();
  await tester.pumpAndSettle();
}

Future<({Scene scene, int perto, int longe, int flutuante})>
_buildScene() async {
  final sceneId = await DatabaseHelper.instance.insertScene(
    Scene(
      name: 'Andar',
      imagePath: '/nao-existe.png',
      createdAt: DateTime.utc(2026, 1, 1),
      type: 'image',
    ),
  );
  await DatabaseHelper.instance.updateSceneGuides(
    sceneId,
    mode: 1,
    vp1X: 0.5,
    vp1Y: 0.5,
    horizonY: 0.5,
    floorY: 0.5,
  );
  final ids = <String, int>{};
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
      xCoord: 0.8,
      yCoord: 0.75,
      type: 'memory',
      label: 'Longe',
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
    ids[hotspot.label] = await DatabaseHelper.instance.insertHotspot(hotspot);
  }
  final scene = (await DatabaseHelper.instance.getSceneById(sceneId))!;
  return (
    scene: scene,
    perto: ids['Perto']!,
    longe: ids['Longe']!,
    flutuante: ids['Flutuante']!,
  );
}

double _scale(WidgetTester tester, int id) {
  return tester
      .widget<Transform>(find.byKey(Key('hotspot_visual_scale_$id')))
      .transform
      .storage[0];
}

Offset _topLeft(WidgetTester tester, int id) {
  return tester.getTopLeft(find.byKey(Key('hotspot_$id')));
}

void main() {
  testWidgets('andar aproxima o chão, move para o ponto de fuga e reinicia', (
    tester,
  ) async {
    late Scene scene;
    late int perto;
    late int flutuante;

    await tester.runAsync(() async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfiNoIsolate;
      await DatabaseHelper.instance.initDb(databasePath: inMemoryDatabasePath);
      final data = await _buildScene();
      scene = data.scene;
      perto = data.perto;
      flutuante = data.flutuante;
    });

    await tester.pumpWidget(MaterialApp(home: SceneViewer(scene: scene)));
    await _settle(tester);

    final basePertoScale = _scale(tester, perto);
    final baseFlutuanteScale = _scale(tester, flutuante);
    final basePerto = _topLeft(tester, perto);
    final labelSize = tester.getSize(find.text('Perto'));

    expect(find.byKey(const Key('walk_toggle_button')), findsOneWidget);
    await tester.tap(find.byKey(const Key('walk_toggle_button')));
    await _settle(tester);

    expect(find.byKey(const Key('walk_bar')), findsOneWidget);
    expect(find.byKey(const Key('add_hotspot_button')), findsNothing);
    expect(_scale(tester, perto), closeTo(basePertoScale, 1e-9));
    expect(_topLeft(tester, perto), basePerto);

    await tester.tap(find.byKey(const Key('walk_forward_button')));
    await _settle(tester);

    expect(_scale(tester, perto), greaterThan(basePertoScale));
    expect(_scale(tester, flutuante), greaterThan(baseFlutuanteScale));
    final groundGain = _scale(tester, perto) / basePertoScale;
    final floatingGain = _scale(tester, flutuante) / baseFlutuanteScale;
    expect(groundGain, greaterThan(floatingGain));
    expect(tester.getSize(find.text('Perto')), labelSize);
    final movedPerto = _topLeft(tester, perto);
    expect(movedPerto.dx, lessThan(basePerto.dx));
    expect(movedPerto.dy, greaterThan(basePerto.dy));
    expect(find.textContaining('Distância'), findsOneWidget);

    await tester.tap(find.byKey(const Key('walk_toggle_button')));
    await _settle(tester);

    expect(find.byKey(const Key('walk_bar')), findsNothing);
    expect(find.byKey(const Key('add_hotspot_button')), findsOneWidget);
    expect(_scale(tester, perto), closeTo(basePertoScale, 1e-9));
    expect(_topLeft(tester, perto), basePerto);
  });

  testWidgets('arrastar avança e objeto passado fica oculto até recuar', (
    tester,
  ) async {
    late Scene scene;
    late int perto;

    await tester.runAsync(() async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfiNoIsolate;
      await DatabaseHelper.instance.initDb(databasePath: inMemoryDatabasePath);
      final data = await _buildScene();
      scene = data.scene;
      perto = data.perto;
    });

    await tester.pumpWidget(MaterialApp(home: SceneViewer(scene: scene)));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('walk_toggle_button')));
    await _settle(tester);

    final gesture = find.byKey(const Key('walk_gesture_area'));
    await tester.drag(gesture, const Offset(0, -120));
    await _settle(tester);
    expect(find.textContaining('Distância'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('walk_distance_label'))).data,
      isNot('Distância 0%'),
    );

    for (var i = 0; i < 12; i++) {
      final button = find.byKey(const Key('walk_forward_button'));
      if (tester.widget<TextButton>(button).onPressed == null) {
        break;
      }
      await tester.tap(button);
      await tester.pump();
    }
    await _settle(tester);

    final opacity = tester
        .widget<AnimatedOpacity>(find.byKey(Key('hotspot_walk_opacity_$perto')))
        .opacity;
    final ignoring = tester
        .widget<IgnorePointer>(find.byKey(Key('hotspot_walk_ignore_$perto')))
        .ignoring;
    expect(opacity, 0);
    expect(ignoring, isTrue);

    await tester.tap(find.byKey(const Key('walk_back_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(
      tester
          .widget<AnimatedOpacity>(
            find.byKey(Key('hotspot_walk_opacity_$perto')),
          )
          .opacity,
      1,
    );
    expect(
      tester
          .widget<IgnorePointer>(find.byKey(Key('hotspot_walk_ignore_$perto')))
          .ignoring,
      isFalse,
    );
  });
}
