import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/custom_prefab.dart';
import 'package:ske/models/image_uv_adjustment.dart';
import 'package:ske/models/structure.dart';
import 'package:ske/models/structure_block.dart';
import 'package:ske/screens/structure_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _settle(WidgetTester tester, {int ms = 300}) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(() async {
      await Future<void>.delayed(Duration(milliseconds: ms ~/ 3));
    });
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 200));
}

Future<void> _openViewMenu(WidgetTester tester) async {
  final toggle = find.byKey(const Key('structure_view_toggle'));
  final scrollable = find.descendant(
    of: find.byKey(const Key('structure_command_bar')),
    matching: find.byType(Scrollable),
  );
  for (var i = 0; i < 5 && toggle.evaluate().isEmpty; i++) {
    await tester.drag(scrollable, const Offset(-180, 0));
    await tester.pump();
  }
  await _tap(tester, toggle);
}

void main() {
  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await DatabaseHelper.instance.initDb(databasePath: inMemoryDatabasePath);
  });

  setUp(() async {
    for (final prefab in await DatabaseHelper.instance.getCustomPrefabs()) {
      await DatabaseHelper.instance.deleteCustomPrefab(prefab.id!);
    }
    for (final structure in await DatabaseHelper.instance.getAllStructures()) {
      await DatabaseHelper.instance.deleteStructure(structure.id!);
    }
  });

  testWidgets(
    'prefab customizado: salva com UV, insere, desfaz/refaz, renomeia e exclui',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      late int structureId;
      const leftAdjustment = ImageUvAdjustment(
        offsetX: 0.25,
        offsetY: -0.15,
        scale: 1.5,
        rotationDeg: 30,
        fitMode: 'contain',
      );
      const rightAdjustment = ImageUvAdjustment(
        offsetX: -0.2,
        offsetY: 0.1,
        scale: 0.8,
        rotationDeg: -45,
        fitMode: 'tile',
      );

      await tester.runAsync(() async {
        final now = DateTime.utc(2026);
        structureId = await DatabaseHelper.instance.insertStructure(
          Structure(name: 'Oficina', createdAt: now, updatedAt: now),
        );
        await DatabaseHelper.instance.insertStructureBlock(
          StructureBlock(
            structureId: structureId,
            shape: 'box',
            label: 'Assento',
            posX: 10,
            posY: 2,
            posZ: -5,
            sizeW: 1.2,
            sizeD: 1.2,
            sizeH: 0.5,
            sortOrder: 0,
            color: 0xFF6E8CA0,
            imagePath: 'assets/salar.jpg',
            imageAdjustment: leftAdjustment,
          ),
        );
        await DatabaseHelper.instance.insertStructureBlock(
          StructureBlock(
            structureId: structureId,
            shape: 'cylinder',
            label: 'Encosto',
            posX: 10,
            posY: 2.5,
            posZ: -5.4,
            sizeW: 1.2,
            sizeD: 0.2,
            sizeH: 1.2,
            sortOrder: 1,
            color: 0xFF8A6A4F,
            imageAdjustment: rightAdjustment,
          ),
        );
      });

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [FlutterQuillLocalizations.delegate],
          home: StructureScreen(structureId: structureId),
        ),
      );
      await _settle(tester, ms: 500);
      await _tap(tester, find.byKey(const Key('structure_build_toggle')));
      await _settle(tester);
      await _tap(tester, find.byKey(const Key('drawer_prefab_button')));
      await _settle(tester);

      expect(find.byKey(const Key('prefab_sheet')), findsOneWidget);
      for (final key in const [
        'prefab_save_selected_button',
        'prefab_save_structure_button',
      ]) {
        expect(find.byKey(Key(key)), findsOneWidget);
        expect(
          tester.getSize(find.byKey(Key(key))).height,
          greaterThanOrEqualTo(44),
        );
      }
      expect(
        tester
            .widget<OutlinedButton>(
              find.byKey(const Key('prefab_save_selected_button')),
            )
            .onPressed,
        isNull,
      );

      await _tap(
        tester,
        find.byKey(const Key('prefab_save_structure_button')),
      );
      await _settle(tester);
      expect(find.byKey(const Key('prefab_name_dialog')), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('prefab_name_field')),
        'Cadeira',
      );
      await _tap(tester, find.byKey(const Key('prefab_scale_small')));
      await _tap(tester, find.byKey(const Key('prefab_name_save')));
      await _settle(tester);

      late CustomPrefab saved;
      await tester.runAsync(() async {
        final prefabs = await DatabaseHelper.instance.getCustomPrefabs();
        expect(prefabs, hasLength(1));
        saved = prefabs.single;
      });
      expect(saved.name, 'Cadeira');
      expect(saved.category, 'small');
      expect(saved.blocks, hasLength(2));
      expect(saved.blocks[0].imageAdjustment, leftAdjustment);
      expect(saved.blocks[1].imageAdjustment, rightAdjustment);
      expect(
        saved.blocks.every((block) => block.posY >= 0),
        isTrue,
      );
      final centerX =
          (saved.blocks[0].posX + saved.blocks[1].posX) / 2;
      expect(centerX.abs(), lessThan(1e-6));
      expect(find.byKey(const Key('prefab_sheet')), findsOneWidget);
      expect(
        find.byKey(Key('prefab_option_custom_${saved.id}')),
        findsOneWidget,
      );
      expect(find.text('Cadeira'), findsOneWidget);

      await _tap(
        tester,
        find.byKey(Key('prefab_option_custom_${saved.id}')),
      );
      await _settle(tester, ms: 500);
      expect(find.byKey(const Key('prefab_sheet')), findsNothing);

      await tester.runAsync(() async {
        final blocks = await DatabaseHelper.instance.getBlocksForStructure(
          structureId,
        );
        expect(blocks, hasLength(4));
        final inserted = blocks
            .where((block) => block.sortOrder >= 2)
            .toList();
        expect(inserted, hasLength(2));
        final adjustments = inserted
            .map((block) => block.imageAdjustment)
            .toSet();
        expect(adjustments, containsAll([leftAdjustment, rightAdjustment]));
        final original = blocks
            .where((block) => block.sortOrder < 2)
            .toList();
        for (final a in inserted) {
          for (final b in original) {
            final overlapX =
                (a.posX - b.posX).abs() < (a.sizeW + b.sizeW) / 2;
            final overlapZ =
                (a.posZ - b.posZ).abs() < (a.sizeD + b.sizeD) / 2;
            final overlapY =
                (a.posY - b.posY).abs() < (a.sizeH + b.sizeH) / 2;
            expect(overlapX && overlapZ && overlapY, isFalse);
          }
        }
      });
      await _settle(tester);

      await _openViewMenu(tester);
      await _tap(tester, find.byKey(const Key('structure_undo_button')));
      await _settle(tester);
      await tester.runAsync(() async {
        expect(
          await DatabaseHelper.instance.getBlocksForStructure(structureId),
          hasLength(2),
        );
      });
      await _openViewMenu(tester);
      await _tap(tester, find.byKey(const Key('structure_redo_button')));
      await _settle(tester);
      await tester.runAsync(() async {
        expect(
          await DatabaseHelper.instance.getBlocksForStructure(structureId),
          hasLength(4),
        );
      });
      await _settle(tester);

      await _tap(tester, find.byKey(const Key('drawer_prefab_button')));
      await _settle(tester);
      expect(
        tester
            .widget<OutlinedButton>(
              find.byKey(const Key('prefab_save_selected_button')),
            )
            .onPressed,
        isNotNull,
      );
      await _tap(
        tester,
        find.byKey(const Key('prefab_save_selected_button')),
      );
      await _settle(tester);
      await tester.enterText(
        find.byKey(const Key('prefab_name_field')),
        'Bloco único',
      );
      await _tap(tester, find.byKey(const Key('prefab_scale_large')));
      await _tap(tester, find.byKey(const Key('prefab_name_save')));
      await _settle(tester);
      await tester.runAsync(() async {
        final prefabs = await DatabaseHelper.instance.getCustomPrefabs();
        expect(prefabs, hasLength(2));
        final single = prefabs.firstWhere((p) => p.name == 'Bloco único');
        expect(single.category, 'large');
        expect(single.blocks, hasLength(1));
      });

      await _tap(tester, find.byKey(Key('prefab_rename_${saved.id}')));
      await _settle(tester);
      await tester.enterText(
        find.byKey(const Key('prefab_name_field')),
        'Cadeira azul',
      );
      await _tap(tester, find.byKey(const Key('prefab_scale_medium')));
      await _tap(tester, find.byKey(const Key('prefab_name_save')));
      await _settle(tester);
      expect(find.text('Cadeira azul'), findsOneWidget);
      await tester.runAsync(() async {
        final renamed = await DatabaseHelper.instance.getCustomPrefabById(
          saved.id!,
        );
        expect(renamed?.name, 'Cadeira azul');
        expect(renamed?.category, 'medium');
        expect(renamed?.blocks[0].imageAdjustment, leftAdjustment);
      });

      await _tap(tester, find.byKey(Key('prefab_delete_${saved.id}')));
      await _settle(tester);
      expect(find.byKey(const Key('prefab_delete_dialog')), findsOneWidget);
      await _tap(tester, find.byKey(const Key('prefab_delete_confirm')));
      await _settle(tester);
      expect(
        find.byKey(Key('prefab_option_custom_${saved.id}')),
        findsNothing,
      );
      expect(find.text('Cadeira azul'), findsNothing);
      await tester.runAsync(() async {
        final prefabs = await DatabaseHelper.instance.getCustomPrefabs();
        expect(prefabs, hasLength(1));
        expect(prefabs.single.name, 'Bloco único');
      });
      expect(tester.takeException(), isNull);
    },
  );
}
