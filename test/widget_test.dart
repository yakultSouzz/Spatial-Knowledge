import 'dart:convert';

import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/hotspot.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/screens/memory_viewer.dart';
import 'package:ske/screens/room_screen.dart';
import 'package:ske/screens/scene_list_screen.dart';
import 'package:ske/screens/scene_viewer.dart';
import 'package:ske/theme/isekai_theme.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Finder memoryContentContaining(String text) {
  return find.byWidgetPredicate(
    (widget) => widget is RichText && widget.text.toPlainText().contains(text),
  );
}

void main() {
  late Scene salarScene;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await DatabaseHelper.instance.initDb(databasePath: inMemoryDatabasePath);
    await DatabaseHelper.instance.seedDatabase();
    final scenes = await DatabaseHelper.instance.getAllScenes();
    salarScene = scenes.first;
  });

  testWidgets('navigates from scene list to viewer and back', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: [FlutterQuillLocalizations.delegate],
        home: SceneListScreen(),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    expect(find.text('Universo Mental'), findsOneWidget);
    expect(find.byKey(const Key('scene_tile_1')), findsOneWidget);

    await tester.tap(find.byKey(const Key('scene_tile_1')));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();

    expect(find.byType(SceneViewer), findsOneWidget);
    expect(find.text('Salar de Uyuni'), findsWidgets);

    await tester.pageBack();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    expect(find.byType(SceneListScreen), findsOneWidget);
    expect(find.byKey(const Key('scene_tile_1')), findsOneWidget);
  });

  testWidgets('SceneViewer edits and persists rich text memory', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: [FlutterQuillLocalizations.delegate],
        home: SceneViewer(scene: salarScene),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    expect(find.byKey(const Key('scene_interactive_viewer')), findsOneWidget);
    expect(find.byKey(const Key('hotspot_1')), findsOneWidget);
    expect(find.byKey(const Key('hotspot_2')), findsOneWidget);
    expect(find.byKey(const Key('hotspot_3')), findsOneWidget);

    await tester.tap(find.byKey(const Key('hotspot_1')));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();

    expect(find.byType(MemoryViewerScreen), findsOneWidget);
    expect(find.byType(QuillEditor), findsOneWidget);
    expect(find.text('O EIXO (Propósito)'), findsOneWidget);
    expect(memoryContentContaining('Tornar-se um polímata'), findsOneWidget);

    await tester.tap(find.byKey(const Key('memory_edit_button')));
    await tester.pump();

    expect(find.byKey(const Key('memory_title_field')), findsOneWidget);
    expect(find.byKey(const Key('memory_save_button')), findsOneWidget);
    expect(find.byType(QuillSimpleToolbar), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('memory_title_field')),
      'O EIXO (Editado)',
    );
    final editor = tester.widget<QuillEditor>(
      find.byKey(const Key('memory_editor')),
    );
    editor.controller.document.insert(
      editor.controller.document.length - 1,
      ' Novo texto persistido.',
    );
    editor.controller.formatText(0, 6, const BoldAttribute());
    await tester.pump();

    await tester.tap(find.byKey(const Key('memory_save_button')));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    late String savedContent;
    await tester.runAsync(() async {
      final memory = await DatabaseHelper.instance.getMemoryByHotspotId(1);
      savedContent = memory!.contentMarkdown;
    });
    final decodedDelta = jsonDecode(savedContent);
    expect(decodedDelta, isA<List<dynamic>>());
    expect(savedContent, contains('"bold":true'));
    expect(savedContent, contains('Novo texto persistido.'));

    expect(find.text('Memória salva com sucesso'), findsAtLeastNWidgets(1));
    expect(find.text('O EIXO (Editado)'), findsOneWidget);
    expect(memoryContentContaining('Novo texto persistido.'), findsOneWidget);
    expect(find.byKey(const Key('memory_edit_button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('memory_back_button')));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.byType(MemoryViewerScreen), findsNothing);

    await tester.tap(find.byKey(const Key('hotspot_1')));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();

    expect(find.byType(MemoryViewerScreen), findsOneWidget);
    expect(find.text('O EIXO (Editado)'), findsOneWidget);
    expect(memoryContentContaining('Novo texto persistido.'), findsOneWidget);
  });

  testWidgets('SceneViewer creates hotspot with associated memory', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: [FlutterQuillLocalizations.delegate],
        home: SceneViewer(scene: salarScene),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    await tester.tap(find.byKey(const Key('add_hotspot_button')));
    await tester.pump();

    expect(
      find.text('Toque na imagem para adicionar um ponto'),
      findsAtLeastNWidgets(1),
    );

    await tester.tapAt(const Offset(100, 100));
    await tester.pump();

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.byKey(const Key('new_memory_title_field')), findsOneWidget);
    expect(find.byKey(const Key('new_memory_content_field')), findsOneWidget);
    expect(find.byKey(const Key('add_hotspot_icon_button')), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('new_memory_title_field')),
      'Novo Ponto de Memória',
    );
    await tester.enterText(
      find.byKey(const Key('new_memory_content_field')),
      'Conteúdo do novo hotspot',
    );
    await tester.tap(find.byKey(const Key('save_hotspot_button')));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 800));
    });
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byKey(const Key('add_hotspot_button')), findsOneWidget);

    late int createdHotspotId;
    await tester.runAsync(() async {
      final hotspots = await DatabaseHelper.instance.getHotspotsForScene(1);
      createdHotspotId = hotspots
          .firstWhere((hotspot) => hotspot.label == 'Novo Ponto de Memória')
          .id!;
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(Key('hotspot_$createdHotspotId')), findsOneWidget);

    await tester.tap(find.byKey(Key('hotspot_$createdHotspotId')));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();

    expect(find.byType(MemoryViewerScreen), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(MemoryViewerScreen),
        matching: find.text('Novo Ponto de Memória'),
      ),
      findsOneWidget,
    );
    expect(memoryContentContaining('Conteúdo do novo hotspot'), findsOneWidget);

    await tester.tap(find.byKey(const Key('memory_back_button')));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump();

    expect(find.byKey(Key('hotspot_$createdHotspotId')), findsOneWidget);

    await tester.longPress(find.byKey(Key('hotspot_$createdHotspotId')));
    await tester.pump();

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(
      find.text('Deseja excluir este ponto e sua memória associada?'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('confirm_delete_hotspot_button')));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byKey(Key('hotspot_$createdHotspotId')), findsNothing);

    await tester.runAsync(() async {
      final hotspots = await DatabaseHelper.instance.getHotspotsForScene(1);
      expect(
        hotspots.any((hotspot) => hotspot.id == createdHotspotId),
        isFalse,
      );
      final memories = await DatabaseHelper.instance.getAllMemories();
      expect(
        memories.any((memory) => memory.title == 'Novo Ponto de Memória'),
        isFalse,
      );
    });
  });

  testWidgets('SceneViewer navigates to another scene through portal hotspot', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: [FlutterQuillLocalizations.delegate],
        home: SceneViewer(scene: salarScene),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    expect(find.byKey(const Key('hotspot_4')), findsOneWidget);

    await tester.tap(find.byKey(const Key('hotspot_4')));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 700));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();

    expect(find.byType(SceneViewer), findsWidgets);
    expect(find.text('Cidade Flutuante'), findsWidgets);

    await tester.pageBack();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    expect(find.text('Salar de Uyuni'), findsWidgets);
    expect(find.byKey(const Key('hotspot_1')), findsOneWidget);
  });

  testWidgets('SceneViewer edits scene name and updates AppBar', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: [FlutterQuillLocalizations.delegate],
        home: SceneViewer(scene: salarScene),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    await tester.tap(find.byKey(const Key('edit_scene_button')));
    await tester.pump();

    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('edit_scene_name_field')),
      'Salar Editado',
    );
    await tester.tap(find.byKey(const Key('save_scene_edit_button')));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Salar Editado'), findsWidgets);
    expect(find.text('Cena atualizada com sucesso'), findsAtLeastNWidgets(1));

    await tester.runAsync(() async {
      final scene = await DatabaseHelper.instance.getSceneById(1);
      await DatabaseHelper.instance.updateScene(
        Scene(
          id: scene!.id,
          name: 'Salar de Uyuni',
          imagePath: scene.imagePath,
          createdAt: scene.createdAt,
        ),
      );
    });
  });

  testWidgets('SceneListScreen deletes scene on long press', (
    WidgetTester tester,
  ) async {
    late int sceneId;
    await tester.runAsync(() async {
      sceneId = await DatabaseHelper.instance.insertScene(
        Scene(
          name: 'Cena para excluir na UI',
          imagePath: 'assets/salar.jpg',
          createdAt: DateTime.now(),
        ),
      );
    });

    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: [FlutterQuillLocalizations.delegate],
        home: SceneListScreen(),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    expect(find.byKey(Key('scene_tile_$sceneId')), findsOneWidget);

    await tester.longPress(find.byKey(Key('scene_tile_$sceneId')));
    await tester.pump();

    expect(find.byKey(const Key('delete_scene_dialog')), findsOneWidget);
    expect(
      find.text(
        "Deseja excluir o lugar 'Cena para excluir na UI'? Todos os pontos de interesse e portais deste lugar serão removidos.",
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('confirm_delete_scene_button')));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(Key('scene_tile_$sceneId')), findsNothing);
    expect(find.text('[Lugar excluído]'), findsOneWidget);
  });

  testWidgets('SceneViewer renders custom hotspot icon image', (
    WidgetTester tester,
  ) async {
    late int hotspotId;
    await tester.runAsync(() async {
      hotspotId = await DatabaseHelper.instance.insertHotspot(
        Hotspot(
          sceneId: 1,
          xCoord: 0.2,
          yCoord: 0.2,
          type: 'orientation',
          label: 'Baú',
          customIconPath: '/tmp/icone_bau_fake.png',
          scale: 1.4,
          rotation: 0.3,
          zIndex: 2,
        ),
      );
    });

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: [FlutterQuillLocalizations.delegate],
        home: SceneViewer(scene: salarScene),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    final iconFinder = find.byKey(Key('hotspot_icon_$hotspotId'));
    expect(iconFinder, findsOneWidget);
    expect(tester.widget<Image>(iconFinder), isA<Image>());

    await tester.tap(find.byKey(Key('hotspot_$hotspotId')));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump();

    expect(find.text('Nenhuma memória associada'), findsOneWidget);

    await tester.runAsync(() async {
      await DatabaseHelper.instance.deleteHotspot(hotspotId);
    });
  });

  testWidgets('SceneViewer toggles builder mode', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: [FlutterQuillLocalizations.delegate],
        home: SceneViewer(scene: salarScene),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    expect(find.byKey(const Key('scene_interactive_viewer')), findsOneWidget);

    await tester.tap(find.byKey(const Key('builder_mode_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(
      find.text(
        'Modo Construtor: Arraste e pinça os objetos. O zoom da imagem está desativado',
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('builder_mode_button')));
    await tester.pump();
    expect(find.byKey(const Key('builder_mode_button')), findsOneWidget);
  });

  testWidgets('UniverseMapScreen opens and shows scene names', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SceneListScreen()));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    await tester.tap(find.byKey(const Key('open_universe_map_button')));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Mapa-múndi'), findsOneWidget);
    expect(find.text('Salar de Uyuni'), findsOneWidget);
    expect(find.text('Cidade Flutuante'), findsOneWidget);
  });

  testWidgets('SceneListScreen shows empty state and creates first scene', (
    WidgetTester tester,
  ) async {
    await tester.runAsync(() async {
      final scenes = await DatabaseHelper.instance.getAllScenes();
      for (final scene in scenes) {
        final id = scene.id;
        if (id != null) {
          await DatabaseHelper.instance.deleteScene(id);
        }
      }
    });

    await tester.pumpWidget(const MaterialApp(home: SceneListScreen()));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Nenhum lugar neste mundo ainda'), findsOneWidget);
    expect(
      find.text('Crie seu primeiro lugar para começar a construir seu mundo.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('empty_create_place_button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('empty_create_place_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Novo lugar'), findsOneWidget);
    expect(find.byKey(const Key('new_photo_place_option')), findsOneWidget);
    expect(find.byKey(const Key('add_environment_button')), findsOneWidget);
    expect(find.text('Ambiente construído'), findsOneWidget);

    await tester.tap(find.byKey(const Key('new_photo_place_option')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const Key('new_scene_image_field')), findsNothing);
    expect(
      find.byKey(const Key('pick_new_scene_image_button')),
      findsOneWidget,
    );
    expect(find.text('Escolher Imagem da Galeria'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('new_scene_name_field')),
      'Primeira Cena',
    );
    await tester.tap(find.byKey(const Key('save_scene_button')));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 600));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Primeira Cena'), findsWidgets);
    await tester.runAsync(() async {
      final createdScenes = await DatabaseHelper.instance.getAllScenes();
      expect(createdScenes.single.imagePath, 'assets/salar.jpg');
    });

    await tester.runAsync(() async {
      final scenes = await DatabaseHelper.instance.getAllScenes();
      for (final scene in scenes) {
        final id = scene.id;
        if (id != null) {
          await DatabaseHelper.instance.deleteScene(id);
        }
      }
      final id = await DatabaseHelper.instance.insertScene(
        Scene(
          name: 'Salar de Uyuni',
          imagePath: 'assets/salar.jpg',
          createdAt: DateTime.now(),
        ),
      );
      salarScene = (await DatabaseHelper.instance.getSceneById(id))!;
    });
  });

  testWidgets('builder mode drag persists hotspot position', (
    WidgetTester tester,
  ) async {
    late Scene testScene;
    late Hotspot original;
    await tester.runAsync(() async {
      final sceneId = await DatabaseHelper.instance.insertScene(
        Scene(
          name: 'Cena de blocagem',
          imagePath: 'assets/salar.jpg',
          createdAt: DateTime.now(),
        ),
      );
      await DatabaseHelper.instance.insertHotspot(
        Hotspot(
          sceneId: sceneId,
          xCoord: 0.5,
          yCoord: 0.5,
          type: 'formation',
          label: 'Objeto arrastável',
        ),
      );
      testScene = (await DatabaseHelper.instance.getSceneById(sceneId))!;
      original = (await DatabaseHelper.instance.getHotspotsForScene(sceneId))
          .single;
    });

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: [FlutterQuillLocalizations.delegate],
        home: SceneViewer(scene: testScene),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    await tester.tap(find.byKey(const Key('builder_mode_button')));
    await tester.pump();

    await tester.drag(
      find.byKey(Key('hotspot_${original.id}')),
      const Offset(60, 40),
    );
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump();

    late Hotspot saved;
    await tester.runAsync(() async {
      saved = (await DatabaseHelper.instance.getHotspotsForScene(testScene.id!))
          .single;
      await DatabaseHelper.instance.deleteScene(testScene.id!);
    });

    expect(saved.xCoord, greaterThan(original.xCoord));
    expect(saved.yCoord, greaterThan(original.yCoord));
  });

  testWidgets('backup export/import ficam no menu overflow', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SceneListScreen()));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const Key('import_backup_button')), findsNothing);

    await tester.tap(find.byKey(const Key('overflow_menu_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const Key('import_backup_button')), findsOneWidget);
    expect(find.byKey(const Key('export_backup_button')), findsOneWidget);
    expect(find.text('Importar backup'), findsOneWidget);
    expect(find.text('Exportar backup'), findsOneWidget);
  });

  testWidgets('guias de perspectiva aparecem ao entrar no Modo Construtor', (
    tester,
  ) async {
    await tester.pumpWidget(MaterialApp(home: SceneViewer(scene: salarScene)));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    expect(find.byKey(const Key('perspective_guides_button')), findsNothing);

    await tester.tap(find.byKey(const Key('builder_mode_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byKey(const Key('perspective_guides_button')), findsOneWidget);
    expect(find.byKey(const Key('vp_0')), findsNothing);

    await tester.tap(find.byKey(const Key('perspective_guides_button')));
    await tester.pump();

    expect(find.byKey(const Key('vp_0')), findsOneWidget);
  });

  testWidgets('viewer restaura guias salvas e persiste o arraste', (
    tester,
  ) async {
    late Scene guideScene;
    await tester.runAsync(() async {
      final id = await DatabaseHelper.instance.insertScene(
        Scene(
          name: 'Cena com guias',
          imagePath: 'assets/salar.jpg',
          createdAt: DateTime.now(),
          vpMode: 2,
          vp1X: 0.2,
          vp1Y: 0.4,
          vp2X: 0.8,
          vp2Y: 0.4,
          horizonY: 0.4,
        ),
      );
      guideScene = (await DatabaseHelper.instance.getSceneById(id))!;
    });

    await tester.pumpWidget(MaterialApp(home: SceneViewer(scene: guideScene)));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    await tester.tap(find.byKey(const Key('builder_mode_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byKey(const Key('vp_0')), findsOneWidget);
    expect(find.byKey(const Key('vp_1')), findsOneWidget);
    expect(find.byKey(const Key('vp_2')), findsNothing);

    await tester.drag(find.byKey(const Key('vp_0')), const Offset(40, 20));
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump();

    late Scene saved;
    await tester.runAsync(() async {
      saved = (await DatabaseHelper.instance.getSceneById(guideScene.id!))!;
      await DatabaseHelper.instance.deleteScene(guideScene.id!);
    });

    expect(saved.vpMode, 2);
    expect(saved.vp1X, isNotNull);
    expect(saved.vp1X!, greaterThan(0.2));
    expect(saved.vp2Y, closeTo(saved.vp1Y!, 1e-9));
  });

  testWidgets('hub mostra ambiente com medidas e abre o RoomScreen', (
    tester,
  ) async {
    final now = DateTime.now();
    late int environmentId;
    await tester.runAsync(() async {
      environmentId = await DatabaseHelper.instance.insertScene(
        Scene(
          name: 'Estúdio',
          imagePath: '',
          createdAt: now,
          type: 'environment',
          width: 4.0,
          depth: 5.0,
          height: 2.8,
        ),
      );
    });

    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: [FlutterQuillLocalizations.delegate],
        home: SceneListScreen(),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    final tile = find.byKey(Key('scene_tile_$environmentId'));
    expect(tile, findsOneWidget);
    expect(find.text('4 × 5 × 2,8 m'), findsOneWidget);

    await tester.tap(tile);
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();

    expect(find.byType(RoomScreen), findsOneWidget);

    await tester.runAsync(() async {
      await DatabaseHelper.instance.deleteScene(environmentId);
    });
  });

  testWidgets('hub lista foto e ambiente com o mesmo cartão', (tester) async {
    late int environmentId;
    await tester.runAsync(() async {
      environmentId = await DatabaseHelper.instance.insertScene(
        Scene(
          name: 'Torre do Grimório',
          imagePath: '',
          createdAt: DateTime.now(),
          type: 'environment',
          width: 3.0,
          depth: 3.0,
          height: 2.7,
        ),
      );
    });

    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: [FlutterQuillLocalizations.delegate],
        home: SceneListScreen(),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    expect(find.byType(IsekaiPlaceCard), findsAtLeastNWidgets(2));
    expect(find.text('Salar de Uyuni'), findsOneWidget);
    expect(find.text('Torre do Grimório'), findsOneWidget);

    await tester.runAsync(() async {
      await DatabaseHelper.instance.deleteScene(environmentId);
    });
  });

  testWidgets('ambiente mostra medidas e foto não mostra caminho', (
    tester,
  ) async {
    late int environmentId;
    await tester.runAsync(() async {
      environmentId = await DatabaseHelper.instance.insertScene(
        Scene(
          name: 'Estúdio',
          imagePath: '',
          createdAt: DateTime.now(),
          type: 'environment',
          width: 4.0,
          depth: 5.0,
          height: 2.8,
        ),
      );
    });

    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: [FlutterQuillLocalizations.delegate],
        home: SceneListScreen(),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    expect(find.text('4 × 5 × 2,8 m'), findsOneWidget);
    expect(find.text('Cena com foto'), findsWidgets);
    expect(find.text('assets/salar.jpg'), findsNothing);

    await tester.runAsync(() async {
      await DatabaseHelper.instance.deleteScene(environmentId);
    });
  });

  testWidgets('FAB abre a folha Novo lugar com as duas opções', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: [FlutterQuillLocalizations.delegate],
        home: SceneListScreen(),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byKey(const Key('add_scene_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Novo lugar'), findsOneWidget);
    expect(find.byKey(const Key('new_photo_place_option')), findsOneWidget);
    expect(find.byKey(const Key('add_environment_button')), findsOneWidget);
    expect(find.text('Ambiente construído'), findsOneWidget);
  });
}
