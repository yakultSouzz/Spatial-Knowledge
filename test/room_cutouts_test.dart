import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/geometry/orbit_camera.dart';
import 'package:ske/geometry/room_objects.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/screens/room_screen.dart';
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

File _writePng([String name = 'vaso.png']) {
  final dir = Directory.systemTemp.createTempSync('ske_cutout_');
  final file = File('${dir.path}/$name');
  file.writeAsBytesSync(base64Decode(_png1x1));
  addTearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });
  return file;
}

Offset _planPoint(WidgetTester tester, double x, double z) {
  final plan = find.byKey(const Key('plan_view'));
  final size = tester.getSize(plan);
  final scale = [
    (size.width - 32) / 3,
    (size.height - 32) / 3,
  ].reduce((a, b) => a < b ? a : b);
  final center = tester.getCenter(plan);
  return center + Offset(x, z) * scale;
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
        createdAt: DateTime.utc(2026),
        type: 'environment',
        width: 3,
        depth: 3,
        height: 2.7,
      ),
    );
  }

  Future<int> importCutout(
    WidgetTester tester, {
    required int sceneId,
    required File image,
    String name = 'Vaso',
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: RoomScreen(
          sceneId: sceneId,
          pickCutoutImage: () async => image.path,
        ),
      ),
    );
    await _settle(tester);
    await tester.tap(find.byKey(const Key('room_cutout_drawer_handle')));
    await tester.pumpAndSettle();
    final importTab = find.byKey(const Key('room_cutout_tab_import'));
    await tester.ensureVisible(importTab);
    await tester.tap(importTab);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('cutout_import_button')));
    await tester.pump();
    await _settleIo(tester);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('cutout_import_dialog')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('cutout_name_field')), name);
    await tester.tap(find.byKey(const Key('cutout_import_confirm')));
    await tester.pumpAndSettle();
    await _settleIo(tester);
    final cutouts = await _db(
      tester,
      () => DatabaseHelper.instance.getAllCutouts(),
    );
    return cutouts.single.id!;
  }

  Future<void> placeFirstCutout(
    WidgetTester tester, {
    required int cutoutId,
  }) async {
    final item = find.byKey(Key('cutout_item_$cutoutId'));
    await tester.ensureVisible(item);
    await tester.tap(item);
    await tester.pumpAndSettle();
    await _settleIo(tester);
  }

  testWidgets('importa, coloca, move e persiste recorte na planta', (
    tester,
  ) async {
    final image = _writePng();
    final sceneId = await _db(tester, () => insertEnvironment('Sala recortes'));
    final cutoutId = await importCutout(
      tester,
      sceneId: sceneId,
      image: image,
    );

    final cutouts = await _db(
      tester,
      () => DatabaseHelper.instance.getAllCutouts(),
    );
    expect(cutouts.single.name, 'Vaso');
    expect(cutouts.single.category, 'prop');
    expect(cutouts.single.aspect, 1.0);
    expect(find.byKey(Key('cutout_item_$cutoutId')), findsOneWidget);

    await placeFirstCutout(tester, cutoutId: cutoutId);
    var objects = await _db(
      tester,
      () => DatabaseHelper.instance.getRoomObjectsForEnvironment(sceneId),
    );
    expect(objects, hasLength(1));
    expect(objects.single.x, 0);
    expect(objects.single.z, 0);
    expect(find.textContaining('adicionado'), findsOneWidget);

    final start = _planPoint(tester, 0, 0);
    final size = tester.getSize(find.byKey(const Key('plan_view')));
    final scale = [
      (size.width - 32) / 3,
      (size.height - 32) / 3,
    ].reduce((a, b) => a < b ? a : b);
    await tester.dragFrom(start, Offset(0.75 * scale, 0.5 * scale));
    await tester.pumpAndSettle();
    await _settleIo(tester);

    objects = await _db(
      tester,
      () => DatabaseHelper.instance.getRoomObjectsForEnvironment(sceneId),
    );
    expect(objects.single.x, closeTo(0.75, 1e-9));
    expect(objects.single.z, closeTo(0.5, 1e-9));
    expect(tester.takeException(), isNull);
  });

  testWidgets('edita, duplica, exclui e desfaz recorte', (tester) async {
    final image = _writePng();
    final sceneId = await _db(tester, () => insertEnvironment('Sala edição'));
    final cutoutId = await importCutout(
      tester,
      sceneId: sceneId,
      image: image,
    );
    await placeFirstCutout(tester, cutoutId: cutoutId);

    await tester.tap(find.byKey(const Key('room_edit_object_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('room_object_edit_sheet')), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('room_object_name_field')),
      'Vaso azul',
    );
    await tester.enterText(
      find.byKey(const Key('room_object_height_field')),
      '2',
    );
    await tester.enterText(
      find.byKey(const Key('room_object_rotation_field')),
      '90',
    );
    await tester.enterText(
      find.byKey(const Key('room_object_x_field')),
      '0,5',
    );
    await tester.enterText(
      find.byKey(const Key('room_object_z_field')),
      '-0,5',
    );
    await tester.ensureVisible(find.byKey(const Key('room_object_layer_3')));
    await tester.tap(find.byKey(const Key('room_object_layer_3')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('room_object_save_button')));
    await tester.tap(find.byKey(const Key('room_object_save_button')));
    await tester.pumpAndSettle();
    await _settleIo(tester);

    var objects = await _db(
      tester,
      () => DatabaseHelper.instance.getRoomObjectsForEnvironment(sceneId),
    );
    expect(objects, hasLength(1));
    expect(objects.single.label, 'Vaso azul');
    expect(objects.single.heightM, 2);
    expect(objects.single.rotationYDeg, 90);
    expect(objects.single.x, 0.5);
    expect(objects.single.z, -0.5);
    expect(objects.single.layer, 3);

    await tester.tap(find.byKey(const Key('room_edit_object_button')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const Key('room_object_duplicate_button')),
    );
    await tester.tap(find.byKey(const Key('room_object_duplicate_button')));
    await tester.pumpAndSettle();
    await _settleIo(tester);

    objects = await _db(
      tester,
      () => DatabaseHelper.instance.getRoomObjectsForEnvironment(sceneId),
    );
    expect(objects, hasLength(2));
    expect(objects.last.x, closeTo(0.75, 1e-9));

    await tester.tap(find.byKey(const Key('room_edit_object_button')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const Key('room_object_delete_button')),
    );
    await tester.tap(find.byKey(const Key('room_object_delete_button')));
    await tester.pumpAndSettle();
    await _settleIo(tester);

    objects = await _db(
      tester,
      () => DatabaseHelper.instance.getRoomObjectsForEnvironment(sceneId),
    );
    expect(objects, hasLength(1));
    expect(find.byKey(const Key('room_undo_object_button')), findsOneWidget);

    await tester.ensureVisible(
      find.byKey(const Key('room_undo_object_button')),
    );
    await tester.tap(find.byKey(const Key('room_undo_object_button')));
    await tester.pumpAndSettle();
    await _settleIo(tester);

    objects = await _db(
      tester,
      () => DatabaseHelper.instance.getRoomObjectsForEnvironment(sceneId),
    );
    expect(objects, hasLength(2));
    expect(find.byKey(const Key('room_undo_object_button')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('snap ligado arredonda e desligado permite posição livre', (
    tester,
  ) async {
    final image = _writePng();
    final sceneId = await _db(tester, () => insertEnvironment('Sala snap'));
    final cutoutId = await importCutout(
      tester,
      sceneId: sceneId,
      image: image,
    );
    await placeFirstCutout(tester, cutoutId: cutoutId);

    final planSize = tester.getSize(find.byKey(const Key('plan_view')));
    final scale = [
      (planSize.width - 32) / 3,
      (planSize.height - 32) / 3,
    ].reduce((a, b) => a < b ? a : b);

    expect(find.text('Snap: ON'), findsOneWidget);
    await tester.dragFrom(
      _planPoint(tester, 0, 0),
      Offset(0.38 * scale, 0),
    );
    await tester.pumpAndSettle();
    await _settleIo(tester);
    var objects = await _db(
      tester,
      () => DatabaseHelper.instance.getRoomObjectsForEnvironment(sceneId),
    );
    expect(objects.single.x, closeTo(0.5, 1e-9));

    await tester.tap(find.byKey(const Key('room_snap_toggle')));
    await tester.pump();
    expect(find.text('Snap: OFF'), findsOneWidget);
    await tester.dragFrom(
      _planPoint(tester, objects.single.x, 0),
      Offset(0.13 * scale, 0.37 * scale),
    );
    await tester.pumpAndSettle();
    await _settleIo(tester);
    objects = await _db(
      tester,
      () => DatabaseHelper.instance.getRoomObjectsForEnvironment(sceneId),
    );
    expect(objects.single.x, closeTo(0.63, 0.08));
    expect(objects.single.z, closeTo(0.37, 0.08));
    expect(tester.takeException(), isNull);
  });

  testWidgets('gaveta aberta e recolhida sem overflow em 360x640', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final image = _writePng();
    final sceneId = await _db(tester, () => insertEnvironment('Sala pequena'));
    await tester.pumpWidget(
      MaterialApp(
        home: RoomScreen(
          sceneId: sceneId,
          pickCutoutImage: () async => image.path,
        ),
      ),
    );
    await _settle(tester);
    await tester.tap(find.byKey(const Key('room_cutout_drawer_handle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('room_cutout_tab_prop')), findsOneWidget);
    final importTab = find.byKey(const Key('room_cutout_tab_import'));
    await tester.ensureVisible(importTab);
    await tester.tap(importTab);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('cutout_import_button')), findsOneWidget);
    await tester.tap(find.byKey(const Key('room_cutout_drawer_handle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('room_cutout_tab_prop')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('hit-test funciona com gaveta recolhida e aberta', (
    tester,
  ) async {
    final image = _writePng();
    final sceneId = await _db(tester, () => insertEnvironment('Sala toque'));
    final cutoutId = await importCutout(
      tester,
      sceneId: sceneId,
      image: image,
    );
    await placeFirstCutout(tester, cutoutId: cutoutId);

    await tester.tap(find.byKey(const Key('room_cutout_drawer_handle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('room_cutout_tab_prop')), findsNothing);

    var planSize = tester.getSize(find.byKey(const Key('plan_view')));
    var scale = [
      (planSize.width - 32) / 3,
      (planSize.height - 32) / 3,
    ].reduce((a, b) => a < b ? a : b);
    await tester.dragFrom(
      _planPoint(tester, 0, 0),
      Offset(0.25 * scale, 0),
    );
    await tester.pumpAndSettle();
    await _settleIo(tester);
    var objects = await _db(
      tester,
      () => DatabaseHelper.instance.getRoomObjectsForEnvironment(sceneId),
    );
    expect(objects.single.x, closeTo(0.25, 1e-9));

    await tester.tap(find.byKey(const Key('room_cutout_drawer_handle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('room_cutout_tab_prop')), findsOneWidget);
    planSize = tester.getSize(find.byKey(const Key('plan_view')));
    scale = [
      (planSize.width - 32) / 3,
      (planSize.height - 32) / 3,
    ].reduce((a, b) => a < b ? a : b);
    await tester.dragFrom(
      _planPoint(tester, 0.25, 0),
      Offset(0, 0.5 * scale),
    );
    await tester.pumpAndSettle();
    await _settleIo(tester);
    objects = await _db(
      tester,
      () => DatabaseHelper.instance.getRoomObjectsForEnvironment(sceneId),
    );
    expect(objects.single.z, closeTo(0.5, 1e-9));
    expect(tester.takeException(), isNull);
  });

  testWidgets('recorte aparece ao andar e toque abre folha do objeto', (
    tester,
  ) async {
    final image = _writePng();
    final sceneId = await _db(tester, () => insertEnvironment('Sala andar'));
    final cutoutId = await importCutout(
      tester,
      sceneId: sceneId,
      image: image,
      name: 'Vaso andar',
    );
    await placeFirstCutout(tester, cutoutId: cutoutId);
    final planSize = tester.getSize(find.byKey(const Key('plan_view')));
    final scale = [
      (planSize.width - 32) / 3,
      (planSize.height - 32) / 3,
    ].reduce((a, b) => a < b ? a : b);
    await tester.dragFrom(
      _planPoint(tester, 0, 0),
      Offset(0, -0.75 * scale),
    );
    await tester.pumpAndSettle();
    await _settleIo(tester);
    await tester.tap(find.byKey(const Key('room_cutout_drawer_handle')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Andar'));
    await tester.pumpAndSettle();
    await _settleIo(tester);

    final objects = await _db(
      tester,
      () => DatabaseHelper.instance.getRoomObjectsForEnvironment(sceneId),
    );
    final object = objects.single;
    expect(object.z, closeTo(-0.75, 1e-9));
    expect(find.byKey(Key('room_object_3d_${object.id}')), findsOneWidget);
    expect(tester.takeException(), isNull);

    final room = find.byKey(const Key('room_view'));
    final size = tester.getSize(room);
    final focal =
        math.max(
          0.88,
          (size.width / size.height) / math.tan(35 * math.pi / 180),
        ) *
        size.height /
        2;
    const camera = RoomViewCamera(x: 0, z: 1.1, yaw: 0);
    final view = camera.viewPoint(
      Vec3(object.x, object.y + object.heightM * 0.9, object.z),
    );
    final local = camera.projectViewPoint(view, size, focal);
    expect(
      hitTestRoomObjects(
        [object],
        point: local,
        camera: camera,
        size: size,
        focal: focal,
        aspectOf: (_) => 1,
      ),
      isNotNull,
    );
    final point = tester.getTopLeft(room) + local;
    await tester.tapAt(point);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('room_object_sheet')), findsOneWidget);
    expect(find.text('Vaso andar'), findsOneWidget);
    await tester.tap(find.byKey(const Key('room_object_sheet_close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('room_object_sheet')), findsNothing);
  });
}
