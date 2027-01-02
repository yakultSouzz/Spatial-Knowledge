import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/hotspot.dart';
import 'package:ske/models/note.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/models/structure.dart';
import 'package:ske/models/structure_block.dart';
import 'package:ske/screens/room_screen.dart';
import 'package:ske/screens/scene_list_screen.dart';
import 'package:ske/screens/start_graph_screen.dart';
import 'package:ske/screens/structure_screen.dart';
import 'package:ske/screens/universe_map_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _settleDb(WidgetTester tester, {int ms = 250}) async {
  for (var round = 0; round < 4; round++) {
    await tester.runAsync(() async {
      await Future<void>.delayed(Duration(milliseconds: ms));
    });
    await tester.pump();
  }
  await tester.pump(const Duration(milliseconds: 250));
}

Future<void> _pumpTransition(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 450));
  await _settleDb(tester);
}

void _usePhoneSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _app() {
  return const MaterialApp(
    localizationsDelegates: [FlutterQuillLocalizations.delegate],
    home: StartGraphScreen(),
  );
}

double _labelOpacity(WidgetTester tester, Key key) {
  final label = find.byKey(key);
  final opacity = find.ancestor(of: label, matching: find.byType(Opacity));
  expect(opacity, findsWidgets);
  return tester.widget<Opacity>(opacity.first).opacity;
}

void _expectInside(Rect inner, Rect outer, {double tolerance = 0.01}) {
  expect(inner.left, greaterThanOrEqualTo(outer.left - tolerance));
  expect(inner.top, greaterThanOrEqualTo(outer.top - tolerance));
  expect(inner.right, lessThanOrEqualTo(outer.right + tolerance));
  expect(inner.bottom, lessThanOrEqualTo(outer.bottom + tolerance));
}

