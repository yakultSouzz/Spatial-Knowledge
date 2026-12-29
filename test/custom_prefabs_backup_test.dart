import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/custom_prefab.dart';
import 'package:ske/models/image_uv_adjustment.dart';
import 'package:ske/models/structure_block.dart';
import 'package:ske/services/backup_service.dart';
import 'package:ske/services/import_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _adjustment = ImageUvAdjustment(
  offsetX: 0.2,
  offsetY: -0.1,
  scale: 1.4,
  rotationDeg: 25,
  fitMode: 'contain',
);

CustomPrefab _prefab({
  String? name,
  String category = 'small',
  String? imagePath = 'assets/salar.jpg',
  DateTime? now,
}) {
  final date = now ?? DateTime.utc(2026);
  return CustomPrefab(
    name: name ?? 'Banco UV',
    category: category,
    createdAt: date,
    updatedAt: date,
    blocks: [
      StructureBlock(
        structureId: 0,
        shape: 'box',
        label: 'Bloco',
        posX: 1,
        posY: 2,
        posZ: 3,
        sizeW: 1.5,
        sizeD: 0.8,
        sizeH: 0.6,
        imagePath: imagePath,
        color: 0xFF112233,
        imageAdjustment: _adjustment,
      ),
    ],
  );
}

Future<void> _clear() async {
  await DatabaseHelper.instance.replaceAllData(
    scenes: const [],
    hotspots: const [],
    memories: const [],
    associations: const [],
    sceneParts: const [],
  );
}

void main() {
  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await DatabaseHelper.instance.initDb(databasePath: inMemoryDatabasePath);
  });

  setUp(_clear);

  test('backup v15 exporta e importa prefabs com UV', () async {
    final dir = await Directory.systemTemp.createTemp('ske_prefab_json_');
    addTearDown(() => dir.delete(recursive: true));
    final id = await DatabaseHelper.instance.insertCustomPrefab(_prefab());
    final path = await DatabaseHelper.instance.exportDatabaseToJson(
      directory: dir,
    );
    final raw = await File(path).readAsString();
    final json = jsonDecode(raw) as Map<String, dynamic>;
    expect(json['version'], 15);
    final exported = json['customPrefabs'] as List;
    expect(exported, hasLength(1));
    expect((exported.single as Map)['id'], id);

    final parsed = await ImportService().parse(raw);
    expect(parsed.preview.backupVersion, 15);
    expect(parsed.preview.customPrefabCount, 1);
    expect(parsed.customPrefabs, hasLength(1));
    await _clear();
    await ImportService().execute(parsed);

    final restored = await DatabaseHelper.instance.getCustomPrefabs();
    expect(restored, hasLength(1));
    expect(restored.single.name, 'Banco UV');
    expect(restored.single.category, 'small');
    final block = restored.single.blocks.single;
    expect(block.shape, 'box');
    expect(block.imagePath, 'assets/salar.jpg');
    expect(block.imageAdjustment, _adjustment);
  });

  test('backup zip v15 preserva imagem dentro de blocks_json', () async {
    final dir = await Directory.systemTemp.createTemp('ske_prefab_zip_');
    addTearDown(() => dir.delete(recursive: true));
    final image = File(p.join(dir.path, 'prefab.png'));
    await image.writeAsBytes(const [4, 5, 6]);
    await DatabaseHelper.instance.insertCustomPrefab(
      _prefab(imagePath: image.path),
    );

    final zipPath = await BackupService().exportZip(directory: dir);
    final prepared = await BackupService().prepare(zipPath);
    addTearDown(prepared.dispose);
    expect(prepared.parsed.preview.backupVersion, 15);
    expect(prepared.parsed.preview.customPrefabCount, 1);

    await _clear();
    await prepared.execute(mediaDirectory: dir);
    final restored = (await DatabaseHelper.instance.getCustomPrefabs()).single;
    final block = restored.blocks.single;
    expect(block.imagePath, isNotNull);
    expect(block.imagePath, isNot(image.path));
    expect(File(block.imagePath!).existsSync(), isTrue);
    expect(block.imageAdjustment, _adjustment);
  });

  test('backup v14 sem customPrefabs continua compatível', () async {
    await DatabaseHelper.instance.insertCustomPrefab(_prefab());
    final json = jsonEncode({
      'version': 14,
      'scenes': <Map<String, dynamic>>[],
      'hotspots': <Map<String, dynamic>>[],
      'memories': <Map<String, dynamic>>[],
      'associations': <Map<String, dynamic>>[],
    });
    final parsed = await ImportService().parse(json);
    expect(parsed.preview.backupVersion, 14);
    expect(parsed.preview.customPrefabCount, 0);
    expect(parsed.customPrefabs, isEmpty);
    await ImportService().execute(parsed);
    expect(await DatabaseHelper.instance.getCustomPrefabs(), isEmpty);
  });

  test('backup v15 sanitiza prefab inválido com avisos', () async {
    final now = DateTime.utc(2026).toIso8601String();
    final json = jsonEncode({
      'version': 15,
      'scenes': <Map<String, dynamic>>[],
      'hotspots': <Map<String, dynamic>>[],
      'memories': <Map<String, dynamic>>[],
      'associations': <Map<String, dynamic>>[],
      'customPrefabs': [
        {
          'id': 10,
          'name': '  Torto  ',
          'category': 'gigante',
          'created_at': now,
          'updated_at': now,
          'blocks_json': jsonEncode([
            {
              'shape': 'pyramid',
              'label': 'Peça',
              'pos_x': 'x',
              'pos_y': 0,
              'pos_z': 1,
              'rot_y': 999,
              'size_w': 0,
              'size_d': 'bad',
              'size_h': 2000,
              'image_path': '/nao/existe.png',
              'color': 'bad',
              'offset_x': 9,
              'offset_y': 0,
              'scale': -2,
              'rotation_deg': 0,
              'fit_mode': 'zoom',
            },
          ]),
        },
        {
          'id': 11,
          'name': 'Vazio',
          'category': 'small',
          'created_at': now,
          'updated_at': now,
          'blocks_json': 'nao-json',
        },
      ],
    });

    final parsed = await ImportService().parse(json);
    expect(parsed.preview.backupVersion, 15);
    expect(parsed.preview.customPrefabCount, 1);
    expect(parsed.customPrefabs, hasLength(1));
    final prefab = parsed.customPrefabs.single;
    expect(prefab['id'], 10);
    expect(prefab['name'], 'Torto');
    expect(prefab['category'], 'medium');
    final block = decodeCustomPrefabBlocks(
      prefab['blocks_json'] as String,
    ).single;
    expect(block.shape, 'box');
    expect(block.posX, 0);
    expect(block.rotY, 180);
    expect(block.sizeW, 0.01);
    expect(block.sizeD, 1);
    expect(block.sizeH, 1000);
    expect(block.imagePath, isNull);
    expect(block.color, isNull);
    expect(block.imageAdjustment.offsetX, 2);
    expect(block.imageAdjustment.scale, 1);
    expect(block.imageAdjustment.fitMode, 'cover');
    expect(
      parsed.preview.warnings.where(
        (warning) =>
            warning.contains('prefab') || warning.contains('imagem'),
      ),
      isNotEmpty,
    );

    await _clear();
    await ImportService().execute(parsed);
    final restored = await DatabaseHelper.instance.getCustomPrefabs();
    expect(restored, hasLength(1));
    expect(restored.single.name, 'Torto');
    expect(restored.single.category, 'medium');
  });
}
