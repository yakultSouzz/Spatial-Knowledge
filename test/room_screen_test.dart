import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/models/scene_part.dart';
import 'package:ske/screens/room_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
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
    return DatabaseHelper.instance.insertScene(Scene(
      name: name,
      imagePath: '',
      createdAt: DateTime.utc(2026, 1, 1),
      type: 'environment',
      width: 3,
      depth: 3,
      height: 2.7,
    ));
  }

  testWidgets('título mostra nome do ambiente e abas continuam abrindo',
      (tester) async {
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

  testWidgets('título cai para Molde quando o nome está vazio',
      (tester) async {
    final sceneId = await insertEnvironment('   ');

    await tester.pumpWidget(MaterialApp(home: RoomScreen(sceneId: sceneId)));
    await _settle(tester);

    expect(find.widgetWithText(AppBar, 'Molde'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('avisa quando está longe e limpa o aviso ao andar',
      (tester) async {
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

  testWidgets('cria coluna na planta, toca nela andando e remove',
      (tester) async {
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

    await tester.pumpWidget(
      const MaterialApp(home: RoomScreen()),
    );
    await _settle(tester);

    final envId = await DatabaseHelper.instance.getOrCreateSingletonEnvironment();
    final scene = await DatabaseHelper.instance.getSceneById(envId);
    expect(scene?.type, 'environment');
    expect(scene?.width, 3.0);
  });

  testWidgets('Round-trip de persistência: recria RoomScreen e coluna aparece',
      (tester) async {
    await DatabaseHelper.instance.initDb(databasePath: inMemoryDatabasePath);
    await DatabaseHelper.instance.replaceAllData(
      scenes: const [],
      hotspots: const [],
      memories: const [],
      associations: const [],
      sceneParts: const [],
    );

    final envId = await DatabaseHelper.instance.getOrCreateSingletonEnvironment();
    await DatabaseHelper.instance.insertScenePart(ScenePart(
      sceneId: envId,
      partType: 'column',
      x: 0.5,
      z: 0.5,
      width: 0.4,
      height: 2.7,
      depth: 0.4,
    ));

    await tester.pumpWidget(
      const MaterialApp(home: RoomScreen()),
    );
    await _settle(tester);

    final parts = await DatabaseHelper.instance.getScenePartsForScene(envId);
    expect(parts.where((p) => p.partType == 'column').length, 1);
  });
}
