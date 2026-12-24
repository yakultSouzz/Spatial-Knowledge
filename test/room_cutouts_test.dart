import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/geometry/orbit_camera.dart';
import 'package:ske/geometry/room_objects.dart';
import 'package:ske/models/cutout.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/screens/room_cutout_drawer.dart';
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
    String? name = 'Vaso',
    File? memoryImage,
    void Function(String)? onSuggestedName,
  }) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      MaterialApp(
        home: RoomScreen(
          sceneId: sceneId,
          pickCutoutImage: () async => image.path,
          pickMemoryImage: memoryImage == null
              ? null
              : () async => memoryImage.path,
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
    final field = find.byKey(const Key('cutout_name_field'));
    final controller = tester.widget<TextField>(field).controller!;
    onSuggestedName?.call(controller.text);
    if (name != null) {
      await tester.enterText(field, name);
    }
    await tester.tap(find.byKey(const Key('cutout_import_confirm')));
    await tester.pumpAndSettle();
    await _settleIo(tester);
    final cutouts = await _db(
      tester,
      () => DatabaseHelper.instance.getAllCutouts(),
    );
    return cutouts.last.id!;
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
    expect(find.byKey(const Key('room_cutout_place_hint')), findsNothing);
    expect(find.text('Superf.'), findsOneWidget);
    for (final tab in ['surface', 'architecture', 'prop', 'import']) {
      final rect = tester.getRect(
        find.byKey(Key('room_cutout_tab_$tab')),
      );
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.right, lessThanOrEqualTo(360));
    }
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

  testWidgets('nome padrao usa o nome do arquivo sem extensao', (tester) async {
    final image = _writePng('junho.png');
    final sceneId = await _db(tester, () => insertEnvironment('Sala nome'));
    String? suggested;
    await importCutout(
      tester,
      sceneId: sceneId,
      image: image,
      name: null,
      onSuggestedName: (value) => suggested = value,
    );
    expect(suggested, 'junho');
    final cutouts = await _db(
      tester,
      () => DatabaseHelper.instance.getAllCutouts(),
    );
    expect(cutouts.single.name, 'junho');
  });

  testWidgets('nome gerado sugere Recorte 1 e Recorte 2', (tester) async {
    final image = _writePng('scene_1797775079986.png');
    final sceneId = await _db(tester, () => insertEnvironment('Sala gerada'));
    String? firstSuggested;
    await importCutout(
      tester,
      sceneId: sceneId,
      image: image,
      name: null,
      onSuggestedName: (value) => firstSuggested = value,
    );
    expect(firstSuggested, 'Recorte 1');
    String? secondSuggested;
    await importCutout(
      tester,
      sceneId: sceneId,
      image: image,
      name: null,
      onSuggestedName: (value) => secondSuggested = value,
    );
    expect(secondSuggested, 'Recorte 2');
    final cutouts = await _db(
      tester,
      () => DatabaseHelper.instance.getAllCutouts(),
    );
    expect(cutouts.map((c) => c.name).toList(), ['Recorte 1', 'Recorte 2']);
  });

  testWidgets('dica da gaveta aparece com recorte e some ao recolher', (
    tester,
  ) async {
    final image = _writePng();
    final sceneId = await _db(tester, () => insertEnvironment('Sala dica'));
    await importCutout(tester, sceneId: sceneId, image: image);
    expect(
      find.text('Toque num recorte para colocar na sala'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('room_cutout_place_hint')), findsOneWidget);
    await tester.tap(find.byKey(const Key('room_cutout_drawer_handle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('room_cutout_place_hint')), findsNothing);
  });

  testWidgets('planta mantem dica de coluna e marcador seleciona em 44 dp', (
    tester,
  ) async {
    final image = _writePng();
    final sceneId = await _db(tester, () => insertEnvironment('Sala marcador'));
    final cutoutId = await importCutout(
      tester,
      sceneId: sceneId,
      image: image,
    );
    await placeFirstCutout(tester, cutoutId: cutoutId);
    await tester.tap(find.text('Andar'));
    await tester.pump();
    await tester.tap(find.text('Planta'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Toque na grade para criar uma coluna • toque num recorte da gaveta '
        'para colocá-lo',
      ),
      findsOneWidget,
    );
    final center = _planPoint(tester, 0, 0);
    await tester.tapAt(center + const Offset(0, 20));
    await tester.pumpAndSettle();
    expect(find.textContaining('selecionado'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('aba de edicao tem rodape fixo e formulario rolavel em 360x640', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final image = _writePng();
    final sceneId = await _db(tester, () => insertEnvironment('Sala folha'));
    final cutoutId = await importCutout(
      tester,
      sceneId: sceneId,
      image: image,
    );
    await placeFirstCutout(tester, cutoutId: cutoutId);
    await tester.tap(find.byKey(const Key('room_edit_object_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('room_object_edit_sheet')), findsOneWidget);
    expect(
      find.text(
        'Camada define quem aparece na frente quando recortes se sobrepõem.',
      ),
      findsOneWidget,
    );
    for (final key in [
      'room_object_save_button',
      'room_object_duplicate_button',
      'room_object_delete_button',
      'room_object_cancel_button',
    ]) {
      expect(find.byKey(Key(key)).hitTestable(), findsOneWidget);
    }
    final scroll = find.byKey(const Key('room_object_edit_scroll'));
    expect(scroll, findsOneWidget);
    final scrollable = find
        .descendant(of: scroll, matching: find.byType(Scrollable))
        .first;
    final position = tester.state<ScrollableState>(scrollable).position;
    expect(position.maxScrollExtent, greaterThan(0));
    await tester.drag(scroll, const Offset(0, -120));
    await tester.pumpAndSettle();
    expect(position.pixels, greaterThan(0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('memoria do recorte: billboard, Loci, duplicar e desfazer', (
    tester,
  ) async {
    final image = _writePng();
    final memoryImage = _writePng('memoria.png');
    final sceneId = await _db(tester, () => insertEnvironment('Sala Loci'));
    final cutoutId = await importCutout(
      tester,
      sceneId: sceneId,
      image: image,
      memoryImage: memoryImage,
    );
    await placeFirstCutout(tester, cutoutId: cutoutId);
    final firstId = (await _db(
      tester,
      () => DatabaseHelper.instance.getRoomObjectsForEnvironment(sceneId),
    )).single.id!;

    await tester.tap(find.byKey(const Key('room_edit_object_button')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const Key('room_object_billboard_switch')),
    );
    await tester.tap(find.byKey(const Key('room_object_billboard_switch')));
    await tester.pump();
    await tester.ensureVisible(
      find.byKey(const Key('room_object_memory_button')),
    );
    await tester.tap(find.byKey(const Key('room_object_memory_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('memory_editor_sheet')), findsOneWidget);
    expect(find.textContaining('Loci #1'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('memory_title_field')),
      'Vaso da avó',
    );
    await tester.enterText(
      find.byKey(const Key('memory_body_field')),
      'Presente de família',
    );
    await tester.enterText(
      find.byKey(const Key('memory_tags_field')),
      'sala, familia',
    );
    await tester.tap(find.byKey(const Key('memory_image_button')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('memory_save_button')));
    await tester.tap(find.byKey(const Key('memory_save_button')));
    await tester.pumpAndSettle();
    await _settleIo(tester);
    await tester.pump();

    final objects = await _db(
      tester,
      () => DatabaseHelper.instance.getRoomObjectsForEnvironment(sceneId),
    );
    expect(objects.single.billboard, isTrue);
    var memories = await _db(
      tester,
      () => DatabaseHelper.instance.getObjectMemoriesForEnvironment(sceneId),
    );
    expect(memories.single.title, 'Vaso da avó');
    expect(memories.single.body, 'Presente de família');
    expect(memories.single.tags, 'sala, familia');
    expect(memories.single.locusNumber, 1);
    expect(memories.single.roomObjectId, firstId);
    expect(File(memories.single.imagePath!).existsSync(), isTrue);
    final marker = find.byKey(Key('room_object_locus_marker_$firstId'));
    expect(marker, findsOneWidget);
    expect(
      find.descendant(of: marker, matching: find.text('1')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('room_edit_object_button')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const Key('room_object_delete_button')),
    );
    await tester.tap(find.byKey(const Key('room_object_delete_button')));
    await tester.pumpAndSettle();
    await _settleIo(tester);
    expect(
      await _db(
        tester,
        () => DatabaseHelper.instance.getAllObjectMemories(),
      ),
      isEmpty,
    );
    await tester.ensureVisible(
      find.byKey(const Key('room_undo_object_button')),
    );
    await tester.tap(find.byKey(const Key('room_undo_object_button')));
    await tester.pumpAndSettle();
    await _settleIo(tester);
    await tester.pump();
    memories = await _db(
      tester,
      () => DatabaseHelper.instance.getObjectMemoriesForEnvironment(sceneId),
    );
    expect(memories.single.title, 'Vaso da avó');
    expect(memories.single.locusNumber, 1);
    expect(
      find.byKey(Key('room_object_locus_marker_$firstId')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('room_edit_object_button')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const Key('room_object_duplicate_button')),
    );
    await tester.tap(find.byKey(const Key('room_object_duplicate_button')));
    await tester.pumpAndSettle();
    await _settleIo(tester);
    final afterDuplicate = await _db(
      tester,
      () => DatabaseHelper.instance.getRoomObjectsForEnvironment(sceneId),
    );
    expect(afterDuplicate, hasLength(2));
    expect(afterDuplicate.last.billboard, isTrue);
    expect(
      await _db(
        tester,
        () => DatabaseHelper.instance.getAllObjectMemories(),
      ),
      hasLength(1),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('modo Explorar: pinos Loci, cartao, revisao e editar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final image = _writePng();
    final memoryImage = _writePng('memoria.png');
    final sceneId = await _db(tester, () => insertEnvironment('Sala explorar'));
    final cutoutId = await importCutout(
      tester,
      sceneId: sceneId,
      image: image,
      memoryImage: memoryImage,
    );
    await placeFirstCutout(tester, cutoutId: cutoutId);
    final object = (await _db(
      tester,
      () => DatabaseHelper.instance.getRoomObjectsForEnvironment(sceneId),
    )).single;

    await tester.tap(find.byKey(const Key('room_edit_object_button')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const Key('room_object_memory_button')),
    );
    await tester.tap(find.byKey(const Key('room_object_memory_button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('memory_title_field')),
      'Vaso da avó',
    );
    await tester.enterText(
      find.byKey(const Key('memory_body_field')),
      'Presente de família',
    );
    await tester.enterText(
      find.byKey(const Key('memory_tags_field')),
      'sala, familia',
    );
    await tester.tap(find.byKey(const Key('memory_image_button')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('memory_save_button')));
    await tester.tap(find.byKey(const Key('memory_save_button')));
    await tester.pumpAndSettle();
    await _settleIo(tester);
    await tester.pump();
    expect(find.byKey(const Key('plan_view')), findsOneWidget);
    expect(find.byKey(const Key('room_mode_switch')), findsOneWidget);
    expect(find.byKey(Key('locus_pin_${object.id}')), findsNothing);

    await tester.tap(find.byKey(const Key('room_explore_toggle')));
    await tester.pumpAndSettle();
    final pin = find.byKey(Key('locus_pin_${object.id}'));
    expect(pin, findsOneWidget);
    final pinSize = tester.getSize(pin);
    expect(pinSize.width, greaterThanOrEqualTo(44));
    expect(pinSize.height, greaterThanOrEqualTo(44));
    expect(
      find.descendant(of: pin, matching: find.text('1')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('room_cutout_drawer')), findsNothing);
    expect(find.byKey(const Key('room_snap_toggle')), findsNothing);
    expect(find.byKey(const Key('dress_mode_button')), findsNothing);
    expect(find.byKey(const Key('room_edit_object_button')), findsNothing);
    expect(find.byKey(const Key('room_view')), findsOneWidget);

    await tester.tap(pin);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('memory_card')), findsOneWidget);
    expect(find.byKey(const Key('room_object_sheet')), findsNothing);
    expect(find.byKey(const Key('room_object_edit_sheet')), findsNothing);
    expect(find.byKey(const Key('memory_card_title')), findsOneWidget);
    expect(find.text('Vaso da avó'), findsOneWidget);
    expect(find.text('Presente de família'), findsOneWidget);
    expect(find.text('sala'), findsOneWidget);
    expect(find.text('familia'), findsOneWidget);
    expect(find.byKey(const Key('memory_card_image')), findsOneWidget);
    expect(find.text('Loci #1'), findsOneWidget);
    expect(find.text('Lembrou 0 • Esqueceu 0'), findsOneWidget);

    await tester.tap(find.byKey(const Key('memory_card_review_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('memory_review_dialog')), findsNothing);
    expect(find.byKey(const Key('memory_review_prompt')), findsOneWidget);
    expect(find.text('O que está aqui?'), findsOneWidget);
    expect(find.text('LOCUS #1'), findsOneWidget);
    expect(find.text('Loci #1'), findsNothing);
    expect(find.byKey(const Key('memory_card_title')), findsNothing);
    expect(find.text('Vaso da avó'), findsNothing);
    expect(find.byKey(const Key('memory_card_body')), findsNothing);
    expect(find.text('Presente de família'), findsNothing);
    expect(find.byKey(const Key('memory_card_tags')), findsNothing);
    expect(find.text('sala'), findsNothing);
    expect(find.text('familia'), findsNothing);
    expect(find.byKey(const Key('memory_card_image')), findsNothing);
    expect(find.byKey(const Key('memory_card_recall')), findsNothing);
    expect(find.byKey(const Key('memory_card_edit_button')), findsNothing);
    expect(
      find.byKey(const Key('memory_review_remember_button')),
      findsNothing,
    );
    expect(
      find.byKey(const Key('memory_review_forget_button')),
      findsNothing,
    );
    expect(
      find.byKey(const Key('memory_review_reveal_button')),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('Fechar'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('memory_card')), findsNothing);
    var saved = (await _db(
      tester,
      () => DatabaseHelper.instance.getObjectMemoriesForEnvironment(sceneId),
    )).single;
    expect(saved.recallOk, 0);
    expect(saved.recallMiss, 0);
    expect(saved.lastReviewedAt, isNull);

    await tester.tap(pin);
    await tester.pumpAndSettle();
    expect(find.text('Vaso da avó'), findsOneWidget);
    await tester.tap(find.byKey(const Key('memory_card_review_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('memory_review_reveal_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('memory_review_prompt')), findsNothing);
    expect(
      find.byKey(const Key('memory_review_reveal_button')),
      findsNothing,
    );
    expect(find.byKey(const Key('memory_card_title')), findsOneWidget);
    expect(find.text('Vaso da avó'), findsOneWidget);
    expect(find.byKey(const Key('memory_card_body')), findsOneWidget);
    expect(find.text('Presente de família'), findsOneWidget);
    expect(find.byKey(const Key('memory_card_tags')), findsOneWidget);
    expect(find.text('sala'), findsOneWidget);
    expect(find.text('familia'), findsOneWidget);
    expect(find.byKey(const Key('memory_card_image')), findsOneWidget);
    expect(find.text('Lembrou 0 • Esqueceu 0'), findsOneWidget);
    expect(
      find.byKey(const Key('memory_review_remember_button')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('memory_review_forget_button')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('memory_card_edit_button')), findsNothing);
    expect(find.byKey(const Key('memory_card_review_button')), findsNothing);

    await tester.tap(find.byTooltip('Fechar'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('memory_card')), findsNothing);
    saved = (await _db(
      tester,
      () => DatabaseHelper.instance.getObjectMemoriesForEnvironment(sceneId),
    )).single;
    expect(saved.recallOk, 0);
    expect(saved.recallMiss, 0);
    expect(saved.lastReviewedAt, isNull);

    await tester.tap(pin);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('memory_card_review_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('memory_review_reveal_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('memory_review_remember_button')));
    await tester.pumpAndSettle();
    await _settleIo(tester);
    await tester.pump();
    expect(find.text('Lembrou 1 • Esqueceu 0'), findsOneWidget);
    expect(find.byKey(const Key('memory_card_review_button')), findsOneWidget);
    expect(find.byKey(const Key('memory_card_edit_button')), findsOneWidget);
    expect(
      find.byKey(const Key('memory_review_remember_button')),
      findsNothing,
    );
    expect(find.text('Vaso da avó'), findsOneWidget);
    saved = (await _db(
      tester,
      () => DatabaseHelper.instance.getObjectMemoriesForEnvironment(sceneId),
    )).single;
    expect(saved.recallOk, 1);
    expect(saved.recallMiss, 0);
    expect(saved.lastReviewedAt, isNotNull);

    await tester.tap(find.byKey(const Key('memory_card_review_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('memory_review_reveal_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('memory_review_forget_button')));
    await tester.pumpAndSettle();
    await _settleIo(tester);
    await tester.pump();
    expect(find.text('Lembrou 1 • Esqueceu 1'), findsOneWidget);
    saved = (await _db(
      tester,
      () => DatabaseHelper.instance.getObjectMemoriesForEnvironment(sceneId),
    )).single;
    expect(saved.recallOk, 1);
    expect(saved.recallMiss, 1);

    await tester.tap(find.byKey(const Key('memory_card_edit_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('memory_editor_sheet')), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('memory_title_field')),
      'Vaso restaurado',
    );
    await tester.ensureVisible(find.byKey(const Key('memory_save_button')));
    await tester.tap(find.byKey(const Key('memory_save_button')));
    await tester.pumpAndSettle();
    await _settleIo(tester);
    await tester.pump();
    saved = (await _db(
      tester,
      () => DatabaseHelper.instance.getObjectMemoriesForEnvironment(sceneId),
    )).single;
    expect(saved.title, 'Vaso restaurado');
    expect(saved.recallOk, 1);
    expect(saved.recallMiss, 1);
    expect(find.byKey(Key('locus_pin_${object.id}')), findsOneWidget);

    await tester.tap(find.byKey(Key('locus_pin_${object.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('memory_card_edit_button')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('memory_delete_button')));
    await tester.tap(find.byKey(const Key('memory_delete_button')));
    await tester.pumpAndSettle();
    await _settleIo(tester);
    await tester.pump();
    expect(
      await _db(
        tester,
        () => DatabaseHelper.instance.getObjectMemoriesForEnvironment(sceneId),
      ),
      isEmpty,
    );
    expect(find.byKey(Key('locus_pin_${object.id}')), findsNothing);

    await tester.tap(find.byKey(const Key('room_build_toggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('room_cutout_drawer')), findsOneWidget);
    expect(find.byKey(const Key('dress_mode_button')), findsOneWidget);
    expect(find.byKey(Key('locus_pin_${object.id}')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('aba sem recortes avisa sem parecer biblioteca vazia', (
    tester,
  ) async {
    final image = _writePng();
    final cutout = Cutout(
      id: 1,
      name: 'Vaso',
      imagePath: image.path,
      category: 'prop',
      aspect: 1,
      createdAt: DateTime.utc(2026),
    );
    Widget drawer(List<Cutout> cutouts) => MaterialApp(
      home: Scaffold(
        body: RoomCutoutDrawer(
          collapsed: false,
          activeTab: 'surface',
          cutouts: cutouts,
          onToggle: () {},
          onTabChanged: (_) {},
          onImport: () async {},
          onPlace: (_) {},
          onDeleteCutout: (_) {},
        ),
      ),
    );

    await tester.pumpWidget(drawer([cutout]));
    await tester.pump();
    expect(
      find.byKey(const Key('room_cutout_empty_tab')),
      findsOneWidget,
    );
    expect(find.text('Nenhum recorte nesta aba'), findsOneWidget);
    expect(find.text('[Importe um recorte para começar]'), findsNothing);

    await tester.pumpWidget(drawer(const []));
    await tester.pump();
    expect(find.byKey(const Key('room_cutout_empty_tab')), findsNothing);
    expect(find.text('[Importe um recorte para começar]'), findsOneWidget);
  });
  testWidgets('gaveta recolhe por arrasto mantendo controles visiveis', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final sceneId = await _db(tester, () => insertEnvironment('Sala compacta'));
    await tester.pumpWidget(
      MaterialApp(
        home: RoomScreen(
          sceneId: sceneId,
          pickCutoutImage: () async => _writePng().path,
        ),
      ),
    );
    await _settle(tester);

    expect(find.byKey(const Key('room_cutout_drawer')), findsOneWidget);
    expect(find.byKey(const Key('room_secondary_controls')), findsOneWidget);
    expect(find.text('Passo ▶'), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const Key('room_cutout_drawer'))).height,
      lessThanOrEqualTo(46),
    );

    await tester.drag(
      find.byKey(const Key('room_cutout_drawer_handle')),
      const Offset(0, -120),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('room_cutout_tab_prop')), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const Key('room_cutout_drawer'))).height,
      lessThanOrEqualTo(220),
    );
    expect(find.byKey(const Key('room_secondary_controls')), findsOneWidget);

    await tester.drag(
      find.byKey(const Key('room_cutout_drawer_handle')),
      const Offset(0, 120),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('room_cutout_tab_prop')), findsNothing);
    expect(find.byKey(const Key('room_secondary_controls')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

}
