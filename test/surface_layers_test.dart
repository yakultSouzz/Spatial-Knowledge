import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/models/scene_part.dart';
import 'package:ske/models/surface_layer.dart';
import 'package:ske/services/backup_service.dart';
import 'package:ske/services/import_service.dart';
import 'package:ske/services/surface_layer_composer.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _png1x1 =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk'
    '+A8AAQUBAScY42YAAAAASUVORK5CYII=';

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

  test('CRUD de camadas mantém ordem, opacidade e vínculo por alvo', () async {
    final db = DatabaseHelper.instance;
    final now = DateTime.utc(2026);
    final sceneId = await db.insertScene(
      Scene(
        name: 'Camadas',
        imagePath: '',
        createdAt: now,
        type: 'environment',
        width: 3,
        depth: 3,
        height: 2.7,
      ),
    );
    final partId = await db.insertScenePart(
      ScenePart(
        sceneId: sceneId,
        partType: 'piece_wall_front',
        width: 3,
        height: 2.7,
      ),
    );
    final a = await db.insertSurfaceLayer(
      SurfaceLayer(
        targetType: 'scene_part',
        targetId: partId,
        imagePath: 'assets/a.png',
        zOrder: 1,
        opacity: 0.5,
      ),
    );
    final b = await db.insertSurfaceLayer(
      SurfaceLayer(
        targetType: 'scene_part',
        targetId: partId,
        imagePath: 'assets/b.png',
        zOrder: 0,
        visible: false,
      ),
    );
    final rows = await db.getSurfaceLayersForTarget('scene_part', partId);
    expect(rows.map((row) => row.id), [b, a]);
    expect(rows.first.visible, isFalse);
    expect(rows.last.opacity, 0.5);

    await db.updateSurfaceLayer(
      rows.first.copyWith(visible: true, opacity: 0.8),
    );
    final updated = (await db.getSurfaceLayersForTarget(
      'scene_part',
      partId,
    )).first;
    expect(updated.visible, isTrue);
    expect(updated.opacity, 0.8);

    await db.deleteScenePart(partId);
    expect(await db.getSurfaceLayersForTarget('scene_part', partId), isEmpty);
  });

  test('backup v16 exporta, zipa e restaura camadas com imagens', () async {
    final dir = await Directory.systemTemp.createTemp('ske_layers_backup_');
    addTearDown(() => dir.delete(recursive: true));
    final image = File(p.join(dir.path, 'layer.png'));
    await image.writeAsBytes(base64Decode(_png1x1));
    final db = DatabaseHelper.instance;
    final now = DateTime.utc(2026);
    final sceneId = await db.insertScene(
      Scene(
        name: 'Backup camadas',
        imagePath: '',
        createdAt: now,
        type: 'environment',
        width: 3,
        depth: 3,
        height: 2.7,
      ),
    );
    final partId = await db.insertScenePart(
      ScenePart(
        sceneId: sceneId,
        partType: 'piece_wall_front',
        width: 3,
        height: 2.7,
      ),
    );
    await db.insertSurfaceLayer(
      SurfaceLayer(
        targetType: 'scene_part',
        targetId: partId,
        imagePath: image.path,
        zOrder: 2,
        offsetX: 0.2,
        offsetY: -0.1,
        scale: 1.3,
        rotationDeg: 15,
        opacity: 0.75,
        visible: false,
        cropRectJson: '[0,0,1,1]',
      ),
    );

    final jsonPath = await db.exportDatabaseToJson(directory: dir);
    final decoded =
        jsonDecode(await File(jsonPath).readAsString()) as Map<String, dynamic>;
    expect(decoded['version'], 16);
    final exported = (decoded['surfaceLayers'] as List).single as Map;
    expect(exported['target_type'], 'scene_part');
    expect(exported['opacity'], 0.75);
    expect(exported['visible'], 0);

    final parsed = await ImportService().parse(
      await File(jsonPath).readAsString(),
    );
    expect(parsed.preview.backupVersion, 16);
    expect(parsed.preview.surfaceLayerCount, 1);
    await ImportService().execute(parsed);
    final restored = (await db.getSurfaceLayersForTarget(
      'scene_part',
      partId,
    )).single;
    expect(restored.imagePath, image.path);
    expect(restored.zOrder, 2);
    expect(restored.scale, 1.3);
    expect(restored.rotationDeg, 15);
    expect(restored.opacity, 0.75);
    expect(restored.visible, isFalse);
    expect(restored.cropRectJson, '[0,0,1,1]');

    final zipPath = await BackupService().exportZip(directory: dir);
    final prepared = await BackupService().prepare(zipPath);
    addTearDown(prepared.dispose);
    expect(prepared.parsed.preview.surfaceLayerCount, 1);
    await db.replaceAllData(
      scenes: const [],
      hotspots: const [],
      memories: const [],
      associations: const [],
    );
    await prepared.execute(mediaDirectory: dir);
    final fromZip = (await db.getSurfaceLayersForTarget(
      'scene_part',
      partId,
    )).single;
    expect(fromZip.imagePath, isNot(image.path));
    expect(File(fromZip.imagePath!).existsSync(), isTrue);
  });

  test(
    'backup v16 sanitiza camadas inválidas com avisos e rejeita v17',
    () async {
      final dir = await Directory.systemTemp.createTemp('ske_layers_import_');
      addTearDown(() => dir.delete(recursive: true));
      final image = File(p.join(dir.path, 'ok.png'));
      await image.writeAsBytes(base64Decode(_png1x1));
      final now = DateTime.utc(2026).toIso8601String();
      final json = jsonEncode({
        'version': 16,
        'hotspots': <Map<String, dynamic>>[],
        'memories': <Map<String, dynamic>>[],
        'associations': <Map<String, dynamic>>[],
        'sceneParts': [
          {
            'id': 3,
            'scene_id': 1,
            'part_type': 'piece_wall_front',
            'width': 3,
            'height': 2.7,
          },
        ],
        'scenes': [
          {
            'id': 1,
            'name': 'Sala',
            'image_path': 'assets/salar.jpg',
            'created_at': now,
          },
        ],
        'surfaceLayers': [
          {
            'id': 1,
            'target_type': 'scene_part',
            'target_id': 3,
            'image_path': image.path,
            'z_order': 0,
            'opacity': 4,
            'visible': 'sim',
            'created_at': now,
          },
          {
            'id': 2,
            'target_type': 'scene_part',
            'target_id': 999,
            'image_path': image.path,
            'created_at': now,
          },
          {
            'id': 3,
            'target_type': 'structure_block',
            'target_id': 1,
            'image_path': '/nao/existe.png',
            'created_at': now,
          },
        ],
      });
      final parsed = await ImportService().parse(json);
      expect(parsed.preview.surfaceLayerCount, 1);
      expect(parsed.preview.warnings.join('\n'), contains('camada'));
      final layer = parsed.surfaceLayers.single;
      expect(layer['opacity'], 1.0);
      expect(layer['visible'], 1);

      await expectLater(
        ImportService().parse(
          '{"version": 17, "scenes": [], "hotspots": [], '
          '"memories": [], "associations": []}',
        ),
        throwsA(
          isA<ImportException>().having(
            (e) => e.message,
            'message',
            contains('Versão de backup incompatível'),
          ),
        ),
      );
    },
  );

  test('fusão falha de forma segura sem imagem decodificável', () async {
    final dir = await Directory.systemTemp.createTemp('ske_layers_bake_');
    addTearDown(() => dir.delete(recursive: true));
    final result = await SurfaceLayerComposer().bake(
      baseImagePath: p.join(dir.path, 'nao_existe.png'),
      layers: const [
        SurfaceLayer(
          targetType: 'scene_part',
          targetId: 1,
          imagePath: '/nao/existe_tambem.png',
        ),
      ],
    );
    expect(result, isNull);
  });

  test('fusão gera PNG local composto a partir de camadas', () async {
    final dir = await Directory.systemTemp.createTemp('ske_layers_bake_ok_');
    addTearDown(() => dir.delete(recursive: true));
    final image = File(p.join(dir.path, 'layer.png'));
    await image.writeAsBytes(base64Decode(_png1x1));
    final out = p.join(dir.path, 'baked.png');
    final result = await SurfaceLayerComposer().bake(
      baseImagePath: image.path,
      layers: [
        SurfaceLayer(
          targetType: 'structure_block',
          targetId: 9,
          imagePath: image.path,
          opacity: 0.5,
        ),
      ],
      outputPath: out,
    );
    expect(result, out);
    expect(File(out).existsSync(), isTrue);
    expect(File(out).lengthSync(), greaterThan(0));
  });
}
