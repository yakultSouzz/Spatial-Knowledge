import 'package:flutter_test/flutter_test.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/scene.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('banco novo já nasce em v8 com colunas de guias e on_ground', () async {
    await DatabaseHelper.instance.initDb(databasePath: inMemoryDatabasePath);
    final db = await DatabaseHelper.instance.database;

    final version = await db.rawQuery('PRAGMA user_version');
    expect(version.first.values.first, 8);

    final columns = await db.rawQuery('PRAGMA table_info(scenes)');
    final names = columns.map((row) => row['name']).toSet();
    final hotspotColumns = await db.rawQuery('PRAGMA table_info(hotspots)');
    final hotspotNames = hotspotColumns.map((row) => row['name']).toSet();
    expect(hotspotNames, contains('on_ground'));
    expect(
      names,
      containsAll(<String>[
        'vp_mode',
        'vp1_x',
        'vp1_y',
        'vp2_x',
        'vp2_y',
        'vp3_x',
        'vp3_y',
        'horizon_y',
        'floor_y',
      ]),
    );
  });

  test('salva e lê guias sem mexer nos outros campos', () async {
    await DatabaseHelper.instance.initDb(databasePath: inMemoryDatabasePath);
    await DatabaseHelper.instance.replaceAllData(
      scenes: const [],
      hotspots: const [],
      memories: const [],
      associations: const [],
      sceneParts: const [],
    );

    final id = await DatabaseHelper.instance.insertScene(
      Scene(
        name: 'Cena com guias',
        imagePath: 'assets/salar.jpg',
        createdAt: DateTime.now(),
      ),
    );
    final semGuias = await DatabaseHelper.instance.getSceneById(id);
    expect(semGuias?.vpMode, 0);
    expect(semGuias?.vp1X, isNull);
    expect(semGuias?.horizonY, isNull);

    final updated = await DatabaseHelper.instance.updateSceneGuides(
      id,
      mode: 2,
      vp1X: 0.2,
      vp1Y: 0.4,
      vp2X: 0.8,
      vp2Y: 0.4,
      horizonY: 0.4,
    );
    expect(updated, 1);

    final comGuias = await DatabaseHelper.instance.getSceneById(id);
    expect(comGuias?.name, 'Cena com guias');
    expect(comGuias?.imagePath, 'assets/salar.jpg');
    expect(comGuias?.vpMode, 2);
    expect(comGuias?.vp1X, closeTo(0.2, 1e-9));
    expect(comGuias?.vp2Y, closeTo(0.4, 1e-9));
    expect(comGuias?.vp3X, isNull);
    expect(comGuias?.horizonY, closeTo(0.4, 1e-9));
  });
}
