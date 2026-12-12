import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/hotspot.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/screens/room_screen.dart';
import 'package:ske/screens/scene_viewer.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
  });
  await tester.pump();
  await tester.pumpAndSettle(const Duration(milliseconds: 100));
}

Future<void> _reset() async {
  await DatabaseHelper.instance.replaceAllData(
    scenes: const [],
    hotspots: const [],
    memories: const [],
    associations: const [],
    sceneParts: const [],
  );
}

Future<int> _insertPhoto(String name) {
  return DatabaseHelper.instance.insertScene(
    Scene(
      name: name,
      imagePath: '/nao-existe.png',
      createdAt: DateTime.utc(2026, 1, 1),
      type: 'image',
    ),
  );
}

Future<int> _insertEnvironment(String name) {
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

void main() {
  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
    await DatabaseHelper.instance.initDb(databasePath: inMemoryDatabasePath);
  });

  testWidgets('dropdown de portal lista fotos e ambientes', (tester) async {
    late Scene photo;

    await tester.runAsync(() async {
      await _reset();
      final photoId = await _insertPhoto('Foto S5.1');
      await _insertPhoto('Outra foto S5.1');
      await _insertEnvironment('Ambiente S5.1');
      photo = (await DatabaseHelper.instance.getSceneById(photoId))!;
    });

    await tester.pumpWidget(MaterialApp(home: SceneViewer(scene: photo)));
    await _settle(tester);

    await tester.tap(find.byKey(const Key('add_hotspot_button')));
    await tester.pump();
    await tester.tapAt(const Offset(120, 160));
    await _settle(tester);

    await tester.tap(find.byKey(const Key('new_hotspot_type_dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Portal').last);
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const Key('new_hotspot_target_scene_dropdown')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Ambiente S5.1 · ambiente'), findsOneWidget);
    expect(find.text('Outra foto S5.1'), findsOneWidget);
  });

  testWidgets('portal para ambiente abre RoomScreen e volta', (tester) async {
    late Scene photo;
    late int hotspotId;

    await tester.runAsync(() async {
      await _reset();
      final photoId = await _insertPhoto('Foto portal');
      final environmentId = await _insertEnvironment('Ambiente destino');
      hotspotId = await DatabaseHelper.instance.insertHotspot(
        Hotspot(
          sceneId: photoId,
          xCoord: 0.3,
          yCoord: 0.6,
          type: 'portal',
          label: 'Redemoinho',
          targetSceneId: environmentId,
        ),
      );
      photo = (await DatabaseHelper.instance.getSceneById(photoId))!;
    });

    await tester.pumpWidget(MaterialApp(home: SceneViewer(scene: photo)));
    await _settle(tester);

    final hotspot = find.byKey(Key('hotspot_$hotspotId'));
    expect(hotspot, findsOneWidget);
    await tester.tap(hotspot);
    await _settle(tester);

    expect(find.byType(RoomScreen), findsOneWidget);
    expect(find.widgetWithText(AppBar, 'Ambiente destino'), findsOneWidget);

    await tester.pageBack();
    await _settle(tester);
    expect(find.byType(SceneViewer), findsOneWidget);
    expect(find.byKey(Key('hotspot_$hotspotId')), findsOneWidget);
  });

  testWidgets('portal órfão avisa sem quebrar', (tester) async {
    late Scene photo;
    late int hotspotId;

    await tester.runAsync(() async {
      await _reset();
      final photoId = await _insertPhoto('Foto órfã');
      hotspotId = await DatabaseHelper.instance.insertHotspot(
        Hotspot(
          sceneId: photoId,
          xCoord: 0.3,
          yCoord: 0.6,
          type: 'portal',
          label: 'Portal perdido',
          targetSceneId: 999999,
        ),
      );
      photo = (await DatabaseHelper.instance.getSceneById(photoId))!;
    });

    await tester.pumpWidget(MaterialApp(home: SceneViewer(scene: photo)));
    await _settle(tester);

    await tester.tap(find.byKey(Key('hotspot_$hotspotId')));
    await _settle(tester);

    expect(find.text('[Destino não encontrado]'), findsOneWidget);
    expect(find.byType(SceneViewer), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('excluir o ambiente não quebra o viewer de origem', (
    tester,
  ) async {
    late Scene photo;
    late int hotspotId;

    await tester.runAsync(() async {
      await _reset();
      final photoId = await _insertPhoto('Foto com portal excluído');
      final environmentId = await _insertEnvironment('Ambiente removido');
      hotspotId = await DatabaseHelper.instance.insertHotspot(
        Hotspot(
          sceneId: photoId,
          xCoord: 0.3,
          yCoord: 0.6,
          type: 'portal',
          label: 'Portal removido',
          targetSceneId: environmentId,
        ),
      );
      await DatabaseHelper.instance.deleteScene(environmentId);
      photo = (await DatabaseHelper.instance.getSceneById(photoId))!;
    });

    await tester.pumpWidget(MaterialApp(home: SceneViewer(scene: photo)));
    await _settle(tester);

    expect(find.byKey(Key('hotspot_$hotspotId')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(Key('hotspot_$hotspotId')));
    await _settle(tester);

    expect(find.text('[Destino não encontrado]'), findsOneWidget);
    expect(find.byType(SceneViewer), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