void main() {
  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await DatabaseHelper.instance.initDb(databasePath: inMemoryDatabasePath);
  });

  setUp(() async {
    await DatabaseHelper.instance.replaceAllData(
      scenes: const [],
      hotspots: const [],
      memories: const [],
      associations: const [],
    );
  });

  testWidgets('Start Graph mostra nós reais e resumo em 360x640', (
    tester,
  ) async {
    _usePhoneSize(tester);
    final now = DateTime.utc(2026);
    late int sceneA;
    late int sceneB;
    late int structureA;
    late int structureB;
    late int noteA;
    late int noteB;
    await tester.runAsync(() async {
      sceneA = await DatabaseHelper.instance.insertScene(
        Scene(
          name: 'Sala',
          imagePath: '',
          createdAt: now,
          type: 'environment',
          favorite: true,
        ),
      );
      sceneB = await DatabaseHelper.instance.insertScene(
        Scene(
          name: 'Jardim',
          imagePath: '',
          createdAt: now,
          type: 'environment',
        ),
      );
      structureA = await DatabaseHelper.instance.insertStructure(
        Structure(
          name: 'Torre',
          kind: 'building',
          createdAt: now,
          updatedAt: now,
          favorite: true,
        ),
      );
      structureB = await DatabaseHelper.instance.insertStructure(
        Structure(
          name: 'Casa',
          kind: 'building',
          createdAt: now,
          updatedAt: now,
        ),
      );
      noteA = await DatabaseHelper.instance.insertNote(
        Note(
          title: 'Nota Um',
          body: 'Veja [[Nota Dois]].',
          createdAt: now,
          updatedAt: now,
        ),
      );
      noteB = await DatabaseHelper.instance.insertNote(
        Note(title: 'Nota Dois', createdAt: now, updatedAt: now),
      );
      await DatabaseHelper.instance.insertHotspot(
        Hotspot(
          sceneId: sceneA,
          xCoord: 0.5,
          yCoord: 0.5,
          type: 'portal',
          label: 'Porta',
          targetSceneId: sceneB,
        ),
      );
      await DatabaseHelper.instance.insertStructureBlock(
        StructureBlock(
          structureId: structureA,
          sceneId: sceneA,
          label: 'Entrada',
          linkKind: 'structure',
          linkedStructureId: structureB,
        ),
      );
    });

    await tester.pumpWidget(_app());
    await _settleDb(tester, ms: 400);

    expect(find.byKey(const Key('start_graph_title')), findsOneWidget);
    expect(find.text('Universo Mental'), findsOneWidget);
    expect(
      find.byKey(const Key('start_graph_count_structures')),
      findsOneWidget,
    );
    expect(find.text('2 estruturas'), findsOneWidget);
    expect(find.text('2 ambientes'), findsOneWidget);
    expect(find.text('6 conectados'), findsOneWidget);
    expect(
      find.byKey(Key('start_graph_node_structure_$structureA')),
      findsOneWidget,
    );
    expect(
      find.byKey(Key('start_graph_node_structure_$structureB')),
      findsOneWidget,
    );
    expect(find.byKey(Key('start_graph_node_scene_$sceneA')), findsOneWidget);
    expect(find.byKey(Key('start_graph_node_scene_$sceneB')), findsOneWidget);
    expect(find.byKey(Key('start_graph_node_note_$noteA')), findsOneWidget);
    expect(find.byKey(Key('start_graph_node_note_$noteB')), findsOneWidget);
    expect(
      find.byKey(Key('start_graph_label_structure_$structureA')),
      findsOneWidget,
    );
    expect(find.byKey(Key('start_graph_label_scene_$sceneA')), findsOneWidget);
    expect(find.byKey(Key('start_graph_label_note_$noteA')), findsOneWidget);
    expect(
      _labelOpacity(tester, Key('start_graph_label_structure_$structureA')),
      lessThanOrEqualTo(0.6),
    );
    expect(
      _labelOpacity(tester, Key('start_graph_label_scene_$sceneA')),
      lessThanOrEqualTo(0.6),
    );
    expect(find.text('Torre'), findsOneWidget);
    expect(find.text('Sala'), findsOneWidget);
    expect(find.text('Nota Um'), findsNothing);
    expect(find.byKey(const Key('start_graph_zoom_in')), findsOneWidget);
    expect(find.byKey(const Key('start_graph_zoom_out')), findsOneWidget);
    expect(find.byKey(const Key('start_graph_zoom_reset')), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const Key('start_graph_zoom_in'))).width,
      greaterThanOrEqualTo(44),
    );
    expect(
      tester.getSize(find.byKey(const Key('start_graph_zoom_out'))).height,
      greaterThanOrEqualTo(44),
    );
    final nodeSize = tester.getSize(
      find.byKey(Key('start_graph_node_structure_$structureA')),
    );
    expect(nodeSize.width, greaterThanOrEqualTo(44));
    expect(nodeSize.height, greaterThanOrEqualTo(44));
    final summaryBottom = tester
        .getBottomLeft(find.byKey(const Key('start_graph_count_connected')))
        .dy;
    final enterTop = tester
        .getTopLeft(find.byKey(const Key('start_graph_enter_button')))
        .dy;
    expect(enterTop - summaryBottom, inInclusiveRange(0, 24));
    final graphRect = tester.getRect(
      find.byKey(const Key('start_graph_canvas')),
    );
    final graphBottom = graphRect.bottom;
    for (final key in [
      Key('start_graph_node_structure_$structureA'),
      Key('start_graph_node_structure_$structureB'),
      Key('start_graph_node_scene_$sceneA'),
      Key('start_graph_node_scene_$sceneB'),
      Key('start_graph_node_note_$noteA'),
      Key('start_graph_node_note_$noteB'),
    ]) {
      _expectInside(tester.getRect(find.byKey(key)), graphRect);
    }
    for (final key in [
      Key('start_graph_label_structure_$structureA'),
      Key('start_graph_label_scene_$sceneA'),
    ]) {
      final labelRect = tester.getRect(find.byKey(key));
      expect(labelRect.left, greaterThanOrEqualTo(graphRect.left + 12 - 0.01));
      expect(labelRect.top, greaterThanOrEqualTo(graphRect.top + 12 - 0.01));
      expect(labelRect.right, lessThanOrEqualTo(graphRect.right - 68 + 0.01));
      expect(labelRect.bottom, lessThanOrEqualTo(graphRect.bottom - 12 + 0.01));
      expect(labelRect.bottom, lessThanOrEqualTo(graphBottom + 0.01));
      expect(labelRect.bottom, lessThanOrEqualTo(enterTop));
    }
    expect(find.byKey(const Key('start_graph_enter_button')), findsOneWidget);
    expect(find.byKey(const Key('start_graph_open_hub')), findsOneWidget);
    expect(find.byKey(const Key('start_graph_open_map')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('rótulos somem no zoom baixo e voltam no nó selecionado', (
    tester,
  ) async {
    _usePhoneSize(tester);
    final now = DateTime.utc(2026);
    late int sceneId;
    await tester.runAsync(() async {
      sceneId = await DatabaseHelper.instance.insertScene(
        Scene(name: 'Sala', imagePath: '', createdAt: now, type: 'environment'),
      );
    });

    await tester.pumpWidget(_app());
    await _settleDb(tester, ms: 300);
    expect(find.byKey(Key('start_graph_label_scene_$sceneId')), findsOneWidget);

    final canvas = find.byKey(const Key('start_graph_canvas'));
    final center = tester.getCenter(canvas);
    final first = await tester.startGesture(
      center - const Offset(50, 0),
      pointer: 1,
    );
    final second = await tester.startGesture(
      center + const Offset(50, 0),
      pointer: 2,
    );
    await tester.pump();
    await first.moveTo(center - const Offset(12, 0));
    await second.moveTo(center + const Offset(12, 0));
    await tester.pump();
    await first.up();
    await second.up();
    await tester.pump();
    expect(find.byKey(Key('start_graph_label_scene_$sceneId')), findsNothing);

    await tester.tap(find.byKey(Key('start_graph_node_scene_$sceneId')));
    await tester.pump();
    expect(find.byKey(Key('start_graph_label_scene_$sceneId')), findsOneWidget);
    expect(
      _labelOpacity(tester, Key('start_graph_label_scene_$sceneId')),
      closeTo(1.0, 0.01),
    );
    expect(find.byKey(const Key('start_graph_mini_card')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('controles expandem, diminuem e redefinem o diagrama', (
    tester,
  ) async {
    _usePhoneSize(tester);
    final now = DateTime.utc(2026);
    late int structureId;
    await tester.runAsync(() async {
      structureId = await DatabaseHelper.instance.insertStructure(
        Structure(
          name: 'Torre',
          kind: 'building',
          createdAt: now,
          updatedAt: now,
        ),
      );
      await DatabaseHelper.instance.insertScene(
        Scene(name: 'Sala', imagePath: '', createdAt: now, type: 'environment'),
      );
    });

    await tester.pumpWidget(_app());
    await _settleDb(tester, ms: 300);
    final node = find.byKey(Key('start_graph_node_structure_$structureId'));
    final canvas = find.byKey(const Key('start_graph_canvas'));
    final center = tester.getCenter(canvas);
    final initial = tester.getCenter(node);
    final initialDistance = (initial - center).distance;

    await tester.tap(find.byKey(const Key('start_graph_zoom_in')));
    await tester.pump();
    final expanded = tester.getCenter(node);
    expect((expanded - center).distance, greaterThan(initialDistance + 1));
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('start_graph_zoom_out')));
    await tester.pump();
    final reduced = tester.getCenter(node);
    expect((reduced - center).distance, lessThan(initialDistance + 0.01));

    await tester.tap(find.byKey(const Key('start_graph_zoom_in')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('start_graph_zoom_reset')));
    await tester.pump();
    final reset = tester.getCenter(node);
    expect((reset - center).distance, closeTo(initialDistance, 0.01));
    expect(tester.takeException(), isNull);
  });

  testWidgets('arrasto gira yaw/pitch e mantém profundidade sem erro', (
    tester,
  ) async {
    _usePhoneSize(tester);
    final now = DateTime.utc(2026);
    late int sceneId;
    late int structureId;
    await tester.runAsync(() async {
      sceneId = await DatabaseHelper.instance.insertScene(
        Scene(name: 'Sala', imagePath: '', createdAt: now, type: 'environment'),
      );
      structureId = await DatabaseHelper.instance.insertStructure(
        Structure(
          name: 'Torre',
          kind: 'building',
          createdAt: now,
          updatedAt: now,
        ),
      );
      await DatabaseHelper.instance.insertStructureBlock(
        StructureBlock(structureId: structureId, sceneId: sceneId),
      );
    });

    await tester.pumpWidget(_app());
    await _settleDb(tester, ms: 300);
    final node = find.byKey(Key('start_graph_node_structure_$structureId'));
    final before = tester.getCenter(node);
    final canvas = find.byKey(const Key('start_graph_canvas'));
    final start = tester.getTopLeft(canvas) + const Offset(24, 120);
    final gesture = await tester.startGesture(start);
    await tester.pump();
    await gesture.moveBy(const Offset(20, 10));
    await tester.pump();
    await gesture.moveBy(const Offset(50, 18));
    await tester.pump();
    await gesture.up();
    await tester.pump();
    final after = tester.getCenter(node);
    expect((after - before).distance, greaterThan(0.5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('rotação mantém volume sem achatamento extremo', (tester) async {
    _usePhoneSize(tester);
    final now = DateTime.utc(2026);
    late int sceneA;
    late int sceneB;
    late int structureA;
    late int structureB;
    await tester.runAsync(() async {
      sceneA = await DatabaseHelper.instance.insertScene(
        Scene(
          name: 'Sala A',
          imagePath: '',
          createdAt: now,
          type: 'environment',
        ),
      );
      sceneB = await DatabaseHelper.instance.insertScene(
        Scene(
          name: 'Sala B',
          imagePath: '',
          createdAt: now,
          type: 'environment',
        ),
      );
      structureA = await DatabaseHelper.instance.insertStructure(
        Structure(
          name: 'Torre A',
          kind: 'building',
          createdAt: now,
          updatedAt: now,
        ),
      );
      structureB = await DatabaseHelper.instance.insertStructure(
        Structure(
          name: 'Torre B',
          kind: 'building',
          createdAt: now,
          updatedAt: now,
        ),
      );
    });

    await tester.pumpWidget(_app());
    await _settleDb(tester, ms: 300);
    final keys = [
      Key('start_graph_node_scene_$sceneA'),
      Key('start_graph_node_scene_$sceneB'),
      Key('start_graph_node_structure_$structureA'),
      Key('start_graph_node_structure_$structureB'),
    ];
    Rect bounds() {
      final points = [
        for (final key in keys) tester.getCenter(find.byKey(key)),
      ];
      var left = points.first.dx;
      var top = points.first.dy;
      var right = points.first.dx;
      var bottom = points.first.dy;
      for (final point in points.skip(1)) {
        left = point.dx < left ? point.dx : left;
        top = point.dy < top ? point.dy : top;
        right = point.dx > right ? point.dx : right;
        bottom = point.dy > bottom ? point.dy : bottom;
      }
      return Rect.fromLTRB(left, top, right, bottom);
    }

    final initial = bounds();
    final canvas = find.byKey(const Key('start_graph_canvas'));
    final start = tester.getTopLeft(canvas) + const Offset(24, 120);
    final vertical = await tester.startGesture(start);
    await tester.pump();
    await vertical.moveBy(const Offset(0, -140));
    await tester.pump();
    await vertical.moveBy(const Offset(0, -140));
    await tester.pump();
    await vertical.up();
    await tester.pump();
    final pitched = bounds();
    expect(pitched.height, greaterThan(initial.height * 0.55));
    expect(pitched.width, greaterThan(initial.width * 0.55));

    final horizontal = await tester.startGesture(start);
    await tester.pump();
    await horizontal.moveBy(const Offset(180, 0));
    await tester.pump();
    await horizontal.moveBy(const Offset(180, 0));
    await tester.pump();
    await horizontal.up();
    await tester.pump();
    final rotated = bounds();
    expect(rotated.height, greaterThan(initial.height * 0.55));
    expect(rotated.width, greaterThan(initial.width * 0.35));
    expect(rotated.height, greaterThan(0));
    final lateralAspect = rotated.width / rotated.height;
    expect(lateralAspect, inInclusiveRange(0.45, 2.8));
    final graphRect = tester.getRect(
      find.byKey(const Key('start_graph_canvas')),
    );
    for (final key in keys) {
      expect(graphRect.contains(tester.getCenter(find.byKey(key))), isTrue);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('arrasto extremo limita yaw e pitch sem escapar do canvas', (
    tester,
  ) async {
    _usePhoneSize(tester);
    final now = DateTime.utc(2026);
    late int sceneId;
    late int structureId;
    await tester.runAsync(() async {
      sceneId = await DatabaseHelper.instance.insertScene(
        Scene(name: 'Sala', imagePath: '', createdAt: now, type: 'environment'),
      );
      structureId = await DatabaseHelper.instance.insertStructure(
        Structure(
          name: 'Torre',
          kind: 'building',
          createdAt: now,
          updatedAt: now,
        ),
      );
    });

    await tester.pumpWidget(_app());
    await _settleDb(tester, ms: 300);
    final canvas = find.byKey(const Key('start_graph_canvas'));
    final graphRect = tester.getRect(canvas);
    final start = tester.getTopLeft(canvas) + const Offset(24, 120);
    final nodeKeys = [
      Key('start_graph_node_scene_$sceneId'),
      Key('start_graph_node_structure_$structureId'),
    ];
    final labelKeys = [
      Key('start_graph_label_scene_$sceneId'),
      Key('start_graph_label_structure_$structureId'),
    ];
    for (final delta in const [
      Offset(600, 0),
      Offset(-1200, 0),
      Offset(0, 600),
      Offset(0, -1200),
    ]) {
      final gesture = await tester.startGesture(start);
      await tester.pump();
      await gesture.moveBy(delta);
      await tester.pump();
      await gesture.up();
      await tester.pump();
      expect(tester.takeException(), isNull);
      for (final key in nodeKeys) {
        _expectInside(tester.getRect(find.byKey(key)), graphRect);
      }
      for (final key in labelKeys) {
        final finder = find.byKey(key);
        if (finder.evaluate().isEmpty) continue;
        final labelRect = tester.getRect(finder);
        expect(
          labelRect.left,
          greaterThanOrEqualTo(graphRect.left + 12 - 0.01),
        );
        expect(labelRect.top, greaterThanOrEqualTo(graphRect.top + 12 - 0.01));
        expect(labelRect.right, lessThanOrEqualTo(graphRect.right - 68 + 0.01));
        expect(
          labelRect.bottom,
          lessThanOrEqualTo(graphRect.bottom - 12 + 0.01),
        );
      }
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('rótulos são discretos em repouso e completos no zoom/seleção', (
    tester,
  ) async {
    _usePhoneSize(tester);
    final now = DateTime.utc(2026);
    late int structureId;
    late int sceneId;
    await tester.runAsync(() async {
      structureId = await DatabaseHelper.instance.insertStructure(
        Structure(
          name: 'Torre',
          kind: 'building',
          createdAt: now,
          updatedAt: now,
        ),
      );
      sceneId = await DatabaseHelper.instance.insertScene(
        Scene(name: 'Sala', imagePath: '', createdAt: now, type: 'environment'),
      );
    });

    await tester.pumpWidget(_app());
    await _settleDb(tester, ms: 300);
    final structureKey = Key('start_graph_label_structure_$structureId');
    final structureLabel = find.byKey(structureKey);
    expect(
      find.descendant(of: structureLabel, matching: find.text('Torre')),
      findsOneWidget,
    );
    expect(_labelOpacity(tester, structureKey), lessThanOrEqualTo(0.6));

    await tester.tap(find.byKey(const Key('start_graph_zoom_in')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('start_graph_zoom_in')));
    await tester.pump();
    expect(
      find.descendant(of: structureLabel, matching: find.text('Torre')),
      findsOneWidget,
    );
    expect(_labelOpacity(tester, structureKey), closeTo(1.0, 0.01));

    await tester.tap(find.byKey(const Key('start_graph_zoom_reset')));
    await tester.pump();
    expect(_labelOpacity(tester, structureKey), lessThanOrEqualTo(0.6));
    await tester.tap(find.byKey(Key('start_graph_node_scene_$sceneId')));
    await tester.pump();
    final sceneKey = Key('start_graph_label_scene_$sceneId');
    final sceneLabel = find.byKey(sceneKey);
    expect(
      find.descendant(of: sceneLabel, matching: find.text('Sala')),
      findsOneWidget,
    );
    expect(_labelOpacity(tester, sceneKey), closeTo(1.0, 0.01));
    expect(find.byKey(const Key('start_graph_mini_card')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'orientação vertical não inverte o topo no reset e após rotação',
    (tester) async {
      _usePhoneSize(tester);
      final now = DateTime.utc(2026);
      late int sceneId;
      late int structureId;
      await tester.runAsync(() async {
        sceneId = await DatabaseHelper.instance.insertScene(
          Scene(
            name: 'Sala',
            imagePath: '',
            createdAt: now,
            type: 'environment',
          ),
        );
        structureId = await DatabaseHelper.instance.insertStructure(
          Structure(
            name: 'Torre',
            kind: 'building',
            createdAt: now,
            updatedAt: now,
          ),
        );
      });

      await tester.pumpWidget(_app());
      await _settleDb(tester, ms: 300);
      final topNode = find.byKey(Key('start_graph_node_scene_$sceneId'));
      final bottomNode = find.byKey(
        Key('start_graph_node_structure_$structureId'),
      );
      expect(
        tester.getCenter(topNode).dy,
        lessThan(tester.getCenter(bottomNode).dy),
      );

      final canvas = find.byKey(const Key('start_graph_canvas'));
      final start = tester.getTopLeft(canvas) + const Offset(24, 120);
      final gesture = await tester.startGesture(start);
      await tester.pump();
      await gesture.moveBy(const Offset(60, 24));
      await tester.pump();
      await gesture.up();
      await tester.pump();
      expect(
        tester.getCenter(topNode).dy,
        lessThan(tester.getCenter(bottomNode).dy),
      );

      await tester.tap(find.byKey(const Key('start_graph_zoom_reset')));
      await tester.pump();
      expect(
        tester.getCenter(topNode).dy,
        lessThan(tester.getCenter(bottomNode).dy),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('zoom_out limita colapso e reset restaura o enquadramento', (
    tester,
  ) async {
    _usePhoneSize(tester);
    final now = DateTime.utc(2026);
    late int sceneA;
    late int sceneB;
    late int structureA;
    late int structureB;
    await tester.runAsync(() async {
      sceneA = await DatabaseHelper.instance.insertScene(
        Scene(
          name: 'Sala A',
          imagePath: '',
          createdAt: now,
          type: 'environment',
        ),
      );
      sceneB = await DatabaseHelper.instance.insertScene(
        Scene(
          name: 'Sala B',
          imagePath: '',
          createdAt: now,
          type: 'environment',
        ),
      );
      structureA = await DatabaseHelper.instance.insertStructure(
        Structure(
          name: 'Torre A',
          kind: 'building',
          createdAt: now,
          updatedAt: now,
        ),
      );
      structureB = await DatabaseHelper.instance.insertStructure(
        Structure(
          name: 'Torre B',
          kind: 'building',
          createdAt: now,
          updatedAt: now,
        ),
      );
    });

    await tester.pumpWidget(_app());
    await _settleDb(tester, ms: 300);
    final keys = [
      Key('start_graph_node_scene_$sceneA'),
      Key('start_graph_node_scene_$sceneB'),
      Key('start_graph_node_structure_$structureA'),
      Key('start_graph_node_structure_$structureB'),
    ];
    Rect bounds() {
      final points = [
        for (final key in keys) tester.getCenter(find.byKey(key)),
      ];
      var left = points.first.dx;
      var top = points.first.dy;
      var right = points.first.dx;
      var bottom = points.first.dy;
      for (final point in points.skip(1)) {
        left = point.dx < left ? point.dx : left;
        top = point.dy < top ? point.dy : top;
        right = point.dx > right ? point.dx : right;
        bottom = point.dy > bottom ? point.dy : bottom;
      }
      return Rect.fromLTRB(left, top, right, bottom);
    }

    final graphRect = tester.getRect(
      find.byKey(const Key('start_graph_canvas')),
    );
    void expectNodesInside() {
      for (final key in keys) {
        _expectInside(tester.getRect(find.byKey(key)), graphRect);
      }
    }

    final initial = bounds();
    expectNodesInside();
    for (var i = 0; i < 8; i++) {
      await tester.tap(find.byKey(const Key('start_graph_zoom_out')));
      await tester.pump();
    }
    final reduced = bounds();
    expectNodesInside();
    expect(reduced.width, greaterThan(initial.width * 0.75));
    expect(reduced.height, greaterThan(initial.height * 0.75));
    expect(reduced.width, greaterThan(60));
    expect(reduced.height, greaterThan(60));

    await tester.tap(find.byKey(const Key('start_graph_zoom_in')));
    await tester.pump();
    expectNodesInside();
    await tester.tap(find.byKey(const Key('start_graph_zoom_reset')));
    await tester.pump();
    final reset = bounds();
    expectNodesInside();
    expect(reset.width, closeTo(initial.width, 0.5));
    expect(reset.height, closeTo(initial.height, 0.5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('nó focado mostra rótulo completo sem truncamento excessivo', (
    tester,
  ) async {
    _usePhoneSize(tester);
    final now = DateTime.utc(2026);
    const longName = 'Torre Central Muito Comprida';
    late int structureId;
    await tester.runAsync(() async {
      structureId = await DatabaseHelper.instance.insertStructure(
        Structure(
          name: longName,
          kind: 'building',
          createdAt: now,
          updatedAt: now,
        ),
      );
    });

    await tester.pumpWidget(_app());
    await _settleDb(tester, ms: 300);
    final label = find.byKey(Key('start_graph_label_structure_$structureId'));
    expect(
      find.descendant(of: label, matching: find.text(longName)),
      findsNothing,
    );
    await tester.tap(
      find.byKey(Key('start_graph_node_structure_$structureId')),
    );
    await tester.pump();
    expect(
      find.descendant(of: label, matching: find.text(longName)),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('mini-cartão seleciona nó, destaca conexões e abre estrutura', (
    tester,
  ) async {
    _usePhoneSize(tester);
    final now = DateTime.utc(2026);
    late int structureA;
    late int sceneA;
    await tester.runAsync(() async {
      sceneA = await DatabaseHelper.instance.insertScene(
        Scene(name: 'Sala', imagePath: '', createdAt: now, type: 'environment'),
      );
      structureA = await DatabaseHelper.instance.insertStructure(
        Structure(
          name: 'Torre',
          kind: 'building',
          createdAt: now,
          updatedAt: now,
        ),
      );
      await DatabaseHelper.instance.insertStructureBlock(
        StructureBlock(structureId: structureA, sceneId: sceneA),
      );
    });

    await tester.pumpWidget(_app());
    await _settleDb(tester, ms: 300);

    await tester.tap(find.byKey(Key('start_graph_node_structure_$structureA')));
    await tester.pump();
    expect(find.byKey(const Key('start_graph_mini_card')), findsOneWidget);
    expect(find.text('Torre'), findsWidgets);
    expect(find.text('Estrutura • 1 conexão'), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const Key('start_graph_card_open'))).height,
      greaterThanOrEqualTo(44),
    );
    expect(
      tester.getSize(find.byKey(const Key('start_graph_card_focus'))).height,
      greaterThanOrEqualTo(44),
    );
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('start_graph_card_focus')));
    await tester.pump();
    expect(
      find.byKey(const Key('start_graph_focused_indicator')),
      findsOneWidget,
    );
    final focusedLabel = find.byKey(
      Key('start_graph_label_structure_$structureA'),
    );
    expect(
      find.descendant(of: focusedLabel, matching: find.text('Torre')),
      findsOneWidget,
    );
    expect(
      _labelOpacity(tester, Key('start_graph_label_structure_$structureA')),
      closeTo(1.0, 0.01),
    );
    expect(find.byKey(const Key('start_graph_mini_card')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('start_graph_card_open')));
    await _pumpTransition(tester);
    expect(find.byType(StructureScreen), findsOneWidget);
  });

  testWidgets('CTA abre o Hub quando ainda não há cena aberta', (tester) async {
    _usePhoneSize(tester);
    await tester.pumpWidget(_app());
    await _settleDb(tester, ms: 300);

    expect(find.byKey(const Key('start_graph_empty')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('start_graph_enter_button')));
    await _pumpTransition(tester);
    expect(find.byType(SceneListScreen), findsOneWidget);
  });

  testWidgets('CTA abre a última cena aberta quando existe', (tester) async {
    _usePhoneSize(tester);
    final now = DateTime.utc(2026);
    late int sceneId;
    await tester.runAsync(() async {
      sceneId = await DatabaseHelper.instance.insertScene(
        Scene(
          name: 'Sala Recente',
          imagePath: '',
          createdAt: now,
          type: 'environment',
        ),
      );
      await DatabaseHelper.instance.markSceneOpened(sceneId);
    });

    await tester.pumpWidget(_app());
    await _settleDb(tester, ms: 300);

    await tester.tap(find.byKey(const Key('start_graph_enter_button')));
    await _pumpTransition(tester);
    expect(find.byType(RoomScreen), findsOneWidget);
  });

  testWidgets('atalho Abrir Hub navega para o Hub', (tester) async {
    _usePhoneSize(tester);
    await tester.pumpWidget(_app());
    await _settleDb(tester, ms: 300);

    await tester.tap(find.byKey(const Key('start_graph_open_hub')));
    await _pumpTransition(tester);
    expect(find.byType(SceneListScreen), findsOneWidget);
  });

  testWidgets('atalho Mapa Livre navega para o Mapa Livre', (tester) async {
    _usePhoneSize(tester);
    await tester.pumpWidget(_app());
    await _settleDb(tester, ms: 300);

    await tester.tap(find.byKey(const Key('start_graph_open_map')));
    await _pumpTransition(tester);
    expect(find.byType(UniverseMapScreen), findsOneWidget);
  });
}
